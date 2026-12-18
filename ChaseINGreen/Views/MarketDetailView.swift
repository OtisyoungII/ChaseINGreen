//
//  MarketDetailView.swift
//  ChaseINGreen
//
//  Created by Otis Young on 6/12/26.
//

import SwiftUI

struct MarketDetailView: View {
    let onTimeframeSelection: ((String) -> Void)?
    let discoverSnapshot: DiscoverSnapshot?
    @State private var discoverRequests = DiscoverRequestLifetime()
    @State private var managementAccount: BrokerAccountResponse?
    @State private var openingManagement = false
    @State private var managementMessage: String?
    @Environment(\.scenePhase) private var scenePhase
    let discoveryAccount: BrokerAccountResponse?
    let discoveryRow: MarketScan.Row?
    let requestSymbol: String
    let displayName: String
    let tradeSymbol: String
    let accessToken: String
    let broker: String?
    let accountKey: String?
    let connectionID: String?
    let instrumentID: String?
    let matchTraderConnectionID: String?
    let matchTraderAccountID: String?
    @ObservedObject private var authSession = AuthSessionCoordinator.shared

    init(
        requestSymbol: String,
        displayName: String,
        tradeSymbol: String,
        accessToken: String,
        broker: String? = nil,
        accountKey: String? = nil,
        connectionID: String? = nil,
        instrumentID: String? = nil,
        matchTraderConnectionID: String? = nil,
        matchTraderAccountID: String? = nil,
        discoverSnapshot: DiscoverSnapshot? = nil,
        discoveryRow: MarketScan.Row? = nil,
        discoveryAccount: BrokerAccountResponse? = nil,
        initialTimeframe: String? = nil,
        onTimeframeSelection: ((String) -> Void)? = nil
    ) {
        let retainedTimeframe = initialTimeframe ?? UserDefaults.standard.string(forKey: "chaseingreen.market-selection.timeframe.v1")
        _selectedTimeframe = State(initialValue: ["1m", "5m", "15m", "30m", "1h", "4h", "1d"].contains(retainedTimeframe ?? "") ? retainedTimeframe! : "15m")
        self.onTimeframeSelection = onTimeframeSelection
        self.discoverSnapshot = discoverSnapshot
        self.discoveryAccount = discoveryAccount
        self.discoveryRow = discoveryRow
        self.requestSymbol = requestSymbol
        self.displayName = displayName
        self.tradeSymbol = tradeSymbol
        self.accessToken = accessToken
        self.broker = broker
        self.accountKey = accountKey
        self.connectionID = connectionID
        self.instrumentID = instrumentID
        self.matchTraderConnectionID = matchTraderConnectionID
        self.matchTraderAccountID = matchTraderAccountID
    }

    private var marketDisplayName: String { isMatchTraderBroker ? (instrumentID ?? requestSymbol) : displayName }
    @State private var activeLoadTimeframe: String?
    @State private var contextRequestedFor: UUID?
    @State private var quoteReceivedFor: UUID?
    @State private var candlesReceivedFor: UUID?
    @State private var lastLoadAttempt: Date?
    @State private var candleLoadFailed = false
    @State private var nextMarketReadAt: Date?
    @State private var automaticRecoveryAttempts = 0
    @State private var quote: QuoteResponse?
    @State private var preTradeContext: PreTradeContextResponse?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedTimeframe = "15m"
    @State private var selectedChartStyle: CandleChartStyle = .standard
    @State private var aiLevelsUnlocked = false
    @State private var remainingAIReveals = 5
    @State private var maxAIReveals = 5
    @State private var candles: [MarketCandle] = []
    @State private var entitlementState: EntitlementState = .loading
    @State private var showingPaywall = false
    @State private var latestLoadRequestID = UUID()
    @State private var patternResponse: MarketPatternResponse?
    @State private var chartViewport = ChartViewport()
    @State private var isChartExpanded = false
    @State private var selectedEMAs: Set<Int> = []
    @State private var enabledIndicators: Set<QuantMetricID> = []

    private let timeframes = ["4h", "1h", "30m", "15m", "5m", "1m"]

    private var normalizedPlan: String {
        (authSession.capabilityProfile?.plan ?? "free")
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isUnlimitedAI: Bool {
        authSession.capabilityProfile?.canUseAdvancedAI == true
    }

    private var canUseAILevels: Bool {
        isUnlimitedAI
    }

    private var canUseQuantWorkbench: Bool {
        authSession.capabilityProfile?.canUseQuantChartWorkbench == true
    }

    private var canUseCustomerChartTools: Bool { authSession.capabilityProfile?.canUseCustomerChartTools == true }

    private var shouldShowRevealCount: Bool {
        !isUnlimitedAI && canUseAILevels
    }

    private var tierLabel: String {
        if authSession.capabilityProfile?.isAdmin == true { return "Admin" }
        if authSession.capabilityProfile?.isSecret == true { return "Secret" }
        if normalizedPlan == "gold" { return "Gold" }
        if normalizedPlan == "premium" { return "Legacy plan" }
        return "Free"
    }

    var body: some View {
        AppBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let discoverSnapshot {
                        DisclosureGroup("Discover snapshot · read-only") {
                            Text("Generation \(discoverSnapshot.generationId)")
                            Text("Evaluated \(discoverSnapshot.evaluatedAt)")
                            Text("Expires \(discoverSnapshot.expiresAt). Historical research; chart data below may be newer.")
                            DiscoverEvidenceCard(candidate: discoverSnapshot.candidate, historical: true)
                        }.font(.caption)
                        Text("Current analysis").font(.headline)
                    }
                    headerSection
                    TimelineView(.periodic(from: .now, by: 30)) { clock in
                        quoteSection(at: clock.date)
                    }
                    NewTradeButton(accessToken: accessToken, accountID: accountKey.flatMap(UUID.init(uuidString:)), symbol: tradeSymbol, discoveryRow: discoveryRow, discoveryAccount: discoveryAccount)
                    if canUseAILevels {
                        insightGateSection
                    }
                    chartSection
                    if isMatchTraderBroker, accountKey.flatMap(UUID.init(uuidString:)) != nil,
                       ManualPositionManagementPolicy.permits(authSession.capabilityProfile) {
                        Button("Manage positions & orders", systemImage: "slider.horizontal.3") {
                            Task { await openChartManagement() }
                        }.buttonStyle(.borderedProminent).disabled(openingManagement)
                        if openingManagement { ProgressView("Checking selected account…") }
                        if let managementMessage { Text(managementMessage).font(.caption).foregroundStyle(.orange) }
                    }
                    if canUseCustomerChartTools {
                        MarketPlanningSection(symbol: tradeSymbol, broker: broker, accountKey: accountKey, accessToken: accessToken)
                        DisclosureGroup("Research & learning · setup concepts") {
                            Text("Educational definitions, not claims that these setups currently exist.").font(.caption)
                            ForEach(["breakout", "breakdown", "support_rejection", "resistance_rejection", "double_top", "double_bottom"], id: \.self) { identifier in
                                if let lesson = MarketIntelligenceEducation.explanation(for: identifier) {
                                    HStack {
                                        Text(lesson.displayName)
                                        Spacer()
                                        MarketIntelligenceExplanationButton(identifier: identifier, context: nil)
                                    }
                                }
                            }
                        }
                        NavigationLink {
                            TradingCalendarView(accessToken: accessToken, accountKey: accountKey)
                        } label: { Label("Journal, calendar & performance", systemImage: "calendar") }
                    }

                    if canUseAILevels {
                        marketAccessSection
                    }
                }
                .padding()
            }
        }
        #if os(iOS)
        .appInlineNavigationTitle()
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .productAnalytics("chart_workspace_viewed", accessToken: accessToken)
        .task {
            await loadMarketDetail()
        }
        .task(id: "market-recovery-\(nextMarketReadAt?.timeIntervalSince1970 ?? 0)-\(scenePhase)") {
            guard scenePhase == .active, let deadline = nextMarketReadAt,
                  MarketReadRecoveryPolicy.permits(active: scenePhase == .active, failed: candleLoadFailed, attempts: automaticRecoveryAttempts) else { return }
            do { try await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow))) }
            catch { return }
            guard !Task.isCancelled, scenePhase == .active, candleLoadFailed else { return }
            automaticRecoveryAttempts += 1
            await loadMarketDetail(timeframe: selectedTimeframe)
        }
        .onChange(of: selectedTimeframe) { _, value in
            onTimeframeSelection?(value)
            UserDefaults.standard.set(value, forKey: "chaseingreen.market-selection.timeframe.v1")
        }
        .onDisappear {
            discoverRequests.cancel()
            activeLoadTimeframe = nil
            latestLoadRequestID = UUID()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else {
                discoverRequests.cancel()
                activeLoadTimeframe = nil
                latestLoadRequestID = UUID()
                return
            }
            Task { await loadMarketDetail(timeframe: selectedTimeframe) }
        }
        .refreshable {
            await loadMarketDetail()
        }
        .onChange(of: canUseQuantWorkbench) { _, allowed in
            guard allowed, patternResponse == nil else { return }
            Task { await loadMarketDetail(timeframe: selectedTimeframe) }
        }
        .sheet(isPresented: $showingPaywall) {
            SubscriptionPaywallView(
                accessToken: accessToken
            )
        }
        .sheet(item: Binding(get: { isChartExpanded ? nil : managementAccount }, set: { managementAccount = $0 })) { account in
            if let connection = account.brokerConnectionId.flatMap(UUID.init(uuidString:)) {
                NavigationStack {
                    ManualPositionManagementView(account: account, connection: connection,
                        accessToken: accessToken, initialInstrument: tradeSymbol)
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
        .appExpandedChart(isPresented: $isChartExpanded) {
            expandedChartWorkspace
                .sheet(item: $managementAccount) { account in
                    if let connection = account.brokerConnectionId.flatMap(UUID.init(uuidString:)) {
                        NavigationStack {
                            ManualPositionManagementView(account: account, connection: connection,
                                accessToken: accessToken, initialInstrument: tradeSymbol)
                        }
                        .presentationDetents([.medium, .large])
                        .presentationDragIndicator(.visible)
                    }
                }
        }
    }

    @MainActor private func openChartManagement() async {
        guard !openingManagement, let id = accountKey.flatMap(UUID.init(uuidString:)),
              ManualPositionManagementPolicy.permits(authSession.capabilityProfile) else { return }
        let generation = authSession.sessionGeneration
        openingManagement = true; managementMessage = nil
        defer { openingManagement = false }
        do {
            let roster = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: accessToken, force: false, includeInactive: true)
            guard !Task.isCancelled, authSession.isCurrentSession(generation), scenePhase == .active else { return }
            guard let account = roster.first(where: { $0.id == id }), account.isEligibleManualOrBrokerAccount,
                  account.connectionMode == "official_trader_api",
                  let exactConnection = account.brokerConnectionId.flatMap(UUID.init(uuidString:)),
                  connectionID.flatMap(UUID.init(uuidString:)).map({ $0 == exactConnection }) ?? true else {
                managementMessage = "This chart's account connection changed or is unavailable. No account was substituted."
                return
            }
            managementAccount = account
        } catch { managementMessage = "Selected account is unavailable: " + error.localizedDescription }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(marketDisplayName)
                .font(.largeTitle.bold())
                .foregroundStyle(AppTheme.primaryText)

            Text(tradeSymbol)
                .font(.headline.bold())
                .foregroundStyle(AppTheme.softGold)

            if let nextMarketReadAt, nextMarketReadAt > Date() {
                Text("Next market refresh eligible at " + nextMarketReadAt.formatted(date: .omitted, time: .standard))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text("Market Detail")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.secondaryText)

            if isLoading {
                ProgressView()
                    .tint(AppTheme.gold)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.danger)
            }
        }
    }

    private func quoteSection(at now: Date) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle(quote == nil && isLoading ? "Market price" :
                CustomerPresentation.quoteHeading(quote?.freshness, valuation: quote?.acceptedValuation,
                                                   forcedStale: quote?.isStale == true, at: now))

            if let quote {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(marketDisplayName)
                                .font(.title2.bold())
                                .foregroundStyle(AppTheme.primaryText)

                            Text(quote.displaySymbol)
                                .font(.subheadline.bold())
                                .foregroundStyle(AppTheme.softGold)

                            Text(quote.instrumentName)
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)

                            Text(quote.instrumentDetail)
                                .font(.caption2)
                                .foregroundStyle(AppTheme.mutedText)
                        }

                        Spacer()

                        Text(formatPrice(quote.price))
                            .font(.title.bold())
                            .foregroundStyle(AppTheme.primaryText)
                    }

                    HStack {
                        Text("Change: \(formatSigned(quote.change))")
                        Spacer()
                        Text("%: \(formatSigned(quote.percentChange))")
                    }
                    .font(.subheadline.bold())
                    .foregroundStyle(quoteTint(quote))

                    HStack {
                        metric("Open", formatPrice(quote.open))
                        metric("High", formatPrice(quote.high))
                        metric("Low", formatPrice(quote.low))
                    }

                    HStack {
                        metric("Prev Close", formatPrice(quote.previousClose))
                        metric("Volume", formatVolume(quote.volume))
                    }

                    if let observed = quote.acceptedValuation.observationDate, observed <= now {
                        Text("Observed " + observed.formatted(date: .abbreviated, time: .standard))
                            .font(.caption).foregroundStyle(AppTheme.secondaryText)
                    }
                    Text("Reference only • Confirm bid and ask in the broker ticket.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }
                .padding()
                .background(AppTheme.cardBlack)
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(AppTheme.cardStroke, lineWidth: 1)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18))
            } else {
                AppUnavailableView(
                    title: "No Market Price",
                    systemImage: "chart.line.uptrend.xyaxis",
                    message: "Pull down to refresh this ticker."
                )
            }
        }
    }

    private var insightGateSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(canUseAILevels ? "AI Levels" : "AI Levels Locked")

            VStack(alignment: .leading, spacing: 8) {
                if canUseAILevels {
                    Text(preTradeContext?.hasUsableMarketEvidence == true ? "Verified context is available below." : "Price levels unavailable: waiting for verified market evidence.")
                        .font(.caption.bold())
                        .foregroundStyle(AppTheme.primaryText)

                    Text(isUnlimitedAI ? "Your tier has unlimited AI chart access." : "Reveal tickets control how many symbols unlock AI levels and trade reads.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                } else {
                    Text("Live quotes and basic candles are free. AI levels, zones, and trade reads unlock with Gold.")
                        .font(.caption.bold())
                        .foregroundStyle(AppTheme.primaryText)

                    Text("Upgrade to reveal chart levels and AI trade context.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)

                    Button {
                        showingPaywall = true
                    } label: {
                        Label("Upgrade to Gold", systemImage: "crown.fill")
                            .font(.headline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(AppTheme.deepBlack)
                    .background(AppTheme.gold)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }
            .padding()
            .background(AppTheme.cardBlack)
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(AppTheme.gold.opacity(0.35), lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
    }

    private var chartSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionTitle("Chart")
                Spacer()
                Button { isChartExpanded = true } label: {
                    Label("Expand", systemImage: "arrow.up.left.and.arrow.down.right")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .tint(AppTheme.gold)
                .accessibilityHint("Opens a larger interactive chart workspace")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(timeframes, id: \.self) { timeframe in
                        Button {
                            selectTimeframe(timeframe)
                        } label: {
                            timeframeButtonLabel(timeframe)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(selectedTimeframe == timeframe ? AppTheme.gold : AppTheme.cardBlack)
                                .foregroundStyle(selectedTimeframe == timeframe ? AppTheme.deepBlack : AppTheme.primaryText)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            chartStylePicker

            if canUseCustomerChartTools {
                workbenchControls
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("\(marketDisplayName) • \(selectedTimeframe)")
                    .font(.headline.bold())
                    .foregroundStyle(AppTheme.primaryText)

                if canUseQuantWorkbench, let response = patternResponse {
                    if response.patterns.isEmpty {
                        Text("NO SETUP / insufficient pattern evidence").font(.caption)
                    } else {
                        ForEach(response.patterns) { pattern in
                            patternStateCard(pattern)
                        }
                    }
                }

                if candles.isEmpty && candleLoadFailed {
                    Text("Chart unavailable").font(.headline)
                    Text(errorMessage ?? "No verified broker candles are available. Refresh will respect the read cooldown.")
                        .font(.caption).fixedSize(horizontal: false, vertical: true)
                } else {
                CandleChartView(
                    candles: candles,
                    currentPrice: quote?.price,
                    showAILevels: aiLevelsUnlocked && canUseAILevels,
                    context: preTradeContext,
                    chartStyle: selectedChartStyle,
                    patternAnnotations: canUseQuantWorkbench ? (patternResponse?.annotations ?? []) : [],
                    authoritativePatternIDs: canUseQuantWorkbench
                        ? PatternPresentationAuthority.authoritativePatternIDs(
                            in: patternResponse?.patterns ?? []
                        )
                        : [],
                    enabledIndicators: canUseCustomerChartTools ? enabledIndicators : [],
                    interactiveWorkbench: canUseCustomerChartTools,
                    viewport: $chartViewport,
                    emaPeriods: canUseCustomerChartTools ? selectedEMAs : []
                )

                }
                if canUseCustomerChartTools {
                    quantReadout
                }

                if canUseAILevels {
                    chartGateButtonOrRead
                }
            }
            .padding()
            .background(AppTheme.cardBlack.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 22))
        }
    }

    private var workbenchControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Technical indicators · \(selectedTimeframe)")
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.softGold)
                Spacer()
                Button("Latest") { chartViewport.reset() }
                    .font(.caption.bold())
                    .buttonStyle(.plain)
                    .foregroundStyle(AppTheme.gold)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(QuantMetricID.allCases, id: \.self) { metric in
                        Button {
                            if enabledIndicators.contains(metric) {
                                enabledIndicators.remove(metric)
                            } else {
                                enabledIndicators.insert(metric)
                            }
                        } label: {
                            Text(metric.rawValue.uppercased())
                                .font(.caption2.bold())
                                .padding(.horizontal, 9).padding(.vertical, 6)
                                .background(enabledIndicators.contains(metric) ? AppTheme.gold : AppTheme.cardBlack)
                                .foregroundStyle(enabledIndicators.contains(metric) ? AppTheme.deepBlack : AppTheme.primaryText)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach([12, 26, 50, 200], id: \.self) { period in
                        Button("EMA \(period)") {
                            if selectedEMAs.contains(period) { selectedEMAs.remove(period) }
                            else { selectedEMAs.insert(period) }
                        }.buttonStyle(.bordered).tint(selectedEMAs.contains(period) ? .yellow : .gray)
                    }
                }
            }
            Text("Computed from loaded \(selectedTimeframe) candles; insufficient history remains unavailable. Indicators do not authorize execution.").font(.caption2)
            Text("Drag to inspect loaded history • pinch to zoom")
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
        }
    }

    private func patternStateCard(_ pattern: MarketPatternDTO) -> some View {
        let authoritative = pattern.isAuthoritativePresentation
        return HStack(spacing: 9) {
            Circle()
                .fill(authoritative ? Color.green : Color.orange)
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(CustomerPresentation.patternType(pattern.patternType).title) · \(pattern.presentationState)")
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.primaryText)
                Text(pattern.presentationDetail)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
            }
            Spacer()
            MarketIntelligenceExplanationButton(
                identifier: pattern.patternType,
                context: .init(
                    state: pattern.state,
                    finality: pattern.finality,
                    dataStatus: pattern.dataStatus,
                    isAuthoritativeEvidence: pattern.isAuthoritativePresentation
                )
            )
        }
        .padding(10)
        .background((authoritative ? Color.green : Color.orange).opacity(0.09))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var expandedChartWorkspace: some View {
        GeometryReader { proxy in
            let layout = ExpandedChartLayout.orientation(
                width: Double(proxy.size.width), height: Double(proxy.size.height)
            )
            let landscape = layout == .landscape
            let chartHeight = CGFloat(ExpandedChartLayout.chartHeight(
                width: Double(proxy.size.width), height: Double(proxy.size.height)
            ))

            AppBackground {
                VStack(alignment: .leading, spacing: landscape ? 6 : 12) {
                    HStack(spacing: 10) {
                        Button { isChartExpanded = false } label: {
                            Label("Close", systemImage: "xmark")
                        }
                        .buttonStyle(.bordered)
                        .tint(AppTheme.gold)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(marketDisplayName).font(.headline.bold())
                            Text("\(selectedTimeframe) · Chart Workspace")
                                .font(.caption).foregroundStyle(AppTheme.secondaryText)
                        }
                        Spacer()
                        Button("Latest") { chartViewport.reset() }
                            .font(.caption.bold()).buttonStyle(.bordered)
                            .tint(AppTheme.gold)
                    }

                    if !landscape {
                        expandedTimeframeControls
                        if canUseCustomerChartTools { workbenchControls }
                    } else {
                        HStack {
                            expandedTimeframeControls
                            Spacer()
                            chartStylePicker
                        }
                    }

                    CandleChartView(
                        candles: candles,
                        currentPrice: quote?.price,
                        showAILevels: aiLevelsUnlocked && canUseAILevels,
                        context: preTradeContext,
                        chartStyle: selectedChartStyle,
                        patternAnnotations: canUseQuantWorkbench ? (patternResponse?.annotations ?? []) : [],
                        authoritativePatternIDs: canUseQuantWorkbench
                            ? PatternPresentationAuthority.authoritativePatternIDs(in: patternResponse?.patterns ?? []) : [],
                        enabledIndicators: canUseCustomerChartTools ? enabledIndicators : [],
                        interactiveWorkbench: canUseCustomerChartTools,
                        chartHeight: chartHeight,
                        viewport: $chartViewport,
                    emaPeriods: canUseCustomerChartTools ? selectedEMAs : []
                    )

                    if isMatchTraderBroker, accountKey.flatMap(UUID.init(uuidString:)) != nil,
                       ManualPositionManagementPolicy.permits(authSession.capabilityProfile) {
                        HStack {
                            NewTradeButton(accessToken: accessToken, accountID: accountKey.flatMap(UUID.init(uuidString:)), symbol: tradeSymbol)
                            Button("Manage positions", systemImage: "slider.horizontal.3") { Task { await openChartManagement() } }
                                .buttonStyle(.borderedProminent).disabled(openingManagement)
                        }
                        if let managementMessage { Text(managementMessage).font(.caption).foregroundStyle(.orange) }
                    }
                    if !landscape, canUseCustomerChartTools { quantReadout }
                }
                .padding(.horizontal, landscape ? 10 : 16)
                .padding(.vertical, landscape ? 6 : 12)
            }
        }
    }

    private var expandedTimeframeControls: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(timeframes, id: \.self) { timeframe in
                    Button {
                        selectTimeframe(timeframe)
                    } label: {
                        timeframeButtonLabel(timeframe)
                    }
                    .buttonStyle(.bordered)
                    .tint(selectedTimeframe == timeframe ? AppTheme.gold : AppTheme.secondaryText)
                }
            }
        }
    }

    private func timeframeButtonLabel(_ timeframe: String) -> some View {
        VStack(spacing: 2) {
            Text(CandleCloseCountdown.displayName(for: timeframe))
                .font(.caption.bold())
            CandleCloseCountdownView(
                timeframe: timeframe,
                symbol: requestSymbol,
                authoritativeClose: authoritativeClose(for: timeframe),
                includesTimeframe: false
            )
            .font(.caption2.monospacedDigit().bold())
        }
    }

    private func authoritativeClose(for timeframe: String) -> Date? {
        guard timeframe == selectedTimeframe else { return nil }
        return candles.compactMap { candle in
            CandleCloseCountdown.parseISO8601(candle.bucketEnd)
        }.max()
    }

    private func selectTimeframe(_ timeframe: String) {
        guard selectedTimeframe != timeframe else { return }
        selectedTimeframe = timeframe
        lastLoadAttempt = nil
        candles = []; preTradeContext = nil
        aiLevelsUnlocked = isUnlimitedAI
        patternResponse = nil
        chartViewport = ChartViewport()
        Task { await loadMarketDetail(timeframe: timeframe) }
    }

    private var quantReadout: some View {
        let snapshot = QuantIndicatorEngine.calculate(candles)
        return VStack(alignment: .leading, spacing: 8) {
            Text("ATR 14 · \(QuantIndicatorEngine.atr(candles).map { String(format: "%.4g", $0) } ?? "Unavailable") · closed \(selectedTimeframe)")
            if let latest = candles.last {
                Text("Volume · \(latest.volume.map { String(format: "%.6g", $0) } ?? "Unavailable") · \(latest.volumeKind ?? "unqualified")")
            }
            if enabledIndicators.contains(.rsi) {
                Text("RSI 14 · \(snapshot.rsi14.map { String(format: "%.1f", $0) } ?? "Unavailable")")
            }
            if enabledIndicators.contains(.macd) {
                Text("MACD 12/26/9 · \(snapshot.macd.map { String(format: "%.3f", $0) } ?? "Unavailable")")
            }
            if enabledIndicators.contains(.vwap), snapshot.vwap.compactMap({ $0 }).isEmpty {
                Text("VWAP · Unavailable for this volume/session evidence")
            }
        }
        .font(.caption2.bold())
        .foregroundStyle(AppTheme.secondaryText)
    }

    private var chartStylePicker: some View {
        HStack(spacing: 8) {
            ForEach(CandleChartStyle.allCases) { style in
                Button {
                    selectedChartStyle = style
                } label: {
                    Text(style.rawValue)
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(selectedChartStyle == style ? AppTheme.gold : AppTheme.cardBlack)
                        .foregroundStyle(selectedChartStyle == style ? AppTheme.deepBlack : AppTheme.primaryText)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var chartGateButtonOrRead: some View {
        if entitlementState == .loading && authSession.capabilityProfile == nil {
            HStack(spacing: 10) {
                ProgressView()
                    .tint(AppTheme.gold)
                Text("Checking market access…")
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.secondaryText)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        } else if !canUseAILevels {
            VStack(spacing: 12) {
                AppUnavailableView(
                    title: "AI Chart Locked",
                    systemImage: "lock.fill",
                    message: "Free accounts can view live quotes and basic candles. AI levels unlock with Gold."
                )

                Button {
                    showingPaywall = true
                } label: {
                    Label("Upgrade to Gold", systemImage: "crown.fill")
                        .font(.headline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppTheme.deepBlack)
                .background(AppTheme.gold)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        } else if aiLevelsUnlocked, let preTradeContext {
            PreTradeContextCard(
                context: preTradeContext,
                isLoading: isLoading,
                errorMessage: errorMessage,
                showAdvancedLevels: true
            ) {
                Task {
                    await loadMarketDetail()
                }
            }
        } else if isLoading {
            HStack(spacing: 10) {
                ProgressView()
                    .tint(AppTheme.gold)
                Text("Loading authorized AI levels…")
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.secondaryText)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        } else if isUnlimitedAI, let errorMessage {
            AppUnavailableView(
                title: "Market Context Error",
                systemImage: "exclamationmark.triangle",
                message: errorMessage
            )
        } else if isUnlimitedAI {
            AppUnavailableView(
                title: "AI Levels Unavailable",
                systemImage: "arrow.clockwise.circle",
                message: "Your access is active, but market context has not arrived yet. Pull to retry."
            )
        } else {
            Button {
                revealAILevels()
            } label: {
                Label(revealButtonTitle, systemImage: "lock.open.fill")
                    .font(.headline.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
            }
            .buttonStyle(.plain)
            .foregroundStyle(AppTheme.deepBlack)
            .background(canRevealAI ? AppTheme.gold : AppTheme.mutedText)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .disabled(!canRevealAI)
        }
    }

    private var revealButtonTitle: String {
        if isUnlimitedAI {
            return "Reveal AI Levels"
        }

        return "Reveal AI Levels (\(remainingAIReveals) left)"
    }

    private var canRevealAI: Bool {
        isUnlimitedAI || remainingAIReveals > 0
    }

    private var marketAccessSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Market Access")

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Tier")
                        .foregroundStyle(AppTheme.secondaryText)

                    Spacer()

                    Text(tierLabel)
                        .fontWeight(.bold)
                        .foregroundStyle(AppTheme.gold)
                }

                if shouldShowRevealCount {
                    Divider()

                    HStack {
                        Text("AI Reveals Remaining")
                            .foregroundStyle(AppTheme.secondaryText)

                        Spacer()

                        Text("\(remainingAIReveals) / \(maxAIReveals)")
                            .fontWeight(.bold)
                            .foregroundStyle(AppTheme.primaryText)
                    }
                }

                Divider()

                Text(isUnlimitedAI ? "Unlimited AI chart access is active." : "AI levels, support zones, resistance zones, and trade reads consume reveal tickets.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }
            .padding()
            .background(AppTheme.cardBlack)
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
    }

    private func revealAILevels() {
        guard canUseAILevels else { return }
        guard canRevealAI else { return }

        aiLevelsUnlocked = true

        if !isUnlimitedAI {
            remainingAIReveals = max(remainingAIReveals - 1, 0)
        }
    }

    private func loadVerifiedContext(requestID: UUID, requestedTimeframe: String) async {
        guard canUseAILevels, !candles.isEmpty, quote?.price != nil,
              latestLoadRequestID == requestID, quoteReceivedFor == requestID,
              candlesReceivedFor == requestID, contextRequestedFor != requestID,
              !Task.isCancelled else { return }
        contextRequestedFor = requestID
                let request = PreTradeContextRequest(
                    symbol: requestSymbol,
                    broker: broker,
                    accountKey: accountKey,
                    connectionID: connectionID,
                    providerSymbol: instrumentID,
                    useMatchTraderQuote: isMatchTraderBroker,
                    matchTraderConnectionID: matchTraderConnectionID,
                    matchTraderAccountID: matchTraderAccountID ?? accountKey,
                    includeMatchTraderTimeframes: isMatchTraderBroker
                )

                do {
                    let loadedContext = try await APIService.shared.fetchPreTradeContext(
                        request,
                        accessToken: accessToken
                    )
                    guard !Task.isCancelled, latestLoadRequestID == requestID,
                          selectedTimeframe == requestedTimeframe else { return }
                    preTradeContext = loadedContext
                } catch {
                    // AI context is optional enrichment. A failure must never
                    // hide a valid public quote or chart.
                    #if DEBUG
                    print("[MarketData] stage=ai-context symbol=\(requestSymbol) error=\(error)")
                    #endif
                }
    }

    private func loadMarketDetail(
        timeframe: String? = nil
    ) async {
        if let nextMarketReadAt, nextMarketReadAt > Date() { return }
        let desired = timeframe ?? selectedTimeframe
        if activeLoadTimeframe == desired { return }
        if desired == selectedTimeframe, let lastLoadAttempt,
           Date().timeIntervalSince(lastLoadAttempt) < (candleLoadFailed ? 60 : 10) { return }
        activeLoadTimeframe = desired
        lastLoadAttempt = Date()
        candleLoadFailed = false
        discoverRequests.cancel()
        let requestID = UUID()
        let requestedTimeframe = timeframe ?? selectedTimeframe
        latestLoadRequestID = requestID
        isLoading = quote == nil && candles.isEmpty
        errorMessage = nil

        // Authorization enriches AI controls but never gates public market
        // quote or candle publication.
        discoverRequests.add(Task {
            do {
                if let cached = AppRefreshCoordinator.shared.cachedProfile(
                    accessToken: accessToken
                ) {
                    _ = cached
                } else {
                    _ = try await AppRefreshCoordinator.shared
                        .revalidateProfile(
                            accessToken: accessToken,
                            trigger: "market-detail-authorization"
                        )
                }
                guard !Task.isCancelled, latestLoadRequestID == requestID else { return }
                entitlementState = .resolved
                if isUnlimitedAI { aiLevelsUnlocked = true }
                await loadVerifiedContext(requestID: requestID, requestedTimeframe: requestedTimeframe)
            } catch {
                guard !Task.isCancelled, latestLoadRequestID == requestID else { return }
                entitlementState = .unavailable
                #if DEBUG
                print("[MarketData] stage=authorization symbol=\(requestSymbol) error=\(error)")
                #endif
            }
        })

        discoverRequests.add(Task {
            do {
                let loadedQuote = try await APIService.shared.fetchQuote(
                    for: requestSymbol,
                    provider: broker,
                    accountId: accountKey,
                    connectionID: connectionID,
                    instrumentID: instrumentID,
                    accessToken: accessToken,
                    freshness: "active"
                )
                guard !Task.isCancelled, latestLoadRequestID == requestID else { return }
                quote = loadedQuote
                quoteReceivedFor = requestID
                isLoading = false
                await loadVerifiedContext(requestID: requestID, requestedTimeframe: requestedTimeframe)
                #if DEBUG
                let canonical = WatchSymbol.marketIdentity(symbol: requestSymbol).canonicalSymbol
                let debugPrice = loadedQuote.price.map { String($0) } ?? "nil"
                let debugProvider = loadedQuote.provider ?? "unknown"
                print(
                    "[MarketData] canonical=\(canonical) quoteDecoded=true "
                    + "price=\(debugPrice) provider=\(debugProvider) "
                    + "generation=\(requestID) published=true surface=market-detail"
                )
                #endif
            } catch {
                guard !Task.isCancelled, latestLoadRequestID == requestID else { return }
                if quote == nil {
                    errorMessage = "Quote unavailable: \(error.localizedDescription)"
                }
            }
        })

        discoverRequests.add(Task {
            do {
                let loadedCandles = try await APIService.shared.fetchMarketCandles(
                    for: requestSymbol,
                    timeframe: requestedTimeframe,
                    provider: broker,
                    accountId: accountKey,
                    connectionID: connectionID,
                    instrumentID: instrumentID,
                    accessToken: accessToken
                )
                guard !Task.isCancelled, latestLoadRequestID == requestID,
                      selectedTimeframe == requestedTimeframe else { return }
                activeLoadTimeframe = nil
                candles = loadedCandles
                automaticRecoveryAttempts = 0
                nextMarketReadAt = nil
                candlesReceivedFor = requestID
                isLoading = false
                await loadVerifiedContext(requestID: requestID, requestedTimeframe: requestedTimeframe)
                isLoading = false
                if canUseQuantWorkbench {
                    do {
                        let loadedPatterns = try await APIService.shared.fetchMarketPatterns(
                            for: requestSymbol,
                            timeframe: requestedTimeframe,
                            provider: broker,
                            accessToken: accessToken
                        )
                        guard !Task.isCancelled, latestLoadRequestID == requestID,
                              selectedTimeframe == requestedTimeframe else { return }
                        let candleIdentity = loadedCandles.first
                        let expectation = PatternStreamExpectation(
                            symbol: candleIdentity?.symbol ?? instrumentID ?? requestSymbol,
                            requestedTimeframe: requestedTimeframe,
                            effectiveTimeframe: candleIdentity?.effectiveTimeframe ?? requestedTimeframe,
                            provider: candleIdentity?.provider ?? broker
                        )
                        patternResponse = expectation.accepts(loadedPatterns)
                            ? loadedPatterns : nil
                    } catch {
                        guard !Task.isCancelled, latestLoadRequestID == requestID,
                              selectedTimeframe == requestedTimeframe else { return }
                        patternResponse = nil
                        #if DEBUG
                        print("[PatternWorkbench] symbol=\(requestSymbol) timeframe=\(requestedTimeframe) omitted=\(error)")
                        #endif
                    }
                } else {
                    patternResponse = nil
                }
                #if DEBUG
                let canonical = WatchSymbol.marketIdentity(symbol: requestSymbol).canonicalSymbol
                print(
                    "[MarketCandles] canonical=\(canonical) timeframe=\(requestedTimeframe) "
                    + "decodedCount=\(loadedCandles.count) publishedCount=\(candles.count) "
                    + "generation=\(requestID) published=true surface=market-detail"
                )
                #endif
            } catch {
                guard !Task.isCancelled, latestLoadRequestID == requestID,
                      selectedTimeframe == requestedTimeframe else { return }
                activeLoadTimeframe = nil
                candleLoadFailed = true
                let providerDelay = (error as NSError).userInfo["retry_after_seconds"] as? Double ?? 0
                nextMarketReadAt = Date().addingTimeInterval(MarketReadRecoveryPolicy.delay(providerDelay: providerDelay))
                isLoading = false
                if candles.isEmpty {
                    let detail = "Chart unavailable: \(error.localizedDescription)"
                    errorMessage = errorMessage.map { "\($0) • \(detail)" } ?? detail
                }
            }
        })


    }

    private var isMatchTraderBroker: Bool {
        let clean = (broker ?? "")
            .lowercased()
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")

        return clean.contains("aqua")
            || clean.contains("match trader")
            || clean.contains("matchtrader")
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 20, weight: .black, design: .rounded))
            .foregroundStyle(AppTheme.softGold)
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(AppTheme.secondaryText)

            Text(value)
                .font(.headline.bold())
                .foregroundStyle(AppTheme.primaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func formatPrice(_ value: Double?) -> String {
        guard let value else { return "--" }
        return String(format: "%.2f", value)
    }

    private func formatSigned(_ value: Double?) -> String {
        guard let value else { return "--" }
        return String(format: "%+.2f", value)
    }

    private func formatVolume(_ value: Int?) -> String {
        guard let value else { return "--" }
        return "\(value)"
    }

    private func quoteTint(_ quote: QuoteResponse) -> Color {
        guard let percentChange = quote.percentChange else {
            return AppTheme.secondaryText
        }

        if percentChange > 0 { return .green }
        if percentChange < 0 { return .red }
        return AppTheme.secondaryText
    }
}

private enum EntitlementState {
    case loading
    case resolved
    case unavailable
}

#Preview {
    NavigationStack {
        MarketDetailView(
            requestSymbol: "TQQQ",
            displayName: "TQQQ",
            tradeSymbol: "TQQQ",
            accessToken: "dummy-access-token"
        )
    }
}


/// Reuses the canonical sizing preview; no order transport or confirmation action.
private struct MarketPlanningSection: View {
    let symbol: String
    let broker: String?
    let accountKey: String?
    let accessToken: String
    @State private var entry = ""
    @State private var stop = ""
    @State private var side = "buy"
    @State private var result: PositionSizeResponse?
    @State private var message: String?
    @State private var busy = false
    @State private var requestID = UUID()
    @ObservedObject private var session = AuthSessionCoordinator.shared

    var body: some View {
        DisclosureGroup("Position sizing & risk preview") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Educational plan only. No execution permission or broker order is created.").font(.caption)
                if accountKey == nil {
                    Text("Open an instrument from a selected account to retain its account context. Account-specific sizing is unavailable without that identity.").font(.caption)
                } else {
                    Picker("Plan direction", selection: $side) { Text("Buy").tag("buy"); Text("Sell").tag("sell") }.pickerStyle(.segmented)
                    TextField("Planned entry price", text: $entry).appDecimalKeyboard()
                    TextField("Invalidation / stop price", text: $stop).appDecimalKeyboard()
                    Button(busy ? "Calculating…" : "Calculate preview") { Task { await calculate() } }
                        .disabled(busy || !validPrices)
                }
                if let message { Text(message).font(.caption).foregroundStyle(.orange) }
                if let size = result?.positionSize {
                    Text(size.summary ?? "No supported sizing result")
                    Text("Suggested quantity: \(size.recommendedSize.map { String(format: "%.6g", $0) } ?? "Unavailable")")
                    Text("Modeled risk: \(size.dollarRisk.map { String(format: "%.2f", $0) } ?? "Unavailable") · account currency")
                    ForEach(size.warnings ?? [], id: \.self) { Text($0).font(.caption) }
                    Text("The preview is not an executable plan; current provider economics, freshness and authorization still govern execution.").font(.caption)
                }
            }.padding(.vertical, 8)
        }
        .onChange(of: entry) { _, _ in invalidate() }
        .onChange(of: stop) { _, _ in invalidate() }
        .onChange(of: side) { _, _ in invalidate() }
        .onDisappear { invalidate() }
    }
    private var validPrices: Bool {
        guard let entry = Double(entry), let stop = Double(stop), entry.isFinite, stop.isFinite,
              entry > 0, stop > 0 else { return false }
        return side == "buy" ? stop < entry : stop > entry
    }
    private func invalidate() { requestID = UUID(); result = nil; message = nil; busy = false }
    @MainActor private func calculate() async {
        guard validPrices, session.capabilityProfile?.canUseCustomerChartTools == true,
              let accountKey, let id = UUID(uuidString: accountKey) else { return }
        let request = UUID(); requestID = request; busy = true; result = nil; message = nil
        let generation = session.sessionGeneration
        defer { if requestID == request { busy = false } }
        do {
            let rows = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: accessToken)
            guard let account = rows.first(where: { $0.id == id }), account.isEligibleManualOrBrokerAccount,
                  broker == nil || ProviderRefreshPolicy.identity(account.broker) == ProviderRefreshPolicy.identity(broker!),
                  BrokerRoomEvidencePolicy.isFresh(observedAt: account.lastSuccessfulSync ?? account.brokerCurrentState?.snapshotReceivedAt,
                      maxAge: account.brokerCurrentState?.snapshotMaxAgeSeconds, providerFresh: account.brokerCurrentState?.snapshotFresh, stale: account.stale),
                  let equity = account.brokerReportedEquity, equity.isFinite, equity > 0 else {
                if requestID == request { message = "Fresh, exact account equity is unavailable. No default balance or risk capacity was substituted." }
                return
            }
            let preview = try await APIService.shared.fetchPositionSize(symbol: symbol, broker: account.broker,
                accountKey: account.id.uuidString, accountBalance: account.balance, accountEquity: equity,
                buyingPower: account.buyingPower, side: side, entryPrice: Double(entry), stopPrice: Double(stop), accessToken: accessToken)
            guard requestID == request, session.isCurrentSession(generation), session.capabilityProfile?.canUseCustomerChartTools == true else { return }
            result = preview
        } catch {
            if requestID == request { message = "Sizing unavailable. Your plan inputs are retained; retry when connectivity recovers." }
        }
    }
}
