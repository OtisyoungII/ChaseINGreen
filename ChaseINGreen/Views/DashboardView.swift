//
//  DashboardView.swift
//  ChaseINGreen
//
//  by: Otis Young
//

import SwiftUI

private struct AccountTradeGroup: Identifiable {
    let id: String
    let broker: String
    let accountName: String
    let maxDrawdownLimit: Double?
    let dailyDrawdownLimit: Double?
    let dailyDrawdownRemaining: Double?
    let startingBalance: Double?
    let currentEquity: Double?
    let accountType: String?
    let accountStatus: String?
    let trades: [LoggedTradeResponse]
    let openPnl: Double?
    let unavailablePnlCount: Int
    let currencyComparable: Bool
    let currencyCode: String?

    var tradeCount: Int { trades.count }

    var currentMarketSymbol: String? {
        let symbols = Set(
            trades.compactMap { trade in
                WatchSymbol.resolve(trade.symbol)?
                    .requestSymbol
                    .uppercased()
            }
        )
        return symbols.count == 1 ? symbols.first : nil
    }

    /// Position volume is only additive when every live position represents
    /// the same instrument. Account balance is deliberately not a substitute
    /// for trade size.
    var brokerConfirmedVolume: Double? {
        let symbols = Set(
            trades.map {
                ($0.providerKey == "ibkr" ? ($0.providerPair ?? $0.symbol) : $0.symbol)
                    .trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            }
        )
        guard symbols.count == 1 else { return nil }

        let volumes = trades.compactMap(\.quantity)
        guard volumes.count == trades.count else { return nil }

        return volumes.reduce(0) { partial, volume in
            partial + abs(volume)
        }
    }

    /// Aqua funded-account impact is measured against the saved account's
    /// actual maximum drawdown budget. Cash-account and unknown-rule groups
    /// intentionally remain unavailable instead of inventing a percentage.
    var drawdownImpactPercent: Double? {
        guard isAquaFundedAccount, unavailablePnlCount == 0,
              let openPnl,
              let maxDrawdownLimit,
              maxDrawdownLimit > 0 else {
            return nil
        }
        return (openPnl / maxDrawdownLimit) * 100
    }

    private var isAquaFundedAccount: Bool {
        let source = broker.lowercased()
        return source.contains("aqua") || source.contains("match")
    }
}

private enum ProfitProtectionError: LocalizedError {
    case rejected(String)

    var errorDescription: String? {
        switch self {
        case .rejected(let message): return message
        }
    }
}

struct DashboardView: View {
    private static let selectedMarketKey =
        "chaseingreen.market-selection.symbol.v1"

    let accessToken: String
    @Environment(\.scenePhase) private var scenePhase
    @State private var valuationClock = Date()
    @State private var tradeHomeLifecycleToken = UUID()

    @AppStorage("chaseingreen.custom.watchlist.v1") private var customWatchlistData = ""

    @State private var selectedSymbol: WatchSymbol = WatchSymbol.presets[0]
    @State private var customSymbolText = ""

    private var customSymbolSuggestions: [WatchSymbol] {
        WatchSymbol.suggestions(
            matching: customSymbolText,
            limit: 6
        )
    }
    
    @State private var showingQuickEntry = false
    @State private var activePrompt: TradeActionPrompt?

    @State private var trades: [LoggedTradeResponse] = []
    @State private var selectedDashboardAccountID: String?
    @State private var portfolioMarks: [UUID: PortfolioMarkResponse] = [:]
    @State private var valuationFailure: ValuationAvailability?
    @State private var unavailableMarkIDs: Set<UUID> = []
    @State private var tradeStats: TradeStatsSummaryResponse?
    @State private var showingPaywall = false
    @State private var backendStatus = "Checking..."
    @State private var errorMessage: String?
    @State private var currentQuote: QuoteResponse?
    @State private var currentTradeAlert: TradeAlertResponse?
    @State private var alertTargetTradeID: UUID?
    @State private var pendingProfitProtectionTrade: LoggedTradeResponse?
    @State private var pendingProtectionPositionIDs = Set<String>()
    @State private var protectionResultMessage: String?
    @State private var lastQuoteUpdate: Date?
    @State private var lastQuoteFetchTime: Date?
    @State private var lastQuoteFetchSymbol: String?
    @State private var quoteConsecutiveFailures = 0
    @State private var isLoadingDashboard = false
    @State private var isAdmin = false
    @State private var isSecret = false
    @State private var workspaceAuthorization: InternalWorkspaceAuthorization?
    @State private var userPlan = "free"
    @FocusState private var isSymbolSearchFocused: Bool
    
    @State private var showingWatchlist = false
    @State private var dashboardWatchlists: [WatchlistResponse] = []
    @State private var selectedDashboardWatchlistId: UUID?
    @State private var lastDashboardWatchlistFetchTime: Date?
    @State private var brokerAccounts: [BrokerAccountResponse] = []
    @State private var preTradeContext: PreTradeContextResponse?
    @State private var preTradeLoading = false
    @State private var preTradeError: String?
    @State private var tradeOpportunity: TradeOpportunityResponse?
    @State private var tradeOpportunityError: String?
    @State private var isRefreshingTradeAlerts = false
    @State private var lastIBKRUnavailableTime: Date?
    @State private var isReconcilingBrokerPositions = false
    @State private var lastBrokerPositionRefreshTime: Date?
    @State private var symbolRequestID = UUID()
    @State private var opportunityRequestSymbol: String?
    @State private var expandedOpenTradeAccountIDs = Set<String>()
    @State private var expandedGroupedAccountIDs = Set<String>()
    @State private var lastOpportunityFetchTime: Date?
    @State private var lastOpportunityFetchSymbol: String?
    @State private var lastPreTradeFetchTime: Date?
    @State private var lastPreTradeFetchSymbol: String?
    @State private var lastAlertFetchTime: Date?
    @State private var lastAlertFetchSymbol: String?
    @State private var preTradeRequestSymbol: String?
    @State private var alertRequestSymbol: String?
    @State private var symbolQuoteTask: Task<Void, Never>?
    @State private var symbolContextTask: Task<Void, Never>?
    @State private var symbolOpportunityTask: Task<Void, Never>?
    @State private var dashboardAnalysisTask: Task<Void, Never>?
    @State private var tradeHomeVisible = false

    init(accessToken: String) {
        self.accessToken = accessToken

        // Always construct DashboardView with a stable default @State value.
        // Persisted market restoration happens after SwiftUI owns the view state.
        _selectedSymbol = State(initialValue: WatchSymbol.presets[0])
    }
    

    private var pollingIdentity: TradeHomePollingIdentity {
        TradeHomePollingIdentity(
            symbol: selectedSymbol.requestSymbol,
            isActive: scenePhase == .active && tradeHomeVisible,
            canAnalyze: canUseTradeAI
        )
    }

    private var normalizedPlan: String {
        userPlan.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var opportunityIsFresh: Bool {
        TradeHomeRefreshPolicy.isFresh(
            lastDate: lastOpportunityFetchTime,
            lastSymbol: lastOpportunityFetchSymbol,
            symbol: selectedSymbol.requestSymbol,
            lifetime: TradeHomeRefreshPolicy.opportunityFreshness
        )
    }

    private var preTradeIsFresh: Bool {
        TradeHomeRefreshPolicy.isFresh(
            lastDate: lastPreTradeFetchTime,
            lastSymbol: lastPreTradeFetchSymbol,
            symbol: selectedSymbol.requestSymbol,
            lifetime: TradeHomeRefreshPolicy.preTradeFreshness
        )
    }

    private var alertIsFresh: Bool {
        TradeHomeRefreshPolicy.isFresh(
            lastDate: lastAlertFetchTime,
            lastSymbol: lastAlertFetchSymbol,
            symbol: selectedSymbol.requestSymbol,
            lifetime: TradeHomeRefreshPolicy.alertFreshness
        )
    }

    private var isSecretOrAdmin: Bool {
        InternalWorkspaceRoutePolicy.permits(
            .dashboard,
            authorization: workspaceAuthorization
        )
    }

    private var canUseTradeAI: Bool {
        AuthSessionCoordinator.shared.capabilityProfile?.canUseBasicAI == true
    }

    private var canUsePaidTradeAlerts: Bool {
        isSecretOrAdmin || normalizedPlan == "gold" || normalizedPlan == "premium"
    }

    private var canUseProfitProtection: Bool {
        canUsePaidTradeAlerts
    }

    private var tierLabel: String {
        if isAdmin { return "Admin" }
        if isSecret { return "Secret" }
        if normalizedPlan == "gold" { return "Gold" }
        if normalizedPlan == "premium" { return "Legacy plan" }
        return "Free"
    }

    private var customWatchlist: [WatchSymbol] {
        guard let data = customWatchlistData.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([WatchSymbol].self, from: data) else {
            return []
        }

        return decoded
    }

    private var fullWatchlist: [WatchSymbol] {
        var seen = Set<String>()
        var combined: [WatchSymbol] = []

        for symbol in WatchSymbol.presets + customWatchlist {
            let key = symbol.requestSymbol.uppercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            combined.append(symbol)
        }

        return combined
    }

    private var quickWatchlist: [WatchSymbol] {
        Array(fullWatchlist.prefix(12))
    }

    private var filteredTrades: [LoggedTradeResponse] {
        trades.filter { trade in
            let symbol = WatchSymbol.comparisonKey(trade.symbol)
            let selectedAliases = [
                WatchSymbol.comparisonKey(selectedSymbol.requestSymbol),
                WatchSymbol.comparisonKey(selectedSymbol.displayName),
                WatchSymbol.comparisonKey(selectedSymbol.tradeSymbol)
            ]

            let accountMatches = selectedDashboardAccountID == nil
                || trade.canonicalAccountId == selectedDashboardAccountID
                || brokerAccounts.first(where: { String(describing: $0.id).lowercased() == selectedDashboardAccountID })?.accountId == trade.brokerAccountId
            return trade.showsPositionSnapshot && accountMatches && selectedAliases.contains(symbol)
        }
    }

    private let unavailableIBKRMessage = "IBKR-specific data is unavailable for this account. Choose General market for public market data."

    private func marketContextAvailable(_ account: BrokerAccountResponse) -> Bool {
        guard isIBKRAccount(account) else { return true }
        return LedgerTruthPolicy.activeAccount(isActive: account.isActive, participation: account.participationState, status: account.accountStatus)
            && LaunchAccountingPolicy.ibkrContextAvailable(source: account.sourceMode,
            connection: account.brokerConnectionId, dataState: account.dataState,
            observedAt: account.lastSuccessfulSync)
    }

    private var selectedMarketContextUnavailable: Bool {
        guard let selectedDashboardAccountID else { return false }
        guard let account = brokerAccounts.first(where: { $0.id.uuidString.lowercased() == selectedDashboardAccountID }) else { return true }
        return !marketContextAvailable(account)
    }

    private func marketBrokerContext(for symbol: WatchSymbol) -> (
        provider: String?, accountId: String?, connectionID: String?, instrumentID: String?
    ) {
        guard let selectedDashboardAccountID,
              let account = brokerAccounts.first(where: { String(describing: $0.id).lowercased() == selectedDashboardAccountID }) else {
            return (nil, nil, nil, nil)
        }
        let matches = trades.filter {
            ($0.canonicalAccountId == selectedDashboardAccountID || $0.brokerAccountId == account.accountId)
                && WatchSymbol.comparisonKey($0.symbol) == WatchSymbol.comparisonKey(symbol.requestSymbol)
        }
        let instruments = Set(matches.compactMap(\.providerPair))
        let connections = Set(matches.compactMap(\.connectionId))
        return (account.broker, selectedDashboardAccountID,
                account.brokerConnectionId ?? (connections.count == 1 ? connections.first : nil),
                instruments.count == 1 ? instruments.first : nil)
    }

    private var selectedDashboardWatchlist: WatchlistResponse? {
        if let selectedDashboardWatchlistId,
           let match = dashboardWatchlists.first(where: { $0.id == selectedDashboardWatchlistId }) {
            return match
        }

        return dashboardWatchlists.first
    }

    private var selectedDashboardWatchSymbols: [WatchSymbol] {
        guard let selectedDashboardWatchlist else { return [] }

        return selectedDashboardWatchlist.symbols.compactMap { raw in
            WatchSymbol.resolve(raw)
        }
    }

    private var accountGroups: [AccountTradeGroup] {
        let liveTrades = trades.filter(\.showsPositionSnapshot)
        let grouped = Dictionary(grouping: liveTrades) { trade in
            TradePresentationPolicy.brokerAccountGroupIdentity(
                provider: trade.providerKey,
                connectionID: trade.connectionId,
                canonicalAccountID: trade.canonicalAccountId,
                accountGroupKey: trade.accountGroupKey,
                brokerAccountID: trade.brokerAccountId
            )
        }

        let displayNameCounts = Dictionary(
            grouping: grouped.values.compactMap { groupTrades -> String? in
                guard let first = groupTrades.first else { return nil }
                let name = first.accountNameForDisplay
                    ?? first.accountGroupKey
                    ?? first.brokerAccountId
                    ?? "Ungrouped Account"
                return "\(first.providerKey.lowercased())|\(name.lowercased())"
            },
            by: { $0 }
        ).mapValues(\.count)

        return grouped.compactMap { key, groupTrades -> AccountTradeGroup? in
            guard let first = groupTrades.first else { return nil }
            let broker = first.brokerDisplayName
            let baseAccountName = first.accountNameForDisplay
                ?? first.accountGroupKey
                ?? first.brokerAccountId
                ?? "Ungrouped Account"
            let displayNameKey = "\(first.providerKey.lowercased())|\(baseAccountName.lowercased())"
            var accountName = baseAccountName
            let matchingAccount = brokerAccounts.first { account in
                accountMatchesTradeGroup(
                    account: account,
                    groupKey: key,
                    trade: first
                )
            }
            if first.providerKey == "ibkr", let native = matchingAccount?.accountNumber, !native.isEmpty {
                accountName = "\(baseAccountName) • …\(native.suffix(4))"
            } else if (displayNameCounts[displayNameKey] ?? 0) > 1, let suffix = first.connectionId?.suffix(8) {
                accountName += " • \(suffix)"
            }
            let knownPnl = groupTrades.compactMap { estimatedOpenPnl(for: $0) }
            let comparable = LaunchAccountingPolicy.comparableCurrencies(
                groupTrades.map { $0.currency ?? matchingAccount?.currency })
            let openPnl = knownPnl.isEmpty || !comparable ? nil : knownPnl.reduce(0, +)

            return AccountTradeGroup(
                id: key,
                broker: broker,
                accountName: accountName,
                maxDrawdownLimit: matchingAccount?.maxDrawdownLimit,
                dailyDrawdownLimit: matchingAccount?.dailyDrawdownLimit,
                dailyDrawdownRemaining: matchingAccount?.dailyDrawdownRemaining,
                startingBalance: matchingAccount?.startingBalance,
                currentEquity: matchingAccount?.equity ?? matchingAccount?.balance,
                accountType: matchingAccount?.accountType,
                accountStatus: matchingAccount?.accountStatus,
                trades: groupTrades,
                openPnl: openPnl,
                unavailablePnlCount: groupTrades.count - knownPnl.count,
                currencyComparable: comparable,
                currencyCode: groupTrades.first?.currency ?? matchingAccount?.currency
            )
        }
        .sorted { lhs, rhs in
            let left = [lhs.broker, lhs.accountName, lhs.id]
                .map { $0.lowercased() }
            let right = [rhs.broker, rhs.accountName, rhs.id]
                .map { $0.lowercased() }
            return left.lexicographicallyPrecedes(right)
        }
    }

    private func accountMatchesTradeGroup(
        account: BrokerAccountResponse,
        groupKey: String,
        trade: LoggedTradeResponse
    ) -> Bool {
        if trade.providerKey == "ibkr" {
            guard account.broker.lowercased() == "ibkr" else { return false }
            if let canonical = trade.canonicalAccountId {
                return account.id.uuidString.lowercased() == canonical.lowercased()
            }
            return account.accountId == trade.brokerAccountId
        }
        let candidates = [
            account.id.uuidString,
            account.canonicalAccountId,
            account.accountId,
            account.accountNumber,
            account.accountName,
        ]
        .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

        let tradeKeys = [
            groupKey,
            groupKey.split(separator: "|", maxSplits: 1).last.map(String.init),
            trade.brokerAccountId,
            trade.brokerAccountName,
            trade.accountGroupKey,
        ]
        .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

        return tradeKeys.contains { candidates.contains($0) }
    }

    private var activeSymbolForSheet: String {
        selectedSymbol.tradeSymbol
    }
    private var activeBrokerForWorkspace: String? {
        marketBrokerContext(for: selectedSymbol).provider
    }

    private var activeAccountKeyForWorkspace: String? {
        marketBrokerContext(for: selectedSymbol).accountId
    }

    private var selectedOpenPnl: Double? {
        selectedPnlSummary.knownTotal
    }

    private var selectedUnavailablePnlCount: Int {
        selectedPnlSummary.unavailableCount
    }

    private var selectedPnlSummary: KnownPnlSummary {
        TradePresentationPolicy.summarizePnl(
            filteredTrades.map(estimatedOpenPnl)
        )
    }

    private var selectedAccountSize: Double? {
        filteredTrades.compactMap(\.accountSize).first
    }

    private var selectedOpenPnlPercent: Double? {
        guard let selectedOpenPnl,
              let selectedAccountSize,
              selectedAccountSize > 0 else { return nil }
        return (selectedOpenPnl / selectedAccountSize) * 100
    }

    @ObservedObject private var discoverySession = AuthSessionCoordinator.shared
    // Only the scanner observes market changes. Keep Trade Home out of the redraw path.
    @State private var movements = DiscoverFeed()
    @Environment(\.scenePhase) private var discoverPhase
    @State private var showingDiscover = false
    var body: some View {
        if discoverySession.capabilityProfile?.canUseMarketDiscovery == true {
            TabView(selection: Binding(get: { showingDiscover }, set: { value in
                if value { movements.measure(movements.snapshots[movements.source] == nil ? "cold-open" : "cached-open") }
                showingDiscover = value
            })) {
                Tab("Trade Home", systemImage: "chart.line.uptrend.xyaxis", value: false) { tradeHome }
                Tab("Discover", systemImage: "binoculars", value: true) {
                    discoveryTab
                }
            }
            .onChange(of: discoverySession.capabilityProfile?.canUseMarketDiscovery) { _, granted in
                if granted != true { movements.clear() }
            }
            .task(id: "\(discoverySession.sessionGeneration)-\(discoverPhase)") {
                await movements.run(token: accessToken, generation: discoverySession.sessionGeneration, active: discoverPhase == .active)
            }
            .navigationTitle(showingDiscover ? "Discover" : "Trade Home")
        } else { tradeHome }
    }

    private var discoveryTab: some View {
        MarketDiscoveryView(
            accessToken: accessToken,
            accounts: brokerAccounts,
            initialAccount: selectedDashboardAccountID, feed: movements
        )
        .id(discoverySession.sessionGeneration)
    }

    private var tradeHome: some View {
        AppBackground {
            DashboardContent(dashboard: self)
        }
        .navigationTitle("Trade Home")
        #if os(iOS)
        .appInlineNavigationTitle()
        #endif
        .toolbar {
            ToolbarItem(placement: trailingToolbarPlacement) {
                Button {
                    showingPaywall = true
                } label: {
                    Image(systemName: "crown.fill")
                        .foregroundStyle(AppTheme.gold)
                }
                .accessibilityLabel("Subscriptions")
            }

            ToolbarItem(placement: trailingToolbarPlacement) {
                NavigationLink {
                    AboutView()
                } label: {
                    Image(systemName: "info.circle")
                        .foregroundStyle(AppTheme.gold)
                }
            }
        }
        .sheet(isPresented: $showingPaywall) {
            SubscriptionPaywallView(accessToken: accessToken)
        }
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .sheet(isPresented: $showingQuickEntry) {
            quickTradeSheet
        }
        
        .sheet(item: $activePrompt) { prompt in
            TradeActionSheet(
                prompt: prompt,
                currentQuotePrice: currentQuote?.price,
                accessToken: accessToken
            ) {
                await loadDashboard(forceQuote: false)
            }
        }
        .alert(
            "Protect Profit",
            isPresented: Binding(
                get: { pendingProfitProtectionTrade != nil },
                set: { if !$0 { pendingProfitProtectionTrade = nil } }
            ),
            presenting: pendingProfitProtectionTrade
        ) { trade in
            Button("YES — Exit This Position", role: .destructive) {
                Task { await executeConfirmedProfitProtection(for: trade) }
            }
            .disabled(protectionClosePending(for: trade))

            Button("NO — Keep Position", role: .cancel) {
                Task { await declineProfitProtection(for: trade) }
            }
        } message: { trade in
            Text(profitProtectionMessage(for: trade))
        }
        .alert(
            "Profit Protection",
            isPresented: Binding(
                get: { protectionResultMessage != nil },
                set: { if !$0 { protectionResultMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { protectionResultMessage = nil }
        } message: {
            Text(protectionResultMessage ?? "")
        }
        .productAnalytics("dashboard_viewed", accessToken: accessToken)
        .task {
            print("[RefreshOwner] owner=dashboard trigger=launch-or-navigation")

            tradeHomeVisible = true

            if let restored = UserDefaults.standard.string(forKey: Self.selectedMarketKey),
               let restoredSymbol = WatchSymbol.resolve(restored),
               restoredSymbol != selectedSymbol {

                selectedSymbol = restoredSymbol

                print(
                    "[Restore] ticker=\(restoredSymbol.tradeSymbol) "
                    + "navigation=trade-home account=unchanged"
                )
            }

            await loadDashboard(forceQuote: false)
        }
        .onReceive(NotificationCenter.default.publisher(for: .ledgerTruthDidChange)) { _ in
            portfolioMarks.removeAll()
            unavailableMarkIDs.removeAll()
            valuationFailure = nil
            Task {
                await loadTrades(force: true)
                await loadBrokerAccounts(force: true)
                await loadPortfolioMarks(force: true)
                await loadTradeStats()
            }
        }
        .refreshable {
            await loadDashboard(forceQuote: true)
            // A pull-to-refresh is the user's explicit request for broker
            // truth. Keep it outside the market/ticker critical path.
            Task { await refreshBrokerPositionMonitoring(force: true) }
            Task { await loadPortfolioMarks(force: true) }
        }
        .task(id: pollingIdentity) {
            guard TradeHomeRefreshPolicy.shouldStartPolling(
                isActive: scenePhase == .active,
                isVisible: tradeHomeVisible
            ) else { return }
            TradeHomeLifecycleOwnership.shared.claim(
                .quote,
                token: tradeHomeLifecycleToken
            )
            #if DEBUG
            print("[RefreshOwner] owner=trade_home_quote reason=lifecycle action=start symbol=\(selectedSymbol.requestSymbol)")
            #endif
            while !Task.isCancelled {
                do {
                    try await Task.sleep(
                        for: .seconds(
                            TradeHomeRefreshPolicy.quotePollingDelay(
                                consecutiveFailures: quoteConsecutiveFailures
                            )
                        )
                    )
                } catch {
                    return
                }
                guard !Task.isCancelled, scenePhase == .active else { return }
                guard TradeHomeLifecycleOwnership.shared.owns(
                    .quote,
                    token: tradeHomeLifecycleToken
                ) else { return }
                await refreshLiveTradeMonitoring()
            }
        }
        .task(id: pollingIdentity) {
            guard TradeHomeRefreshPolicy.shouldStartPolling(
                isActive: scenePhase == .active,
                isVisible: tradeHomeVisible
            ), canUseTradeAI else { return }
            TradeHomeLifecycleOwnership.shared.claim(
                .analysis,
                token: tradeHomeLifecycleToken
            )
            #if DEBUG
            print("[AnalysisRefresh] owner=trade_home reason=lifecycle action=start symbol=\(selectedSymbol.requestSymbol)")
            #endif
            while !Task.isCancelled {
                do {
                    try await Task.sleep(
                        for: .seconds(
                            TradeHomeRefreshPolicy.opportunityFreshness
                        )
                    )
                } catch {
                    return
                }
                guard !Task.isCancelled, scenePhase == .active else { return }
                guard TradeHomeLifecycleOwnership.shared.owns(
                    .analysis,
                    token: tradeHomeLifecycleToken
                ) else { return }
                if TradeHomeRefreshPolicy.shouldRunAnalysis(
                    trigger: .appearance,
                    isFresh: opportunityIsFresh
                ) {
                    await loadTradeOpportunity()
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else {
                dashboardAnalysisTask?.cancel()
                dashboardAnalysisTask = nil
                cancelSymbolTasks()
                symbolRequestID = UUID()
                TradeHomeLifecycleOwnership.shared.release(
                    .quote,
                    token: tradeHomeLifecycleToken
                )
                TradeHomeLifecycleOwnership.shared.release(
                    .analysis,
                    token: tradeHomeLifecycleToken
                )
                #if DEBUG
                print("[RefreshOwner] owner=trade_home reason=scene-\(phase) action=cancelled")
                #endif
                return
            }
            guard phase == .active, tradeHomeVisible else { return }
            valuationClock = Date() // Re-age visible observations before awaiting network.
            currentTradeAlert = nil
            alertTargetTradeID = nil
            Task {
                await loadPortfolioMarks(force: true)
                #if DEBUG
                print("[RefreshOwner] owner=trade_home_quote reason=foreground_refresh action=start symbol=\(selectedSymbol.requestSymbol)")
                #endif
                await refreshSelectedMarketIntelligence()
            }
        }
        .onChange(of: selectedDashboardAccountID) { _, _ in
            let requestID = UUID()
            symbolRequestID = requestID
            clearSymbolSpecificContent()
            dashboardAnalysisTask?.cancel()
            cancelSymbolTasks()
            Task {
                await loadSymbolSpecificContent(for: selectedSymbol, requestID: requestID, forceQuote: true)
            }
        }
        .onChange(of: selectedSymbol) { oldSymbol, newSymbol in
            UserDefaults.standard.set(
                newSymbol.requestSymbol,
                forKey: Self.selectedMarketKey
            )
            print(
                "[MarketSelection] old=\(oldSymbol.tradeSymbol) "
                + "new=\(newSymbol.tradeSymbol) reason=user-selection"
            )
            let requestID = UUID()
            symbolRequestID = requestID
            clearSymbolSpecificContent()
            dashboardAnalysisTask?.cancel()
            cancelSymbolTasks()
            Task {
                await loadSymbolSpecificContent(
                    for: newSymbol,
                    requestID: requestID,
                    forceQuote: true
                )
            }
        }
        .onDisappear {
            tradeHomeVisible = false
            dashboardAnalysisTask?.cancel()
            dashboardAnalysisTask = nil
            cancelSymbolTasks()
            TradeHomeLifecycleOwnership.shared.release(
                .quote,
                token: tradeHomeLifecycleToken
            )
            TradeHomeLifecycleOwnership.shared.release(
                .analysis,
                token: tradeHomeLifecycleToken
            )
            #if DEBUG
            print("[RefreshOwner] owner=trade_home_quote reason=disappear action=cancelled symbol=\(selectedSymbol.requestSymbol)")
            #endif
        }
    }

    // A nominal boundary prevents the full content tuple from being carried
    // through every modifier temporary in DashboardView.body. The physical
    // Debug crash held ~502 KiB in that parent frame before constructing quotes.
    private struct DashboardContent: View {
        let dashboard: DashboardView

        var body: some View {
            #if os(macOS)
            GeometryReader { geometry in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        dashboard.brandHeroSection
                        if dashboard.currentTradeAlert?.flashAlert == true { dashboard.emergencyTopStrip }
                        dashboard.headerSection
                        dashboard.symbolSearchSection
                        dashboard.symbolShortcutSection
                        dashboard.selectedWatchlistShortcutSection
                        if geometry.size.width >= 840 {
                            HStack(alignment: .top, spacing: 20) {
                                desktopMarket.frame(maxWidth: .infinity)
                                desktopPositions.frame(width: min(380, geometry.size.width * 0.34))
                            }
                        } else {
                            desktopMarket
                            desktopPositions
                        }
                    }
                    .frame(maxWidth: 1440)
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .top)
                }
            }
            #else
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    dashboard.brandHeroSection

                    if dashboard.currentTradeAlert?.flashAlert == true {
                        dashboard.emergencyTopStrip
                    }

                    dashboard.headerSection
                    dashboard.symbolSearchSection
                    dashboard.symbolShortcutSection
                    dashboard.selectedWatchlistShortcutSection
                    dashboard.quoteSection
                    dashboard.pnlSummarySection
                    if dashboard.canUseTradeAI {
                        dashboard.preTradeContextSection
                        dashboard.tradeOpportunitySection
                    }

                    dashboard.tradeAlertSection
                    dashboard.activeTradesSection
                    DisclosureGroup("Accounts · grouped positions & P/L") { dashboard.accountGroupsSection }
                    dashboard.calendarShortcutSection
                    DisclosureGroup("Performance summary") { dashboard.tradeStatsSection }
                }
                .padding()
            }
            #endif
        }

        private var desktopMarket: some View {
            VStack(alignment: .leading, spacing: 16) {
                dashboard.quoteSection
                dashboard.pnlSummarySection
                if dashboard.canUseTradeAI {
                    dashboard.preTradeContextSection
                    dashboard.tradeOpportunitySection
                }
                dashboard.tradeAlertSection
            }
        }

        private var desktopPositions: some View {
            VStack(alignment: .leading, spacing: 16) {
                dashboard.activeTradesSection
                DisclosureGroup("Accounts · grouped positions & P/L") { dashboard.accountGroupsSection }
                dashboard.calendarShortcutSection
                DisclosureGroup("Performance summary") { dashboard.tradeStatsSection }
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            #if os(macOS)
            HStack(alignment: .center) { headerIdentitySection; Spacer(); headerStatusSection }
            #else
            headerIdentitySection
            headerStatusSection
            #endif
            #if os(macOS)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { headerAdminLink; headerWorkspaceLink }.frame(maxWidth: 720)
                VStack(alignment: .leading, spacing: 8) { headerAdminLink; headerWorkspaceLink }
            }
            #else
            headerAdminLink
            headerWorkspaceLink
            #endif
            #if os(macOS)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { workstationDestinations }
                VStack(alignment: .leading, spacing: 8) { workstationDestinations }
            }
            #else
            workstationDestinations
            #endif
            headerStatsSection
            if !BrokerRoomAccessPolicy.permits(AuthSessionCoordinator.shared.capabilityProfile) { headerQuickEntryButton }
            headerBrokerAccountsLink
        }
    }

    private var headerIdentitySection: some View {
        HStack(spacing: 12) {
            Image(systemName: selectedSymbol.systemImage)
                .font(.title2)
                .foregroundStyle(AppTheme.gold)
                .frame(width: 44, height: 44)
                .background(AppTheme.cardBlack)
                .overlay {
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(AppTheme.cardStroke, lineWidth: 1)
                }
                .clipShape(RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 2) {
                Text("TradeChaser")
                    .font(AppTheme.desktopCompactTitle)
                    .foregroundStyle(AppTheme.primaryText)

                Text(Date.now.formatted(date: .abbreviated, time: .shortened))
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }

    @ViewBuilder
    private var headerStatusSection: some View {
        Text("Engine: \(backendStatus)")
            .font(.subheadline)
            .foregroundStyle(AppTheme.secondaryText)

        if let errorMessage {
            Text(errorMessage)
                .font(.caption.bold())
                .foregroundStyle(AppTheme.danger)
        }
    }

    @ViewBuilder
    private var headerAdminLink: some View {
        if isAdmin {
            NavigationLink {
                AdminHomeView(accessToken: accessToken)
            } label: {
                Label("Admin Panel", systemImage: "shield.lefthalf.filled")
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

    private var headerWorkspaceLink: DashboardWorkspaceHeaderLink {
        DashboardWorkspaceHeaderLink(
            isSecretOrAdmin: isSecretOrAdmin,
            accessToken: accessToken,
            symbol: selectedSymbol.tradeSymbol,
            activeBrokerForWorkspace: activeBrokerForWorkspace,
            activeAccountKeyForWorkspace: activeAccountKeyForWorkspace
        )
    }

    // Keep the conditional navigation composition behind a concrete type boundary.
    // Expanding it into the seven-child header tuple crashes metadata decoding on device.
    private struct DashboardWorkspaceHeaderLink: View {
        @ObservedObject private var session = AuthSessionCoordinator.shared
        let isSecretOrAdmin: Bool
        let accessToken: String
        let symbol: String
        let activeBrokerForWorkspace: String?
        let activeAccountKeyForWorkspace: String?

        @ViewBuilder
        var body: some View {
            if BrokerRoomAccessPolicy.permits(session.capabilityProfile) {
                NavigationLink {
                    BrokerRoomView(accessToken: accessToken, initialProvider: activeBrokerForWorkspace,
                                   initialAccountID: activeAccountKeyForWorkspace.flatMap(UUID.init(uuidString:)))
                } label: {
                    Label("Accounts · Batcave", systemImage: "building.2.crop.circle")
                        .font(.headline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppTheme.deepBlack)
                .background(
                    LinearGradient(
                        colors: [AppTheme.softGold, AppTheme.gold],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private var workstationDestinations: DashboardWorkstationDestinations {
        DashboardWorkstationDestinations(dashboard: self)
    }

    private struct DashboardWorkstationDestinations: View {
        @ObservedObject private var session = AuthSessionCoordinator.shared
        let dashboard: DashboardView
        @ViewBuilder var body: some View {
        if BrokerRoomAccessPolicy.permits(session.capabilityProfile) {
            NewTradeButton(accessToken: dashboard.accessToken,
                accountID: dashboard.activeAccountKeyForWorkspace.flatMap(UUID.init(uuidString:)),
                symbol: dashboard.selectedSymbol.tradeSymbol)
            Menu {
                NavigationLink {
                    MarketDetailView(requestSymbol: dashboard.selectedSymbol.requestSymbol, displayName: dashboard.selectedSymbol.displayName,
                                     tradeSymbol: dashboard.selectedSymbol.tradeSymbol, accessToken: dashboard.accessToken,
                                     broker: dashboard.activeBrokerForWorkspace, accountKey: dashboard.activeAccountKeyForWorkspace)
                } label: { Label("Charts, analysis & planning", systemImage: "chart.xyaxis.line") }
                Button("Record trade / journal", systemImage: "square.and.pencil") { dashboard.showingQuickEntry = true }
                NavigationLink { TradingCalendarView(accessToken: dashboard.accessToken, accountKey: dashboard.activeAccountKeyForWorkspace) } label: {
                    Label("Journal, calendar & performance", systemImage: "calendar")
                }

            } label: {
                Label("Trader OS · tools & journal", systemImage: "slider.horizontal.3")
                    .font(.headline).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
            }
            if dashboard.isAdmin {
                NavigationLink { AdminAutoTraderView(accessToken: dashboard.accessToken) } label: {
                    Label("Auto Trader · monitoring", systemImage: "waveform.path.ecg").font(.subheadline.bold())
                }
            }
        }
    }

    }

    private var headerStatsSection: some View {
        #if os(macOS)
        HStack(spacing: 20) {
            Label("\(trades.count) open trades", systemImage: "chart.line.uptrend.xyaxis")
            Label("Watching \(selectedSymbol.displayName)", systemImage: selectedSymbol.systemImage)
        }.font(.callout).padding(.vertical, 4)
        #else
        HStack(spacing: 12) {
            statCard(
                title: "Open Trades",
                value: "\(trades.count)",
                systemImage: "chart.line.uptrend.xyaxis"
            )

            statCard(
                title: "Watching",
                value: selectedSymbol.displayName,
                systemImage: selectedSymbol.systemImage
            )
        }
        #endif
    }

    private var headerQuickEntryButton: some View {
        Button {
            showingQuickEntry = true
        } label: {
            Label("Quick Log Trade", systemImage: "plus.circle.fill")
                .font(.headline.bold())
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
        .foregroundStyle(AppTheme.deepBlack)
        .background(
            LinearGradient(
                colors: [AppTheme.gold, AppTheme.softGold],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var headerBrokerAccountsLink: DashboardBrokerAccountsHeaderLink {
        DashboardBrokerAccountsHeaderLink(accessToken: accessToken)
    }

    // As with the workspace link, keep this navigation type out of the header's
    // opaque tuple. On physical iPhone its metadata expansion exhausted the stack.
    private struct DashboardBrokerAccountsHeaderLink: View {
        let accessToken: String
        @ObservedObject private var session = AuthSessionCoordinator.shared

        @ViewBuilder var body: some View {
            if !BrokerRoomAccessPolicy.permits(session.capabilityProfile) {
            NavigationLink {
                BrokerAccountsView(accessToken: accessToken)
            } label: {
                Label("Broker Accounts", systemImage: "building.columns.fill")
                    .font(.headline.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            .foregroundStyle(AppTheme.gold)
            .background(AppTheme.cardBlack)
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(AppTheme.gold.opacity(0.35), lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private var tradeStatsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Trade Performance")

            if let stats = tradeStats {
                let money: (Double) -> String = { LaunchAccountingPolicy.monetaryText($0, currency: stats.currency) }
                let comparable = stats.monetaryTotalsComparable != false
                let displayPnl = stats.totalNetPnl ?? stats.totalRealizedPnl
                let grossPnl = comparable ? stats.totalGrossPnl : nil
                let totalCosts = comparable ? stats.totalSupportedCosts : nil

                HStack(spacing: 12) {
                    statCard(title: "Win Rate", value: formatPercent(stats.winRate), systemImage: "target")
                    statCard(title: "Net P/L", value: comparable ? money(displayPnl) : "Currency unavailable", systemImage: displayPnl >= 0 ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                }

                HStack(spacing: 12) {
                    statCard(title: "Gross P/L", value: grossPnl.map(money) ?? "Unavailable", systemImage: "chart.line.uptrend.xyaxis")
                    statCard(title: "Costs", value: totalCosts.map { money(-abs($0)) } ?? "Unavailable", systemImage: "minus.circle.fill")
                }

                HStack(spacing: 12) {
                    statCard(title: "Closed Trades", value: "\(stats.totalClosedTrades)", systemImage: "checkmark.circle.fill")
                    statCard(title: "Winning Trades", value: "\(stats.winningTrades)", systemImage: "shield.checkered")
                }

                HStack(spacing: 12) {
                    statCard(title: "Avg Win", value: comparable ? (stats.avgWin.map { money($0) } ?? "--") : "Unavailable", systemImage: "plus.circle.fill")
                    statCard(title: "Avg Loss", value: comparable ? (stats.avgLoss.map { money($0) } ?? "--") : "Unavailable", systemImage: "minus.circle.fill")
                }

                if !comparable {
                    Text("Monetary totals unavailable: mixed or unknown account currencies.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let count = stats.unconfirmedClosedTrades, count > 0 {
                    Text("\(count) unconfirmed closed records excluded from outcomes.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text("Net P/L subtracts broker costs when available. Gross P/L is before commission, spread, swap, routing, and other fees.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            } else {
                unavailableCard(
                    title: "No Performance Yet",
                    message: "Your trade performance will appear after trades are logged and closed."
                )
            }
        }
    }

    private var calendarShortcutSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Trading Calendar")

            NavigationLink {
                TradingCalendarView(accessToken: accessToken)
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.title2.bold())
                        .foregroundStyle(AppTheme.softGold)
                        .frame(width: 44, height: 44)
                        .background(AppTheme.softGold.opacity(0.10))
                        .clipShape(RoundedRectangle(cornerRadius: 13))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Review Real Trading Performance")
                            .font(.headline.bold())
                            .foregroundStyle(AppTheme.primaryText)

                        Text(
                            "Free and Gold users can review daily broker-linked trades, confirmed P/L, and outcomes needing verification."
                        )
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                        .multilineTextAlignment(.leading)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundStyle(AppTheme.gold)
                }
                .padding()
                .background(AppTheme.cardBlack)
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(AppTheme.gold.opacity(0.25), lineWidth: 1)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18))
            }
            .buttonStyle(.plain)
        }
    }
    
    private var selectedWatchlistShortcutSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if AuthSessionCoordinator.shared.capabilityProfile?.canUseMarketDiscovery == true {
            Button { showingDiscover = true } label: {
                Label("Discover opportunities", systemImage: "binoculars")
            }
            }

            HStack {
                sectionTitle("Selected Watchlist")

                Spacer()

                if dashboardWatchlists.count > 1 {
                    Picker("Watchlist", selection: Binding(
                        get: { selectedDashboardWatchlistId },
                        set: { newValue in
                            selectedDashboardWatchlistId = newValue
                        }
                    )) {
                        ForEach(dashboardWatchlists) { watchlist in
                            Text(watchlist.title).tag(UUID?.some(watchlist.id))
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(AppTheme.gold)
                }
            }

            if selectedDashboardWatchSymbols.isEmpty {
                unavailableCard(
                    title: "No Symbols Saved",
                    message: "Open Full Watchlist to add symbols."
                )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(selectedDashboardWatchSymbols) { symbol in
                            symbolButton(
                                title: symbol.displayName,
                                systemImage: symbol.systemImage,
                                isSelected: selectedSymbol == symbol
                            ) {
                                selectSymbol(symbol)
                            }
                        }
                    }
                }
            }
        }
    }

    private var symbolSearchSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Search Any Ticker")

            HStack(spacing: 10) {
                customSymbolTextField

                Button {
                    searchCustomSymbol()
                } label: {
                    Text("Search")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppTheme.deepBlack)
                .background(AppTheme.gold)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .disabled(customSymbolText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(customSymbolText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1)
            }

            if !customSymbolSuggestions.isEmpty {
                symbolSuggestionStrip(customSymbolSuggestions) { item in
                    errorMessage = nil
                    isSymbolSearchFocused = false
                    customSymbolText = ""
                    selectSymbol(item)
                }
            }

            Button {
                isSymbolSearchFocused = false
                showingWatchlist = true
            } label: {
                Label("Open Full Watchlist", systemImage: "list.bullet.rectangle.fill")
                    .font(.headline.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            .foregroundStyle(AppTheme.gold)
            .background(AppTheme.cardBlack)
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(AppTheme.gold.opacity(0.35), lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))

            Text("Search matches presets first so NQ, ES, Gold, Silver, Oil, and Bitcoin route to the correct market symbols. Custom symbols can be saved in the full watchlist.")
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)
        }
        .sheet(isPresented: $showingWatchlist, onDismiss: {
            Task {
                await loadDashboardWatchlists(force: true)
            }
        }) {
            WatchlistView(accessToken: accessToken) { symbol in
                guard let watchSymbol = WatchSymbol.resolve(symbol) else {
                    errorMessage = "Enter a real ticker like AAPL, BTC, Gold, or Silver."
                    return
                }

                selectSymbol(watchSymbol)
                showingWatchlist = false
            }
        }
    }
    
    private var trailingToolbarPlacement: ToolbarItemPlacement {
    #if os(iOS)
        return .topBarTrailing
    #else
        return .automatic
    #endif
    }

    private var symbolShortcutSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Watchlist")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(quickWatchlist) { symbol in
                        symbolButton(
                            title: symbol.displayName,
                            systemImage: symbol.systemImage,
                            isSelected: selectedSymbol == symbol
                        ) {
                            selectSymbol(symbol)
                        }
                    }

                    Button {
                        showingWatchlist = true
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "ellipsis.circle.fill")
                                .font(.title3)
                                .foregroundStyle(AppTheme.gold)

                            Text("More")
                                .font(.caption.bold())
                                .foregroundStyle(AppTheme.primaryText)
                        }
                        .frame(width: 86, height: 86)
                        .background(AppTheme.cardBlack)
                        .overlay {
                            RoundedRectangle(cornerRadius: 18)
                                .stroke(AppTheme.gold.opacity(0.45), lineWidth: 1)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var quoteSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Live Market")
            if !brokerAccounts.isEmpty {
                Picker("Account context", selection: $selectedDashboardAccountID) {
                    Text("General market").tag(String?.none)
                    ForEach(brokerAccounts) { account in
                        Text("\(account.broker) · \(account.accountName ?? account.accountId)\(marketContextAvailable(account) ? "" : " — source unavailable")")
                            .tag(Optional(String(describing: account.id).lowercased()))
                            .disabled(!marketContextAvailable(account))
                    }
                }
                .pickerStyle(.menu)
            }

            if selectedMarketContextUnavailable || brokerAccounts.contains(where: { !marketContextAvailable($0) }) {
                Text(unavailableIBKRMessage).font(.caption).foregroundStyle(.secondary)
            }
            if selectedMarketContextUnavailable {
                Button("Use General market") { selectedDashboardAccountID = nil }
            }
            if let quote = currentQuote, !selectedMarketContextUnavailable {
                let context = marketBrokerContext(for: selectedSymbol)
                NavigationLink {
                    MarketDetailView(
                        requestSymbol: selectedSymbol.requestSymbol,
                        displayName: selectedSymbol.displayName,
                        tradeSymbol: selectedSymbol.tradeSymbol,
                        accessToken: accessToken,
                        broker: context.provider,
                        accountKey: context.accountId,
                        connectionID: context.connectionID,
                        instrumentID: context.instrumentID
                    )
                } label: {
                    DashboardQuoteCard(
                        quote: quote,
                        displayName: selectedSymbol.displayName,
                        price: formatPrice(quote.price),
                        change: formatSigned(quote.change),
                        percentChange: formatSigned(quote.percentChange),
                        volume: formatVolume(quote.volume),
                        tint: quoteTint(quote),
                        valuationClock: valuationClock,
                        lastQuoteUpdate: lastQuoteUpdate
                    )
                }
                .buttonStyle(.plain)
            } else {
                unavailableCard(
                    title: "No Market Price",
                    message: "Search a symbol or pull down to refresh the current watchlist price."
                )
            }
        }
    }
    
    private var preTradeContextSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Pre-Trade Context")

            if preTradeLoading {
                ProgressView()
                    .tint(AppTheme.gold)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(AppTheme.cardBlack)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
            } else if selectedMarketContextUnavailable {
                unavailableCard(title: "IBKR source unavailable", message: unavailableIBKRMessage)
            } else if let preTradeContext {
                PreTradeContextCard(
                    context: preTradeContext,
                    isLoading: preTradeLoading,
                    errorMessage: preTradeError
                ) {
                    Task {
                        await loadPreTradeContext()
                    }
                }
            } else if let preTradeError {
                unavailableCard(
                    title: "Pre-Trade Context Unavailable",
                    message: preTradeError
                )
            } else {
                unavailableCard(
                    title: "No Pre-Trade Context",
                    message: "Pre-trade setup will load for \(selectedSymbol.displayName)."
                )
            }
        }
    }
    private var tradeOpportunitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Trade Opportunity")

            if selectedMarketContextUnavailable {
                unavailableCard(title: "IBKR source unavailable", message: unavailableIBKRMessage)
            } else if let tradeOpportunity {
                TradeOpportunityCard(opportunity: tradeOpportunity)
            } else if let tradeOpportunityError {
                unavailableCard(title: "Trade Opportunity Unavailable", message: tradeOpportunityError)
            } else {
                unavailableCard(title: "No Opportunity Yet", message: "Opportunity engine will load for \(selectedSymbol.displayName).")
            }
        }
    }
    
    private func loadTradeOpportunity() async {
        guard !selectedMarketContextUnavailable else { tradeOpportunityError = unavailableIBKRMessage; return }
        let requestedSymbol = selectedSymbol
        let requestID = symbolRequestID
        tradeOpportunityError = nil
        let result = await loadTradeOpportunityValue(for: requestedSymbol)
        guard let opportunity = result.value else {
            if requestID == symbolRequestID,
               selectedSymbol == requestedSymbol,
               let error = result.error {
                tradeOpportunityError = error
            }
            return
        }
        guard requestID == symbolRequestID,
              selectedSymbol == requestedSymbol,
              opportunity.symbol.caseInsensitiveCompare(
                requestedSymbol.requestSymbol
              ) == .orderedSame else {
            return
        }
        tradeOpportunity = opportunity
        lastOpportunityFetchTime = Date()
        lastOpportunityFetchSymbol = requestedSymbol.requestSymbol
        deliverOpportunityNotification(opportunity)
    }
    
    
    private var pnlSummarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Selected Symbol P/L")

            HStack(spacing: 12) {
                statCard(
                    title: "Open P/L",
                    value: selectedOpenPnl.map(formatMoney) ?? "Unavailable",
                    systemImage: (selectedOpenPnl ?? 0) >= 0
                        ? "arrow.up.circle.fill"
                        : "arrow.down.circle.fill"
                )

                statCard(
                    title: "Account Impact",
                    value: selectedOpenPnlPercent.map { formatPercent($0) } ?? "--",
                    systemImage: "percent"
                )
            }

            Text("P/L uses broker/current price when available. Account totals group trades by broker account key.")
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)

            if filteredTrades.contains(where: { $0.providerKey == "ibkr" && !$0.isLivePosition }) {
                Text("Includes last-known IBKR P/L • stale snapshot, not a live valuation.")
                    .font(.caption2.bold())
                    .foregroundStyle(.orange)
            }

            if selectedUnavailablePnlCount > 0 {
                Text(
                    "\(selectedUnavailablePnlCount) matching position"
                    + (selectedUnavailablePnlCount == 1 ? "" : "s")
                    + " unavailable because authoritative P/L is not known."
                )
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
                .accessibilityIdentifier("selected-symbol-unavailable-pnl-count")
            }
        }
    }

    private var accountGroupsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Grouped Account P/L")

            if accountGroups.isEmpty {
                unavailableCard(
                    title: "No Account Groups",
                    message: "Open trades will group here by broker account key."
                )
            } else {
                ForEach(accountGroups) { group in
                    accountGroupCard(group)
                }
            }
        }
    }

    private var tradeAlertSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Trade Alert")

            if !canUsePaidTradeAlerts {
                AppUnavailableView(
                    title: "Trade Alerts with Gold",
                    systemImage: "bell.badge.fill",
                    message: "Gold watches active trades for meaningful opportunity, Profit Protection, and thesis-change alerts."
                )
            } else if let alert = currentTradeAlert, let target = trades.first(where: { $0.id == alertTargetTradeID }), valuation(for: target).state() == "fresh" {
                TradeAlertCard(
                    alert: alert,
                    onSelectOption: handleAlertResponse
                )
            } else {
                TradeHomeMarketActionCard(
                    opportunity: tradeOpportunity,
                    quote: currentQuote,
                    symbol: selectedSymbol.requestSymbol
                )
            }
        }
    }

    private var activeTradesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Open Trades")

            if accountGroups.isEmpty {
                unavailableCard(
                    title: "No Open Trades",
                    message: "No open trades are currently recorded."
                )
            } else {
                ForEach(accountGroups) { group in
                    openTradeAccountGroup(group)
                }
            }
        }
    }

    private func openTradeAccountGroup(_ group: AccountTradeGroup) -> some View {
        let isExpanded = expandedOpenTradeAccountIDs.contains(group.id)
        let tint: Color = (group.openPnl ?? 0) >= 0 ? .green : .red

        return VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    if isExpanded {
                        expandedOpenTradeAccountIDs.remove(group.id)
                    } else {
                        expandedOpenTradeAccountIDs.insert(group.id)
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(group.broker) — \(group.accountName)")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primaryText)
                        Text(TradePresentationPolicy.activityCountLabel(
                            subtypes: group.trades.map(\.activitySubtype)
                        ))
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                    Spacer()
                    Text(group.currencyComparable ? (group.openPnl.map { $0.formatted(.currency(code: group.currencyCode ?? "USD")) } ?? "P/L unavailable") : "Total unavailable: currency not comparable")
                        .font(.subheadline.bold())
                        .foregroundStyle(tint)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundStyle(AppTheme.secondaryText)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Text(groupPriceFreshness(group))
                .font(.caption2.bold())
                .foregroundStyle(AppTheme.secondaryText)
            if let stamp = group.trades.compactMap(\.lastBrokerConfirmationAt).sorted().first {
                Text("Broker observation: \(brokerObservationTime(stamp)) • marks may differ from a later broker screen")
                    .font(.caption2).foregroundStyle(.secondary)
            }

            if group.unavailablePnlCount > 0 {
                Text("Partial P/L • \(group.unavailablePnlCount) position(s) unavailable")
                    .font(.caption2).foregroundStyle(.orange)
            }

            HStack(spacing: 12) {
                if let startingBalance = group.startingBalance {
                    metricText("Account Size", formatPlainMoney(startingBalance))
                }
                if let currentEquity = group.currentEquity {
                    metricText("Equity", formatPlainMoney(currentEquity))
                }
                if let accountType = group.accountType {
                    metricText("Model", accountType)
                }
                if let accountStatus = group.accountStatus {
                    metricText("Status", accountStatus.capitalized)
                }
            }

            if let remaining = group.dailyDrawdownRemaining,
               let limit = group.dailyDrawdownLimit,
               limit > 0 {
                Text("Daily drawdown remaining: \(formatMoney(remaining)) of \(formatMoney(limit))")
                    .font(.caption.bold())
                    .foregroundStyle(remaining <= limit * 0.25 ? .orange : AppTheme.secondaryText)
            } else {
                Text("Daily drawdown: unavailable from broker account data")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }

            if isExpanded {
                ForEach(group.trades) { trade in
                    VStack(alignment: .leading, spacing: 10) {
                        tradePnlStrip(for: trade)
                        TradeCardView(trade: trade)
                        if ManualPositionManagementPolicy.permits(AuthSessionCoordinator.shared.capabilityProfile),
                           let account = brokerAccounts.first(where: { $0.id.uuidString.lowercased() == trade.canonicalAccountId?.lowercased() }),
                           BrokerRoomContextPolicy.provider(account.broker) == "aqua",
                           let raw = account.brokerConnectionId, let connection = UUID(uuidString: raw),
                           let target = ManualPositionManagementPolicy.nativePositionID(externalID: trade.externalPositionId,
                                account: account.id, connection: connection) {
                            NavigationLink {
                                ManualPositionManagementView(account: account, connection: connection, accessToken: accessToken, initialPositionID: target)
                                    .id("manual|\(AuthSessionCoordinator.shared.sessionGeneration)|\(account.id)|\(connection)|\(target)")
                            } label: {
                                Label("Manage \(trade.symbol) · \(target)", systemImage: "slider.horizontal.3")
                            }.buttonStyle(.borderedProminent)
                        }
                        if isSecretOrAdmin,
                           trade.brokerInstrumentContext != nil {
                            NavigationLink {
                                MarketDetailView(requestSymbol: trade.brokerInstrumentContext?.canonicalSymbol ?? trade.canonicalSymbol ?? trade.symbol,
                                    displayName: trade.marketDisplaySymbol, tradeSymbol: trade.symbol, accessToken: accessToken,
                                    broker: trade.providerKey, accountKey: trade.canonicalAccountId ?? trade.brokerAccountId,
                                    connectionID: trade.connectionId, instrumentID: trade.providerPair ?? trade.providerSymbol)
                            } label: {
                                Label(
                                    trade.activitySubtype == "spotHolding"
                                        ? "Analyze Holding" : "Analyze Trade",
                                    systemImage: "waveform.path.ecg"
                                )
                            }
                            .buttonStyle(.bordered)
                            .tint(AppTheme.softGold)
                        }
                        TradeActionPanel(
                            trade: trade,
                            currentQuotePrice: displayPrice(for: trade)
                        ) { prompt in
                            activePrompt = prompt
                        }
                    }
                    .padding(.top, 6)
                }
            }
        }
        .padding()
        .background(AppTheme.cardBlack)
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .stroke(tint.opacity(0.34), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func accountGroupCard(_ group: AccountTradeGroup) -> some View {
        let isExpanded = expandedGroupedAccountIDs.contains(group.id)
        let tint: Color = (group.openPnl ?? 0) >= 0 ? .green : .red

        return VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    if isExpanded {
                        expandedGroupedAccountIDs.remove(group.id)
                    } else {
                        expandedGroupedAccountIDs.insert(group.id)
                    }
                }
            } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.broker)
                        .font(.headline)
                        .foregroundStyle(AppTheme.primaryText)

                    Text(group.accountName)
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(group.currencyComparable ? (group.openPnl.map { $0.formatted(.currency(code: group.currencyCode ?? "USD")) } ?? "P/L unavailable") : "Total unavailable: currency not comparable")
                        .font(.headline.bold())
                        .foregroundStyle(tint)

                    Text(groupPriceFreshness(group))
                        .font(.caption2.bold())
                        .foregroundStyle(
                            groupPriceFreshness(group) == "Fresh broker marks"
                                ? AppTheme.secondaryText
                                : Color.orange
                        )
                }
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .foregroundStyle(AppTheme.secondaryText)
            }
            .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if group.unavailablePnlCount > 0 {
                Text("Partial P/L • \(group.unavailablePnlCount) position(s) unavailable")
                    .font(.caption2).foregroundStyle(.orange)
            }

            HStack {
                metricText("Positions", "\(group.tradeCount)")
                metricText(
                    "Current",
                    currentMarketValue(for: group)
                )
            }

            if isExpanded {
            ForEach(group.trades) { trade in
                if isSecretOrAdmin {
                    NavigationLink {
                        MarketDetailView(requestSymbol: trade.brokerInstrumentContext?.canonicalSymbol ?? trade.canonicalSymbol ?? trade.symbol,
                            displayName: trade.marketDisplaySymbol, tradeSymbol: trade.symbol, accessToken: accessToken,
                            broker: trade.providerKey, accountKey: trade.canonicalAccountId ?? trade.brokerAccountId,
                            connectionID: trade.connectionId, instrumentID: trade.providerPair ?? trade.providerSymbol)
                    } label: {
                        Label("Analyze \(trade.marketDisplaySymbol)", systemImage: "chart.xyaxis.line")
                    }
                    .buttonStyle(.bordered)
                    groupedTradeNavigationRow(trade)
                } else {
                    groupedTradeNavigationRow(trade)
                }
            }
            }
        }
        .padding()
        .background(AppTheme.cardBlack)
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .stroke(tint.opacity(0.34), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func groupedTradeNavigationRow(
        _ trade: LoggedTradeResponse
    ) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(
                    (trade.assetDisplayName ?? portfolioMarks[trade.id]?.displaySymbol
                        ?? trade.marketDisplaySymbol)
                    + (trade.activitySubtype == "spotHolding"
                        ? " • \(trade.canonicalAsset ?? trade.marketDisplaySymbol)"
                        : " • \(trade.direction.uppercased())")
                )
                    .font(.subheadline.bold())
                    .foregroundStyle(AppTheme.primaryText)

                Text(trade.brokerAccountName
                    ?? trade.accountGroupKey
                    ?? trade.brokerAccountId
                    ?? "Broker account")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)

                Text(
                    trade.activitySubtype == "spotHolding"
                        ? "Spot holding • \(trade.brokerFreshness.map(CustomerPresentation.freshness) ?? trade.positionTruthLabel)"
                        : (trade.isLivePosition
                            ? (trade.entrySource == "broker_position_snapshot" ? "Broker position" : (trade.sourceType == "broker_synced" ? "Broker synced" : "Manual record"))
                            : trade.positionTruthLabel)
                )
                    .font(.caption2.bold())
                    .foregroundStyle(
                        trade.isLivePosition && trade.sourceType == "broker_synced"
                            ? AppTheme.softGold
                            : AppTheme.secondaryText
                    )

                Text(trade.activitySubtype == "spotHolding"
                    ? "Mark \(formatPrice(displayPrice(for: trade))) • Value \(trade.marketValue.map(formatMoney) ?? "Unavailable")"
                    : "Entry \(trade.knownEntryPrice.map(formatPrice) ?? "Unavailable") • Current \(formatPrice(displayPrice(for: trade)))")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.secondaryText)

                Text(
                    "Size \(trade.quantity.map(formatVolume) ?? "Unavailable") • "
                    + tradePriceSourceLabel(trade)
                )
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
            }

            Spacer()

            Text(estimatedOpenPnl(for: trade).map(formatMoney) ?? unavailablePnlReason(trade))
                .font(.subheadline.bold())
                .foregroundStyle((estimatedOpenPnl(for: trade) ?? 0) >= 0 ? .green : .red)

            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.secondaryText)
        }
        .padding(.top, 6)
        .contentShape(Rectangle())
    }

    private func tradePriceSourceLabel(_ trade: LoggedTradeResponse) -> String {
        let value = valuation(for: trade)
        if unavailableMarkIDs.contains(trade.id) {
            let reason = valuationFailure ?? .missingObservation
            return reason.label + " • " + (value.observationDate?.formatted(date: .abbreviated, time: .standard) ?? "observation time unknown")
        }
        return value.label(at: max(valuationClock, Date()))
    }

    private func tradePnlStrip(for trade: LoggedTradeResponse) -> some View {
        let pnl = estimatedOpenPnl(for: trade)
        let pnlPercent = estimatedOpenPnlPercent(for: trade)
        let tint: Color = (pnl ?? 0) >= 0 ? .green : .red

        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Open P/L")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)

                Text(pnl.map { formatMoney($0) } ?? unavailablePnlReason(trade))
                    .font(.headline.bold())
                    .foregroundStyle(tint)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("Impact")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)

                Text(pnlPercent.map { formatPercent($0) } ?? ValuationAvailability.missingInput.label)
                    .font(.headline.bold())
                    .foregroundStyle(tint)
            }
        }
        .padding()
        .background(AppTheme.cardBlack)
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .stroke(AppTheme.cardStroke, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func symbolSuggestionStrip(
        _ items: [WatchSymbol],
        onSelect: @escaping (WatchSymbol) -> Void
    ) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items) { item in
                    Button {
                        onSelect(item)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.displayName)
                                .font(.caption.bold())

                            Text(item.requestSymbol)
                                .font(.caption2)
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .foregroundStyle(AppTheme.gold)
                        .background(AppTheme.gold.opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var customSymbolTextField: some View {
        let field = TextField("Example: TQQQ, NQ, Gold, BTC", text: $customSymbolText)
            .appTextField()
            .foregroundStyle(AppTheme.primaryText)
            .tint(AppTheme.gold)
            .focused($isSymbolSearchFocused)
            .onSubmit {
                searchCustomSymbol()
            }

    #if os(iOS)
        return field
            .appInputCapitalization(.characters)
            .autocorrectionDisabled()
            .submitLabel(.search)
    #else
        return field
    #endif
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 20, weight: .black, design: .rounded))
            .foregroundStyle(AppTheme.softGold)
    }

    private func unavailableCard(title: String, message: String) -> some View {
        AppUnavailableView(
            title: title,
            systemImage: "tray",
            message: message
        )
    }

    private func searchCustomSymbol() {
        let cleaned = WatchSymbol.normalizedInput(customSymbolText)

        guard !cleaned.isEmpty else { return }

        guard let resolved = WatchSymbol.resolve(cleaned) else {
            errorMessage = "Enter a real ticker like AAPL, BTC, Gold, or Silver."
            return
        }

        errorMessage = nil

        if resolved.isCustom {
            saveCustomWatchSymbol(resolved)
        }

        selectSymbol(resolved)
    }
    private func loadDashboardWatchlists(force: Bool = false) async {
        if !force,
           let lastFetch = lastDashboardWatchlistFetchTime,
           Date().timeIntervalSince(lastFetch) < 60 {
            return
        }

        do {
            dashboardWatchlists = try await AppRefreshCoordinator.shared
                .watchlists(accessToken: accessToken, force: force)
            lastDashboardWatchlistFetchTime = Date()

            if !dashboardWatchlists.contains(where: {
                $0.id == selectedDashboardWatchlistId
            }) {
                selectedDashboardWatchlistId = dashboardWatchlists.first?.id
            }
        } catch {
            if error is CancellationError {
                return
            }
            print("⚠️ Could not load dashboard watchlists: \(error.localizedDescription)")
        }
    }

    

    private func saveCustomWatchSymbol(_ symbol: WatchSymbol) {
        var current = customWatchlist

        guard !current.contains(where: { $0.requestSymbol.uppercased() == symbol.requestSymbol.uppercased() }) else {
            return
        }

        current.append(symbol)
        persistCustomWatchlist(current)
    }


    private func persistCustomWatchlist(_ symbols: [WatchSymbol]) {
        guard let data = try? JSONEncoder().encode(symbols),
              let json = String(data: data, encoding: .utf8) else {
            return
        }

        customWatchlistData = json
    }

    private func selectSymbol(_ symbol: WatchSymbol) {
        selectedSymbol = symbol
        customSymbolText = ""
        isSymbolSearchFocused = false
    }

    private func loadDashboard(
        forceQuote: Bool = false,
        evaluateAlerts: Bool = true
    ) async {
        guard !isLoadingDashboard else { return }

        isLoadingDashboard = true
        defer { isLoadingDashboard = false }

        applyCachedCurrentUser()

        // Profile revalidation is owned globally and is never allowed to hold
        // the cached Trade Home shell behind a slow /me request.
        Task { await loadCurrentUser() }

        // ChaseINGreen core market intelligence is the critical path.
        // Broker/account availability must never block ticker intelligence.
        async let healthLoad: Void = loadHealth()
        async let watchlistLoad: Void = loadDashboardWatchlists(
            force: forceQuote
        )
        async let quoteLoad: Void = loadQuote(
            force: forceQuote
        )
        async let tradesLoad: Bool = loadTrades()
        async let accountsLoad: Void = loadBrokerAccounts()

        _ = await (
            healthLoad,
            watchlistLoad,
            quoteLoad,
            tradesLoad,
            accountsLoad
        )

        await loadPortfolioMarks(force: forceQuote)

        // Statistics and analysis are background freshness work. They do not
        // race credential/profile restoration or gate the usable shell.
        dashboardAnalysisTask?.cancel()
        dashboardAnalysisTask = Task {
            await loadTradeStats()
            if canUseTradeAI && (forceQuote || !preTradeIsFresh) {
                await loadPreTradeContext()
            }
            if canUseTradeAI && (forceQuote || !opportunityIsFresh) {
                await loadTradeOpportunity()
            }
            if evaluateAlerts && canUsePaidTradeAlerts
                && (forceQuote || !alertIsFresh) {
                await loadTradeAlert()
            }
        }
    }

    @MainActor
    private func clearSymbolSpecificContent() {
        currentQuote = nil
        currentTradeAlert = nil
        preTradeContext = nil
        preTradeError = nil
        tradeOpportunity = nil
        tradeOpportunityError = nil
        lastQuoteUpdate = nil
        lastPreTradeFetchTime = nil
        lastOpportunityFetchTime = nil
        preTradeRequestSymbol = nil
        opportunityRequestSymbol = nil
    }

    private func loadSymbolSpecificContent(
        for symbol: WatchSymbol,
        requestID: UUID,
        forceQuote: Bool
    ) async {
        preTradeLoading = canUseTradeAI
        preTradeError = nil
        tradeOpportunityError = nil

        // Each selected-market request owns its own delivery path.
        //
        // A slow quote must not block Pre-Trade Context.
        // A slow context request must not block Trade Opportunity.
        // A slow opportunity request must not block the quote.
        //
        // Every delivery still validates the request generation and symbol
        // before it is allowed to mutate visible dashboard state.

        symbolQuoteTask = Task {
            let quote = await loadQuoteValue(
                for: symbol,
                force: forceQuote
            )

            guard requestID == symbolRequestID,
                  selectedSymbol == symbol else {
                return
            }

            if let value = quote.value {
                currentQuote = value
                lastQuoteFetchTime = Date()
                lastQuoteFetchSymbol = symbol.requestSymbol
                lastQuoteUpdate = Date()
                #if DEBUG
                let canonical = WatchSymbol.marketIdentity(symbol: symbol.requestSymbol).canonicalSymbol
                let debugPrice = value.price.map { String($0) } ?? "nil"
                let debugProvider = value.provider ?? "unknown"
                print(
                    "[MarketData] canonical=\(canonical) quoteDecoded=true "
                    + "price=\(debugPrice) provider=\(debugProvider) "
                    + "generation=\(requestID) published=true surface=dashboard"
                )
                #endif
            }
        }

        if canUseTradeAI {
            symbolContextTask = Task {
                let context = await loadPreTradeContextValue(
                    for: symbol
                )

                guard requestID == symbolRequestID,
                      selectedSymbol == symbol else {
                    return
                }

                preTradeLoading = false
                if let value = context.value {
                    preTradeContext = value
                    lastPreTradeFetchTime = Date()
                    lastPreTradeFetchSymbol = symbol.requestSymbol
                }
                preTradeError = context.error
            }

            symbolOpportunityTask = Task {
                let opportunity = await loadTradeOpportunityValue(
                    for: symbol
                )

                guard requestID == symbolRequestID,
                      selectedSymbol == symbol else {
                    return
                }

                if let value = opportunity.value {
                    tradeOpportunity = value
                    lastOpportunityFetchTime = Date()
                    lastOpportunityFetchSymbol = symbol.requestSymbol
                }
                tradeOpportunityError = opportunity.error

                if let value = opportunity.value,
                   value.symbol.caseInsensitiveCompare(
                       symbol.requestSymbol
                   ) == .orderedSame {
                    deliverOpportunityNotification(value)
                }
            }
        } else {
            preTradeLoading = false
            preTradeContext = nil
            preTradeError = nil
            tradeOpportunity = nil
            tradeOpportunityError = nil
        }

        // Trade alerts belong to the open-trade lifecycle, not to
        // selected-market navigation. Switching watch symbols must never
        // launch an expensive trade-alert evaluation.
    }

    @MainActor
    private func cancelSymbolTasks() {
        symbolQuoteTask?.cancel()
        symbolContextTask?.cancel()
        symbolOpportunityTask?.cancel()
        symbolQuoteTask = nil
        symbolContextTask = nil
        symbolOpportunityTask = nil
    }

    private func loadQuoteValue(
        for symbol: WatchSymbol,
        force: Bool
    ) async -> (value: QuoteResponse?, error: String?) {
        guard !selectedMarketContextUnavailable else { return (nil, unavailableIBKRMessage) }
        do {
            let context = marketBrokerContext(for: symbol)
            return (
                try await APIService.shared.fetchQuote(
                    for: symbol.requestSymbol,
                    provider: context.provider,
                    accountId: context.accountId,
                    connectionID: context.connectionID,
                    instrumentID: context.instrumentID,
                    accessToken: accessToken,
                    freshness: "active",
                    forceRefresh: force
                ),
                nil
            )
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    private func loadPreTradeContextValue(
        for symbol: WatchSymbol
    ) async -> (value: PreTradeContextResponse?, error: String?) {
        guard !selectedMarketContextUnavailable else { return (nil, unavailableIBKRMessage) }
        let requestSymbol = symbol.requestSymbol
        guard preTradeRequestSymbol != requestSymbol else {
            #if DEBUG
            print("[AnalysisRefresh] owner=trade_home_pretrade reason=duplicate action=coalesced symbol=\(requestSymbol)")
            #endif
            return (nil, nil)
        }
        preTradeRequestSymbol = requestSymbol
        defer {
            if preTradeRequestSymbol == requestSymbol {
                preTradeRequestSymbol = nil
            }
        }
        do {
            let context = marketBrokerContext(for: symbol)
            let request = PreTradeContextRequest(
                symbol: symbol.requestSymbol,
                broker: context.provider,
                accountKey: context.accountId,
                connectionID: context.connectionID,
                providerSymbol: context.instrumentID,
                useMatchTraderQuote: false,
                matchTraderAccountID: nil,
                includeMatchTraderTimeframes: false
            )

            return (
                try await APIService.shared.fetchPreTradeContext(
                    request,
                    accessToken: accessToken
                ),
                nil
            )
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    private func loadTradeOpportunityValue(
        for symbol: WatchSymbol
    ) async -> (value: TradeOpportunityResponse?, error: String?) {
        guard !selectedMarketContextUnavailable else { return (nil, unavailableIBKRMessage) }
        let requestSymbol = symbol.requestSymbol
        guard opportunityRequestSymbol != requestSymbol else {
            print(
                "[RefreshCoordinator] event=trade-opportunity "
                + "action=coalesced symbol=\(requestSymbol)"
            )
            return (nil, nil)
        }
        opportunityRequestSymbol = requestSymbol
        defer {
            if opportunityRequestSymbol == requestSymbol {
                opportunityRequestSymbol = nil
            }
        }
        do {
            let context = marketBrokerContext(for: symbol)
            let value = try await APIService.shared.fetchTradeOpportunity(
                symbol: requestSymbol,
                broker: context.provider,
                accountKey: context.accountId,
                connectionID: context.connectionID,
                providerSymbol: context.instrumentID,
                accessToken: accessToken
            )
            lastOpportunityFetchTime = Date()
            lastOpportunityFetchSymbol = requestSymbol
            return (value, nil)
        } catch {
            return (nil, error.localizedDescription)
        }
    }
    private func loadCurrentUser() async {
        if let user = AppRefreshCoordinator.shared.freshCachedProfile(
            accessToken: accessToken
        ) {
            applyCurrentUser(user)
            print("[RefreshCoordinator] event=dashboard-profile action=used-fresh-cache")
            return
        }
        do {
            let user = try await AppRefreshCoordinator.shared
                .revalidateProfile(
                    accessToken: accessToken,
                    trigger: "dashboard"
                )
            applyCurrentUser(user)
        } catch {
            // Connectivity and 5xx failures make the profile stale; they do
            // not manufacture Free/non-admin state. Authoritative 401/403 is
            // handled by the root authentication owner.
            print(
                "[AuthState] credentialState=valid profileState=stale "
                + "profileSource=cache profileFreshness=stale "
                + "reason=dashboard-revalidation-failed"
            )
        }
    }

    private func applyCachedCurrentUser() {
        guard let user = AppRefreshCoordinator.shared.cachedProfile(
            accessToken: accessToken
        ) else { return }
        applyCurrentUser(user)
    }

    private func applyCurrentUser(_ user: APIService.CurrentUserResponse) {
        isAdmin = user.isAdmin
        isSecret = user.isSecret
        workspaceAuthorization = user.internalWorkspaceAuthorization
        userPlan = user.plan ?? "free"
    }
    
    private func loadBrokerAccounts(force: Bool = false) async {
        do {
            brokerAccounts = try await AppRefreshCoordinator.shared
                .brokerAccounts(accessToken: accessToken, force: force)
        } catch {
            print("Could not load broker accounts: \(error.localizedDescription)")
        }
    }
    
    private func loadHealth() async {
        do {
            let response = try await APIService.shared.fetchHealth(accessToken: accessToken)
            backendStatus = response.status.capitalized
        } catch {
            backendStatus = "Offline"
            errorMessage = "Health check failed: \(error.localizedDescription)"
        }
    }

    private func loadQuote(force: Bool = false) async {
        guard !selectedMarketContextUnavailable else { errorMessage = unavailableIBKRMessage; return }
        let requestedSymbol = selectedSymbol
        let requestID = symbolRequestID
        let symbol = requestedSymbol.requestSymbol

        if !force,
           lastQuoteFetchSymbol == symbol,
           let lastFetch = lastQuoteFetchTime,
           Date().timeIntervalSince(lastFetch) < 30 {
            return
        }

        do {
            let context = marketBrokerContext(for: requestedSymbol)
            let quote = try await APIService.shared.fetchQuote(
                for: symbol,
                provider: context.provider,
                accountId: context.accountId,
                accessToken: accessToken,
                freshness: "active"
            )

            // Never allow a response for an older ticker selection to replace
            // the currently selected market.
            guard requestID == symbolRequestID,
                  selectedSymbol == requestedSymbol else {
                return
            }

            errorMessage = nil
            currentQuote = quote
            quoteConsecutiveFailures = 0
            lastQuoteFetchTime = Date()
            lastQuoteFetchSymbol = symbol
            lastQuoteUpdate = Date()
            #if DEBUG
            let canonical = WatchSymbol.marketIdentity(symbol: symbol).canonicalSymbol
            let debugPrice = quote.price.map { String($0) } ?? "nil"
            let debugProvider = quote.provider ?? "unknown"
            print(
                "[MarketData] canonical=\(canonical) quoteDecoded=true "
                + "price=\(debugPrice) provider=\(debugProvider) "
                + "generation=\(requestID) published=true surface=dashboard"
            )
            #endif
        } catch {
            guard requestID == symbolRequestID,
                  selectedSymbol == requestedSymbol else {
                return
            }

            errorMessage = "Could not load quote: \(error.localizedDescription)"
            quoteConsecutiveFailures = min(quoteConsecutiveFailures + 1, 8)
        }
    }

    @discardableResult
    private func loadTrades(force: Bool = false) async -> Bool {
        do {
            errorMessage = nil

            let loadedTrades = try await AppRefreshCoordinator.shared
                .openTrades(accessToken: accessToken, force: force)

            let previous = Dictionary(uniqueKeysWithValues: trades.map { ($0.id, $0) })
            let current = Dictionary(uniqueKeysWithValues: loadedTrades.map { ($0.id, $0) })
            portfolioMarks = portfolioMarks.filter { id, _ in
                guard let old = previous[id], let new = current[id] else { return false }
                return old.quantity == new.quantity && old.entryPrice == new.entryPrice
                    && old.direction == new.direction && old.symbol == new.symbol
                    && old.marketMarkNetPnl == new.marketMarkNetPnl
            }
            unavailableMarkIDs.formIntersection(current.keys)
            trades = loadedTrades
            let accepted = loadedTrades.filter(\.showsPositionSnapshot)
            print("[PositionPresentation] decoded=\(loadedTrades.count) accepted=\(accepted.count) excluded=\(loadedTrades.count - accepted.count)")
            for trade in loadedTrades.filter({ $0.providerKey == "ibkr" }).prefix(32) {
                let rawAlias = trade.diagnosticAccountAlias ?? ""
                let alias = rawAlias.count == 24 && rawAlias.allSatisfy({ $0.isHexDigit }) ? rawAlias : "unavailable"
                let source = ["manual", "broker_confirmed", "reconciled", "legacy"].contains(trade.sourceMode ?? "") ? trade.sourceMode! : "unknown"
                let reason = trade.showsPositionSnapshot ? "accepted" : (trade.isOpen ? "identity_contract" : "closed")
                let lifecycle = trade.activeEligible == true ? "fresh" : "stale"
                print("[PositionPresentation] account_alias=\(alias) source=\(source) lifecycle=\(lifecycle) reason=\(reason)")
            }
            logPortfolioSnapshot(source: "persisted")
            return true
        } catch {
            errorMessage = "Could not load trades: \(error.localizedDescription)"
            return false
        }
    }

    private func loadPortfolioMarks(force: Bool = false) async {
        do {
            let response = try await AppRefreshCoordinator.shared
                .portfolioMarks(
                    accessToken: accessToken,
                    force: force
                )
            valuationFailure = nil
            var resolved: [UUID: PortfolioMarkResponse] = [:]
            for mark in response.marks {
                guard let id = UUID(uuidString: mark.tradeId) else {
                    continue
                }
                resolved[id] = mark
                if mark.valuation == nil { unavailableMarkIDs.insert(id) }
                else { unavailableMarkIDs.remove(id) }
            }
            // One authoritative publication updates rows and grouped totals together.
            guard await loadTrades(force: true) else { throw URLError(.badServerResponse) }
            portfolioMarks = resolved
            valuationClock = Date()
            print(
                "[MarketMarks] action=render positions="
                + "\(response.positionCount) updated=\(response.updatedCount)"
            )
        } catch {
            valuationFailure = ValuationAvailability.failure(error)
            unavailableMarkIDs.formUnion(trades.map(\.id))
            // A market-data outage must preserve both persisted positions and
            // their last-good marks. Provider synchronization is independent.
            print(
                "[MarketMarks] action=failed-preserved "
                + "count=\(portfolioMarks.count)"
            )
        }
    }

    private func loadTradeStats() async {
        do {
            errorMessage = nil
            tradeStats = try await APIService.shared.fetchTradeStats(accessToken: accessToken)
        } catch {
            errorMessage = "Could not load trade stats: \(error.localizedDescription)"
        }
    }

    private func loadTradeAlert() async {
        guard let trade = filteredTrades.first else {
            // During foreground/resume the open-trade list may temporarily
            // be unavailable. Preserve the last valid Trade Alert instead
            // of replacing it with a false "no active alert" state.
            //
            // Real symbol changes clear symbol-specific content separately.
            return
        }
        let requestID = symbolRequestID
        let requestedSymbol = selectedSymbol
        let requestSymbol = requestedSymbol.requestSymbol
        guard alertRequestSymbol != requestSymbol else {
            #if DEBUG
            print("[AnalysisRefresh] owner=trade_home_alert reason=duplicate action=coalesced symbol=\(requestSymbol)")
            #endif
            return
        }
        alertRequestSymbol = requestSymbol
        defer {
            if alertRequestSymbol == requestSymbol {
                alertRequestSymbol = nil
            }
        }

        let brokerSessionOpen = await brokerSessionOpen(
            for: trade
        )
        let request = tradeAlertRequest(
            for: trade,
            sessionOpen: brokerSessionOpen
        )

        do {
            errorMessage = nil

            let alert = try await APIService.shared.fetchTradeAlert(
                request,
                accessToken: accessToken
            )
            guard requestID == symbolRequestID,
                  selectedSymbol == requestedSymbol,
                  alert.symbol.caseInsensitiveCompare(trade.symbol) == .orderedSame else {
                return
            }
            currentTradeAlert = alert
            alertTargetTradeID = trade.id
            lastAlertFetchTime = Date()
            lastAlertFetchSymbol = requestedSymbol.requestSymbol
            deliverTradeNotification(
                alert,
                trade: trade,
                sessionOpen: brokerSessionOpen
            )
        } catch {
            guard requestID == symbolRequestID,
                  selectedSymbol == requestedSymbol else {
                return
            }
            errorMessage = "Could not load trade alert: \(error.localizedDescription)"
        }
    }

    private func tradeAlertRequest(
        for trade: LoggedTradeResponse,
        sessionOpen: Bool?
    ) -> TradeAlertRequest {
        TradeAlertRequest(
            positionId: trade.externalPositionId,
            tradeId: trade.id.uuidString,
            accountId: trade.brokerAccountId ?? trade.accountGroupKey,
            symbol: trade.symbol,
            direction: trade.direction,
            entryPrice: trade.knownEntryPrice ?? 0,
            currentBrokerPrice: trade.currentPrice
                ?? (
                    trade.symbol.caseInsensitiveCompare(
                        selectedSymbol.requestSymbol
                    ) == .orderedSame
                        ? currentQuote?.price
                        : nil
                ),
            currentAppPrice: (
                trade.symbol.caseInsensitiveCompare(
                    selectedSymbol.requestSymbol
                ) == .orderedSame
                    ? currentQuote?.price
                    : nil
            ),
            quantity: trade.quantity,
            accountSize: trade.accountSize,
            cashAvailable: nil,
            buyingPower: nil,
            stopLoss: trade.stopLoss,
            takeProfit: trade.takeProfit,
            accountType: inferAccountType(from: trade.platform),
            broker: trade.platform,
            executionAvailability: sessionOpen.map {
                $0 ? "market_open" : "market_closed"
            } ?? "unknown",
            dailyPnl: nil,
            openPnl: estimatedOpenPnl(for: trade),
            peakOpenPnl: estimatedPeakOpenPnl(for: trade),
            realizedPnl: trade.realizedPnl,
            maxDailyLossAllowed: trade.maxDailyLossAllowed,
            maxTotalLossAllowed: trade.maxTotalLossAllowed,
            payoutTarget: trade.payoutTarget,
            notes: trade.notes
        )
    }

    private func refreshLiveTradeMonitoring() async {
        // The automatic timer owns only the selected market. Provider account
        // synchronization and portfolio-wide marking are explicit/background
        // operations and must never compete with ticker analysis.
        #if DEBUG
        print("[RefreshOwner] owner=trade_home_quote reason=timer action=start symbol=\(selectedSymbol.requestSymbol) generation=\(symbolRequestID)")
        #endif
        valuationClock = Date()
        await loadPortfolioMarks()
        await loadQuote(force: false)
    }

    private func refreshSelectedMarketIntelligence() async {
        await loadQuote(force: false)
        if canUseTradeAI && TradeHomeRefreshPolicy.shouldRunAnalysis(
            trigger: .foreground,
            isFresh: opportunityIsFresh
        ) {
            await loadTradeOpportunity()
        }
    }

    private func refreshBrokerPositionMonitoring(
        force: Bool = false,
        evaluateAlerts: Bool = true
    ) async {
        guard !isReconcilingBrokerPositions else { return }

        if !force, let lastBrokerPositionRefreshTime,
           Date().timeIntervalSince(lastBrokerPositionRefreshTime) < 45 {
            return
        }

        isReconcilingBrokerPositions = true
        defer { isReconcilingBrokerPositions = false }

        // Load cheap persisted state first. It identifies the small set of
        // active/relevant Aqua accounts without probing the entire roster.
        async let accountsLoad: Void = loadBrokerAccounts()
        await loadTrades()
        await accountsLoad

        let activeAccountIDs = relevantAquaAccountIDs()
        let hasIBKRAccount = brokerAccounts.contains(where: isIBKRAccount)

        lastBrokerPositionRefreshTime = Date()

        print("[TraderOS] phase=persisted-render portfolio=\(trades.count)")

        // This is the sole deliberate global-portfolio owner. Provider lanes
        // remain concurrent, while this owner stays alive until all complete.
        async let aquaSync: Void = syncAquaPortfolio(
            activeAccountIDs: activeAccountIDs,
            force: force
        )
        async let ibkrSync: Void = syncIBKRPortfolio(
            enabled: hasIBKRAccount,
            force: force
        )
        async let krakenSync: Void = syncKrakenPortfolio(force: force)
        _ = await (aquaSync, ibkrSync, krakenSync)
        await refreshPersistedPortfolio(after: "global-portfolio")

        // Alert evaluation is a separate lane. A slow market-data or adaptive
        // analysis request must never keep the next broker-truth cycle from
        // confirming externally opened/closed positions.
        if evaluateAlerts {
            Task {
                await refreshOpenTradeNotifications()
            }
        }
    }

    private func refreshPersistedPortfolio(after provider: String) async {
        await loadTrades(force: true)
        print("[ProviderRefresh] provider=\(provider) action=merged total=\(trades.count)")
    }

    private func syncAquaPortfolio(
        activeAccountIDs: [String],
        force: Bool
    ) async {
        guard !activeAccountIDs.isEmpty else { return }
        guard AppRefreshCoordinator.shared.beginProviderRefresh(
            provider: "aqua",
            connectionID: "portfolio",
            accessToken: accessToken,
            maximumAge: 180,
            owner: "global-portfolio",
            reason: force ? "user-requested" : "stale",
            scope: .globalPortfolio,
            force: force
        ) else { return }

        let startedAt = Date()
        print(
            "[Refresh] source=aqua-portfolio accounts=" +
            "\(activeAccountIDs.count) result=start"
        )
        do {
            _ = try await AppRefreshCoordinator.shared.syncAquaPositions(
                MatchTraderSyncRequest(
                    broker: "Aqua Funding",
                    accountId: nil,
                    symbols: []
                ),
                accessToken: accessToken
            )
            print(
                "[Refresh] source=aqua-portfolio result=complete " +
                "elapsedMs=\(Int(Date().timeIntervalSince(startedAt) * 1000))"
            )
            AppRefreshCoordinator.shared.finishProviderRefresh(
                provider: "aqua",
                connectionID: "portfolio",
                accessToken: accessToken,
                success: true,
                owner: "global-portfolio",
                reason: force ? "user-requested" : "stale"
            )
        } catch {
            print(
                "[Refresh] source=aqua-portfolio result=failed " +
                "elapsedMs=\(Int(Date().timeIntervalSince(startedAt) * 1000))"
            )
            AppRefreshCoordinator.shared.finishProviderRefresh(
                provider: "aqua",
                connectionID: "portfolio",
                accessToken: accessToken,
                success: false,
                owner: "global-portfolio",
                reason: force ? "user-requested" : "stale"
            )
        }
    }

    private func syncIBKRPortfolio(enabled: Bool, force: Bool) async {
        guard enabled else { return }

        if !force, let lastIBKRUnavailableTime,
           Date().timeIntervalSince(lastIBKRUnavailableTime) < 300 {
            print("[ProviderRefresh] provider=ibkr action=skipped reason=cooldown")
            return
        }

        let account = brokerAccounts.first(where: isIBKRAccount)?.accountId
            ?? "registered"
        guard AppRefreshCoordinator.shared.beginProviderRefresh(
            provider: "ibkr",
            connectionID: account,
            accessToken: accessToken,
            maximumAge: 180,
            owner: "global-portfolio",
            reason: force ? "user-requested" : "stale",
            scope: .globalPortfolio,
            force: force
        ) else { return }
        print("[Portfolio] provider=ibkr action=sync-start")
        do {
            let result = try await APIService.shared.fullSyncIBKR(
                accessToken: accessToken
            )
            print(
                "[Portfolio] provider=ibkr " +
                "action=status-read current=\(result.success == true)"
            )
            AppRefreshCoordinator.shared.finishProviderRefresh(
                provider: "ibkr",
                connectionID: account,
                accessToken: accessToken,
                success: result.success == true,
                owner: "global-portfolio",
                reason: force ? "user-requested" : "stale"
            )
        } catch {
            lastIBKRUnavailableTime = Date()
            let preserved = trades.filter { trade in
                let provider = (trade.platform ?? "").lowercased()
                return provider.contains("ibkr")
                    || provider.contains("interactive broker")
            }.count
            print(
                "[Portfolio] provider=ibkr " +
                "action=sync-failed preserved=\(preserved)"
            )
            AppRefreshCoordinator.shared.finishProviderRefresh(
                provider: "ibkr",
                connectionID: account,
                accessToken: accessToken,
                success: false,
                owner: "global-portfolio",
                reason: force ? "user-requested" : "stale"
            )
        }
    }

    private func syncKrakenPortfolio(force: Bool) async {
        guard AppRefreshCoordinator.shared.beginProviderRefresh(
            provider: "kraken",
            connectionID: "portfolio",
            accessToken: accessToken,
            maximumAge: 180,
            owner: "global-portfolio",
            reason: force ? "user-requested" : "stale",
            scope: .globalPortfolio,
            force: force
        ) else { return }
        var completed = false
        var connectionFailed = false
        defer {
            AppRefreshCoordinator.shared.finishProviderRefresh(
                provider: "kraken",
                connectionID: "portfolio",
                accessToken: accessToken,
                success: completed,
                owner: "global-portfolio",
                reason: force ? "user-requested" : "stale"
            )
        }
        do {
            let connections = try await APIService.shared
                .fetchKrakenConnections(accessToken: accessToken)
                .connections
                .filter(\.isActive)

            for connection in connections {
                print(
                    "[Portfolio] provider=kraken action=sync-start"
                )
                do {
                    let result = try await APIService.shared
                        .syncKrakenConnection(
                            connectionId: connection.connectionId,
                            accessToken: accessToken
                        )
                    if !result.success { connectionFailed = true }
                    print(
                        "[Portfolio] provider=kraken action=sync-result success=\(result.success) " +
                        "positions=\(result.positionsFound ?? 0)"
                    )
                } catch {
                    connectionFailed = true
                    let preserved = trades.filter {
                        $0.brokerAccountId == connection.connectionId
                            || $0.accountGroupKey == connection.connectionId
                    }.count
                    print(
                        "[Portfolio] provider=kraken action=sync-failed " +
                        "preserved=\(preserved)"
                    )
                }
            }
            completed = !connectionFailed
        } catch {
            let preserved = trades.filter {
                ($0.platform ?? "").lowercased().contains("kraken")
            }.count
            print(
                "[Portfolio] provider=kraken account=connections " +
                "action=sync-failed preserved=\(preserved)"
            )
        }
    }

    private func isIBKRAccount(_ account: BrokerAccountResponse) -> Bool {
        let identity = "\(account.broker) \(account.platform ?? "")"
            .lowercased()
        return identity.contains("ibkr")
            || identity.contains("interactive broker")
    }

    private func logPortfolioSnapshot(source: String) {
        var counts = ["aqua": 0, "ibkr": 0, "kraken": 0, "manual": 0]
        for trade in trades {
            let provider = (trade.platform ?? "manual").lowercased()
            let key: String
            if provider.contains("aqua") || provider.contains("match") {
                key = "aqua"
            } else if provider.contains("ibkr")
                        || provider.contains("interactive broker") {
                key = "ibkr"
            } else if provider.contains("kraken") {
                key = "kraken"
            } else {
                key = "manual"
            }
            counts[key, default: 0] += 1
        }
        print(
            "[Portfolio] source=\(source) total=\(trades.count) " +
            "aqua=\(counts["aqua", default: 0]) " +
            "ibkr_trade_rows=\(counts["ibkr", default: 0]) " +
            "kraken=\(counts["kraken", default: 0]) " +
            "manual=\(counts["manual", default: 0])"
        )
    }

    private func relevantAquaAccountIDs() -> [String] {
        var orderedIdentifiers: [String] = []
        var identifiers = Set<String>()

        func appendIfNeeded(_ identifier: String?) {
            guard let identifier,
                  !identifier.isEmpty,
                  identifiers.insert(identifier).inserted else {
                return
            }
            orderedIdentifiers.append(identifier)
        }

        // Persisted open broker executions are portfolio authority even when
        // the managed-account registry is missing or stale. Prioritize these
        // IDs so reconciliation repairs their registry identity instead of
        // silently dropping them from the working set.
        let openAccountIDs = trades
            .filter { $0.isOpen && isAquaTrade($0) }
            .compactMap { $0.brokerAccountId ?? $0.accountGroupKey }
            .sorted()
        for accountID in openAccountIDs {
            appendIfNeeded(accountID)
        }

        let activeAccounts = brokerAccounts
            .filter {
                $0.isActive
                    && $0.normalizedParticipationState == "active"
                    && isAquaBroker($0.broker, platform: $0.platform)
                    && !isTerminalAccountStatus($0.accountStatus)
            }
            .sorted {
                let lhsUpdated = $0.updatedAt ?? $0.createdAt ?? ""
                let rhsUpdated = $1.updatedAt ?? $1.createdAt ?? ""
                if lhsUpdated != rhsUpdated {
                    return lhsUpdated > rhsUpdated
                }
                return $0.accountId < $1.accountId
            }
        for account in activeAccounts {
            appendIfNeeded(account.accountId)
        }

        return orderedIdentifiers
    }

    private func isAquaBroker(
        _ broker: String,
        platform: String?
    ) -> Bool {
        let value = "\(broker) \(platform ?? "")".lowercased()
        return value.contains("aqua") || value.contains("match")
    }

    private func isTerminalAccountStatus(_ status: String?) -> Bool {
        let value = (status ?? "").lowercased()
        return [
            "breached", "closed", "disabled", "expired",
            "failed", "inactive", "terminated",
        ].contains { value.contains($0) }
    }

    private func refreshOpenTradeNotifications() async {
        guard canUsePaidTradeAlerts else { return }
        guard !isRefreshingTradeAlerts else { return }
        isRefreshingTradeAlerts = true
        defer { isRefreshingTradeAlerts = false }

        var seen = Set<String>()
        var monitored = 0

        for trade in trades where trade.isOpen {
            guard valuation(for: trade).state() == "fresh" else { continue }
            let requestID = symbolRequestID
            let key = [
                trade.platform ?? "broker",
                trade.accountGroupKey
                    ?? trade.brokerAccountId
                    ?? "account",
                trade.symbol,
                trade.externalPositionId ?? trade.id.uuidString,
            ]
            .joined(separator: ":")
            .lowercased()

            guard seen.insert(key).inserted else {
                continue
            }

            guard monitored < 8 else {
                break
            }
            monitored += 1

            do {
                let brokerSessionOpen = await brokerSessionOpen(
                    for: trade
                )

                let alert = try await APIService.shared
                    .fetchTradeAlert(
                        tradeAlertRequest(
                            for: trade,
                            sessionOpen: brokerSessionOpen
                        ),
                        accessToken: accessToken
                    )

                deliverTradeNotification(
                    alert,
                    trade: trade,
                    sessionOpen: brokerSessionOpen
                )

                if trade.symbol.caseInsensitiveCompare(
                    selectedSymbol.requestSymbol
                ) == .orderedSame,
                   requestID == symbolRequestID {
                    currentTradeAlert = alert
                    alertTargetTradeID = trade.id
                }
            } catch {
                continue
            }
        }
    }

    private func brokerSessionOpen(
        for trade: LoggedTradeResponse
    ) async -> Bool? {
        let broker = (trade.platform ?? "")
            .lowercased()
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")

        guard broker.contains("aqua")
                || broker.contains("match trader")
                || broker.contains("matchtrader"),
              let accountId = trade.brokerAccountId
                ?? trade.accountGroupKey,
              !accountId.isEmpty else {
            return nil
        }

        if let cached = APIService.shared
            .cachedMatchTraderSessionOpen(
                accountId: accountId,
                symbol: trade.symbol,
                accessToken: accessToken
            ) {
            return cached
        }

        do {
            _ = try await APIService.shared
                .fetchMatchTraderInstruments(
                    accountId: accountId,
                    accessToken: accessToken
                )

            return APIService.shared
                .cachedMatchTraderSessionOpen(
                    accountId: accountId,
                    symbol: trade.symbol,
                    accessToken: accessToken
                )
        } catch {
            return nil
        }
    }

    private func deliverTradeNotification(
        _ alert: TradeAlertResponse,
        trade: LoggedTradeResponse,
        sessionOpen: Bool?
    ) {
        guard alert.notificationEligible != false else {
            return
        }
        let severity = alert.severity.lowercased()
        let alertType = alert.alertType.lowercased()
        let decision = alert.decision.lowercased()
        let actionable = alert.needsUserResponse
            || alert.flashAlert == true
            || alert.soundAlert == true
            || [
                "critical",
                "danger",
                "high",
                "warning",
            ].contains(severity)
            || [
                "account_protection",
                "danger",
                "exit",
                "stop_loss",
            ].contains(alertType)
            || [
                "close",
                "exit",
                "protect",
                "reduce",
                "take_partial",
            ].contains(decision)

        guard actionable else {
            return
        }

        let accountKey = trade.accountGroupKey
            ?? trade.brokerAccountId
            ?? trade.platform
            ?? "account"
        let positionKey = trade.externalPositionId ?? trade.id.uuidString
        let key = "trade.\(accountKey).\(trade.symbol).\(positionKey)"
            .lowercased()
        let fingerprint = [
            alertType,
            severity,
            decision,
            sessionOpen == false ? "market_closed" : "market_available",
        ].joined(separator: "|")
        let critical = severity == "critical"
            || alertType == "exit"
            || alertType == "account_protection"

        ChaseTradeNotifications.deliver(
            key: key,
            fingerprint: fingerprint,
            title: "\(trade.marketDisplaySymbol) • \(alert.title)",
            body: sessionOpen == false
                ? "Market currently closed. Review for the next executable session. \(alert.message)"
                : alert.message,
            critical: critical,
            routeUserInfo: [
                "symbol": trade.symbol,
                "broker": trade.platform ?? "Aqua Funding",
                "account_id": trade.brokerAccountId
                    ?? trade.accountGroupKey
                    ?? "",
                "position_id": trade.externalPositionId ?? "",
                "side": trade.direction,
                "decision": alert.decision,
            ]
        )
    }

    private func deliverOpportunityNotification(
        _ opportunity: TradeOpportunityResponse
    ) {
        let bias = opportunity.bias.lowercased()
        let action = opportunity.action.lowercased()
        let directional = [
            "bullish",
            "bearish",
            "buy",
            "sell",
            "long",
            "short",
        ].contains(bias)
            || [
                "buy",
                "sell",
                "enter",
                "long",
                "short",
            ].contains(action)
        guard let probability = opportunity.confidencePercent else { return }

        guard directional,
              !opportunity.isConsolidation,
              probability >= 70 else {
            return
        }

        let fingerprint = [
            opportunity.bias,
            opportunity.trend ?? "",
            opportunity.pressure ?? "",
            opportunity.setupQuality,
            opportunity.setupType,
            opportunity.action,
        ]
        .map { $0.lowercased() }
        .joined(separator: "|")

        ChaseTradeNotifications.deliver(
            key: "opportunity.\(opportunity.symbol.lowercased())",
            fingerprint: fingerprint,
            title: "\(opportunity.symbol) trade opportunity changed",
            body: opportunity.alertText,
            cooldown: 15 * 60
        )
    }
    private func loadPreTradeContext() async {
        guard !selectedMarketContextUnavailable else { preTradeError = unavailableIBKRMessage; return }
        let requestedSymbol = selectedSymbol
        let requestID = symbolRequestID

        preTradeLoading = true
        preTradeError = nil

        do {
            // Pre-trade market intelligence must never depend on Aqua,
            // Match-Trader, an active account, or broker availability.
            let request = PreTradeContextRequest(
                symbol: requestedSymbol.requestSymbol,
                broker: nil,
                accountKey: nil,
                useMatchTraderQuote: false,
                matchTraderAccountID: nil,
                includeMatchTraderTimeframes: false
            )

            let context = try await APIService.shared.fetchPreTradeContext(
                request,
                accessToken: accessToken
            )

            guard requestID == symbolRequestID,
                  selectedSymbol == requestedSymbol else {
                return
            }

            preTradeContext = context
            preTradeError = nil
            preTradeLoading = false
            lastPreTradeFetchTime = Date()
            lastPreTradeFetchSymbol = requestedSymbol.requestSymbol
        } catch {
            guard requestID == symbolRequestID,
                  selectedSymbol == requestedSymbol else {
                return
            }

            preTradeError = error.localizedDescription
            preTradeLoading = false
        }
    }

    private var isMatchTraderBroker: Bool {
        let clean = (activeBrokerForWorkspace ?? "")
            .lowercased()
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")

        return clean.contains("aqua")
            || clean.contains("match trader")
            || clean.contains("matchtrader")
    }
    private func handleAlertResponse(_ option: String) {
        guard let trade = alertTargetTradeID.flatMap({ targetID in
            trades.first { $0.id == targetID && $0.isOpen }
        }) ?? filteredTrades.first else {
            errorMessage = "No active trade available."
            return
        }

        let lower = option.lowercased()

        if lower.contains("review protection") {
            activePrompt = .stopLoss(trade)
            return
        }

        if lower.contains("exit this position")
            || lower == "yes"
            || lower.contains("protect profit") {
            guard canUseProfitProtection else {
                showingPaywall = true
                return
            }
            guard isAquaTrade(trade),
                  trade.externalPositionId != nil,
                  trade.brokerAccountId != nil
                    || trade.accountGroupKey != nil else {
                errorMessage = "This alert is not linked to an exact live Aqua position."
                return
            }
            pendingProfitProtectionTrade = trade
            return
        }

        if lower == "no" || lower.contains("keep position") {
            Task { await declineProfitProtection(for: trade) }
            return
        }

        if lower.contains("update broker price") {
            activePrompt = .brokerPrice(trade)
            return
        }

        if lower.contains("still in") {
            Task {
                await markStillIn(trade)
            }
            return
        }

        if lower.contains("got out") {
            activePrompt = .close(trade)
            return
        }

        if lower.contains("took profit") {
            activePrompt = .takeProfitHit(trade)
            return
        }

        if lower.contains("reduced") {
            activePrompt = .reduce(trade)
            return
        }
    }

    private func isAquaTrade(_ trade: LoggedTradeResponse) -> Bool {
        let provider = (trade.platform ?? "").lowercased()
        return provider.contains("aqua") || provider.contains("match")
    }

    private func protectionClosePending(for trade: LoggedTradeResponse) -> Bool {
        pendingProtectionPositionIDs.contains(
            protectionIdentity(for: trade)
        )
    }

    private func protectionIdentity(for trade: LoggedTradeResponse) -> String {
        BrokerPositionIdentity(
            provider: trade.platform,
            accountID: trade.brokerAccountId ?? trade.accountGroupKey,
            positionID: trade.externalPositionId,
            fallbackTradeID: trade.id.uuidString
        ).rawValue
    }

    private func profitProtectionMessage(for trade: LoggedTradeResponse) -> String {
        guard valuation(for: trade).state() == "fresh" else {
            return "Live protection paused • " + tradePriceSourceLabel(trade)
        }
        let current = estimatedOpenPnl(for: trade)
        let peak = estimatedPeakOpenPnl(for: trade)
        let giveback = peak.flatMap { peakValue -> Double? in
            guard peakValue > 0, let current else { return nil }
            return max(peakValue - current, 0)
        }
        let givebackPercent = giveback.flatMap { value -> Double? in
            guard let peak, peak > 0 else { return nil }
            return value / peak * 100
        }
        let impact = current.flatMap { value -> Double? in
            guard let size = trade.accountSize, size > 0 else { return nil }
            return value / size * 100
        }

        return [
            "\(trade.marketDisplaySymbol) • \(trade.brokerAccountName ?? trade.brokerAccountId ?? "Aqua account")",
            "Peak profit: \(peak.map(formatMoney) ?? "Unavailable")",
            "Current profit: \(current.map(formatMoney) ?? "Unavailable")",
            "Giveback: \(giveback.map(formatMoney) ?? "Unavailable")\(givebackPercent.map { " (\(formatPercent($0)))" } ?? "")",
            "Account impact: \(impact.map(formatPercent) ?? "Unavailable")",
            "Exit only this broker position?",
        ].joined(separator: "\n")
    }

    @MainActor
    private func executeConfirmedProfitProtection(
        for trade: LoggedTradeResponse
    ) async {
        guard let positionID = trade.externalPositionId,
              let accountID = trade.brokerAccountId ?? trade.accountGroupKey,
              pendingProtectionPositionIDs.insert(
                protectionIdentity(for: trade)
              ).inserted else {
            pendingProfitProtectionTrade = nil
            return
        }
        let protectionID = protectionIdentity(for: trade)
        pendingProfitProtectionTrade = nil
        defer { pendingProtectionPositionIDs.remove(protectionID) }

        print(
            "[Protection] provider=aqua account=\(accountID) " +
            "position=\(positionID) action=read"
        )

        do {
            let live = try await APIService.shared.fetchMatchTraderPositions(
                MatchTraderSyncRequest(
                    broker: "Aqua Funding",
                    accountId: accountID,
                    symbols: [trade.symbol]
                ),
                accessToken: accessToken,
                forceRefresh: true
            )
            let exactPosition = live.accounts?
                .first(where: { ($0.accountId ?? $0.tradingAccountId) == accountID })?
                .positions?
                .first(where: {
                    $0.positionId == positionID
                        && $0.symbol.caseInsensitiveCompare(trade.symbol) == .orderedSame
                })

            guard exactPosition != nil else {
                await loadDashboard(forceQuote: false)
                protectionResultMessage = "That exact \(trade.marketDisplaySymbol) position is no longer open. Nothing was submitted."
                return
            }

            let response = try await APIService.shared.manageMatchTraderPosition(
                MatchTraderPositionManagementRequest(
                    broker: "Aqua Funding",
                    accountId: accountID,
                    positionId: positionID,
                    action: "close_position",
                    stopLoss: nil,
                    takeProfit: nil,
                    trailingDistance: nil,
                    volume: nil,
                    closePercent: nil,
                    userConfirmed: true
                ),
                accessToken: accessToken
            )
            guard response.success == true else {
                throw ProfitProtectionError.rejected(
                    response.message ?? response.warnings ?? "Aqua rejected the close."
                )
            }
            protectionResultMessage = response.message ?? "Aqua confirmed the close request for \(trade.marketDisplaySymbol)."
            print(
                "[Protection] provider=aqua account=\(accountID) " +
                "position=\(positionID) action=confirmed"
            )
            await loadDashboard(forceQuote: false)
        } catch {
            protectionResultMessage = "The position remains open. \(error.localizedDescription)"
            await loadDashboard(forceQuote: false)
        }
    }

    @MainActor
    private func declineProfitProtection(for trade: LoggedTradeResponse) async {
        pendingProfitProtectionTrade = nil
        guard trade.brokerConfirmed != true else { return }
        let currentPrice = displayPrice(for: trade)
        guard let currentPrice else {
            protectionResultMessage = "Kept \(trade.marketDisplaySymbol) open. No broker order was submitted."
            return
        }
        _ = try? await APIService.shared.updateBrokerPrice(
            tradeId: trade.id,
            currentPrice: currentPrice,
            notes: "Profit protection recommendation declined; position kept open.",
            accessToken: accessToken
        )
        protectionResultMessage = "Kept \(trade.marketDisplaySymbol) open. No broker order was submitted."
    }

    private func markStillIn(_ trade: LoggedTradeResponse) async {
        guard trade.brokerConfirmed != true else { return }
        guard let quotePrice = currentQuote?.price else {
            errorMessage = "No quote price available to update this trade."
            return
        }

        do {
            errorMessage = nil

            _ = try await APIService.shared.updateBrokerPrice(
                tradeId: trade.id,
                currentPrice: quotePrice,
                notes: "Still in. App quote used as temporary price check.",
                accessToken: accessToken
            )

            await loadDashboard(forceQuote: false)
        } catch {
            errorMessage = "Could not mark still in: \(error.localizedDescription)"
        }
    }

    private func saveTrade(_ payload: LoggedTradeCreateRequest) async -> Bool {
        do {
            errorMessage = nil

            let saved = try await APIService.shared.createTrade(
                payload,
                accessToken: accessToken
            )
            trades.removeAll { $0.id == saved.id }
            trades.insert(saved, at: 0)


            let tradeLogPayload = TradeLogCreateRequest(
                symbol: payload.symbol,
                broker: payload.platform,
                accountType: inferAccountType(from: payload.platform),
                accountSize: payload.accountSize,
                direction: payload.direction == "long" ? "buy" : "sell",
                intent: "enter",
                entryPrice: payload.entryPrice,
                exitPrice: nil,
                stopLoss: payload.stopLoss,
                takeProfit: payload.takeProfit,
                positionSize: payload.quantity,
                riskAmount: nil,
                setupType: nil,
                marketPhase: nil,
                timeframe: nil,
                reasons: [],
                warnings: [],
                emotions: [],
                mistakes: [],
                confidence: "medium",
                outcome: "open",
                notes: payload.notes,
                instructionsCompleted: true,
                bypassInstructions: false,
                allowInstructionReplay: false,
                userConfirmedUnderstanding: false
            )

            _ = try? await APIService.shared.createTradeLog(
                tradeLogPayload,
                accessToken: accessToken
            )

            await loadDashboard(forceQuote: false)
            return true
        } catch {
            errorMessage = "Could not save trade: \(error.localizedDescription)"
            return false
        }
    }

    private func inferAccountType(from platform: String?) -> String? {
        guard let platform else { return nil }

        let normalized = platform.lowercased()

        if normalized.contains("aqua")
            || normalized.contains("topstep")
            || normalized.contains("trade_the_pool")
            || normalized.contains("trade the pool") {
            return "prop_firm"
        }

        if normalized.contains("paper") {
            return "paper"
        }

        return "cash"
    }
    
    private var quickTradeSheet: some View {
        TradeEntrySheet(
            symbol: activeSymbolForSheet,
            currentPrice: currentQuote?.price,
            brokerAccounts: brokerAccounts,
            accessToken: accessToken
        ) { payload in
            await saveTrade(payload)
        }
    }

    private func valuation(for trade: LoggedTradeResponse) -> AcceptedValuation {
        // Publish marks through persisted open-trade readback, never a selected ticker.
        if var value = trade.marketValuation {
            if unavailableMarkIDs.contains(trade.id) { value.forcedStale = true }
            return value
        }
        return AcceptedValuation(instrument: trade.symbol,
            price: trade.marketMarkPrice ?? trade.currentPrice, provider: trade.markSource ?? trade.priceSource ?? "legacy",
            netPnl: trade.marketMarkNetPnl ?? trade.netPnl ?? trade.openPnl)
    }

    private func unavailablePnlReason(_ trade: LoggedTradeResponse) -> String {
        if trade.quantity == nil || trade.knownEntryPrice == nil {
            return trade.sourceMode == "manual" ? ValuationAvailability.missingInput.label : ValuationAvailability.unsupportedField.label
        }
        return ValuationAvailability.missingObservation.label
    }

    private func estimatedOpenPnl(for trade: LoggedTradeResponse) -> Double? {
        if trade.providerKey == "kraken" {
            return TradePresentationPolicy.currentHoldingEconomics(isLive: trade.isLivePosition,
                quantity: trade.quantity, basisKnown: trade.knownEntryPrice != nil,
                valuation: valuation(for: trade), now: max(valuationClock, Date())).pnl
        }
        let value = valuation(for: trade)
        guard TradePresentationPolicy.contributesCurrentPnl(isManual: trade.sourceMode == "manual",
            isLive: trade.isLivePosition, valuationIsFresh: value.state(at: max(valuationClock, Date())) == "fresh") else { return nil }
        return value.netPnl ?? value.grossPnl
    }

    private func displayPrice(for trade: LoggedTradeResponse) -> Double? {
        if trade.providerKey == "kraken" {
            return TradePresentationPolicy.currentHoldingEconomics(isLive: trade.isLivePosition,
                quantity: trade.quantity, basisKnown: trade.knownEntryPrice != nil,
                valuation: valuation(for: trade), now: max(valuationClock, Date())).price
        }
        return valuation(for: trade).price
    }

    private func brokerObservationTime(_ value: String) -> String {
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fractional = parser.date(from: value)
        parser.formatOptions = [.withInternetDateTime]
        guard let date = fractional ?? parser.date(from: value) else { return value }
        return date.formatted(date: .abbreviated, time: .standard)
    }

    private func groupPriceFreshness(_ group: AccountTradeGroup) -> String {
        if let failed = group.trades.first(where: { unavailableMarkIDs.contains($0.id) }) { return tradePriceSourceLabel(failed) }
        let values = group.trades.map { valuation(for: $0) }
        let now = max(valuationClock, Date())
        if let unknown = values.first(where: { $0.state(at: now) == "unknown" || $0.state(at: now) == "unavailable" }) {
            return unknown.label(at: now)
        }
        if let stale = values.first(where: { $0.state(at: now) != "fresh" }) { return stale.label(at: now) }
        return values.first?.label(at: now) ?? "Current market observation unavailable"
    }

    private func estimatedPeakOpenPnl(for trade: LoggedTradeResponse) -> Double? {
        // Peak from accepted observations for this basis, not a separate raw-price path.
        valuation(for: trade).peakNetPnl
    }

    private func estimatedOpenPnlPercent(for trade: LoggedTradeResponse) -> Double? {
        guard let pnl = estimatedOpenPnl(for: trade),
              let accountSize = trade.accountSize,
              accountSize > 0 else {
            return nil
        }

        return (pnl / accountSize) * 100
    }

    private func contractMultiplier(for symbol: String) -> Double {
        let normalized = symbol.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)

        switch normalized {
        case "XAUUSD", "GC=F", "GOLD":
            return 100
        case "XAGUSD", "SI=F", "SILVER":
            return 5000
        case "NQ", "NQ=F":
            return 20
        case "ES", "ES=F":
            return 50
        case "WTI", "CL=F":
            return 1000
        default:
            return 1
        }
    }

    private func statCard(
        title: String,
        value: String,
        systemImage: String
    ) -> DashboardStatCard {
        DashboardStatCard(
            title: title,
            value: value,
            systemImage: systemImage
        )
    }

    private struct DashboardStatCard: View {
        let title: String
        let value: String
        let systemImage: String

        var body: some View {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(AppTheme.gold)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(AppTheme.captionFont)
                        .foregroundStyle(AppTheme.secondaryText)

                    Text(value)
                        .font(.headline.bold())
                        .foregroundStyle(AppTheme.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Spacer()
            }
            .padding()
            .background(AppTheme.cardBlack)
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(AppTheme.cardStroke, lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private func symbolButton(
        title: String,
        systemImage: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(isSelected ? AppTheme.gold : AppTheme.primaryText)

                Text(title)
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.primaryText)
                    .lineLimit(1)
            }
            .frame(width: 86, height: 86)
            .background(isSelected ? AppTheme.gold.opacity(0.15) : AppTheme.cardBlack)
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(isSelected ? AppTheme.gold : AppTheme.cardStroke, lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }

    private func marketMetric(_ title: String, _ value: Double?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)

            Text(formatPrice(value))
                .font(.subheadline.bold())
                .foregroundStyle(AppTheme.primaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func metricText(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)

            Text(value)
                .font(.caption.bold())
                .foregroundStyle(AppTheme.primaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func currentMarketValue(for group: AccountTradeGroup) -> String {
        let values = group.trades.map { valuation(for: $0) }
        if Set(values.compactMap(\.instrument)).count > 1 { return "Multiple instruments" }
        guard let price = AcceptedValuation.groupPrice(values) else { return "Current market observation unavailable" }
        return formatPrice(price)
    }

    private func formatPrice(_ value: Double?) -> String {
        return MarketNumberFormat.price(value)
    }

    private func formatSigned(_ value: Double?) -> String {
        guard let value else { return "--" }
        return String(format: "%+.2f", value)
    }

    private func formatMoney(_ value: Double) -> String {
        String(format: "%@%.2f", value >= 0 ? "+$" : "-$", abs(value))
    }

    private func formatCompactMoney(_ value: Double) -> String {
        TradePresentationPolicy.compactMoney(value)
    }

    private func formatPlainMoney(_ value: Double) -> String {
        String(format: "$%.0f", value)
    }

    private func formatPercent(_ value: Double) -> String {
        String(format: "%+.2f%%", value)
    }

    private func formatVolume(_ value: Double) -> String {
        String(format: "%.4g", value)
    }

    private func formatVolume(_ value: Int?) -> String {
        guard let value else { return "--" }
        return "\(value)"
    }

    private func quoteTint(_ quote: QuoteResponse) -> Color {
        guard let percentChange = quote.percentChange else {
            return AppTheme.secondaryText
        }

        if percentChange > 0 {
            return .green
        }

        if percentChange < 0 {
            return .red
        }

        return AppTheme.secondaryText
    }

    private var brandHeroSection: some View {
        #if os(macOS)
        HStack(spacing: 10) {
            Image("ChaseINGreenIcon").resizable().scaledToFit().frame(width: 32, height: 32)
            Text("ChaseINGreen").font(.title3.bold()).foregroundStyle(AppTheme.primaryText)
            Text("Trade smarter. Protect profits.").font(.caption).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }.padding(.vertical, 4)
        #else
        HStack(spacing: 14) {
            Image("ChaseINGreenIcon")
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .shadow(color: AppTheme.gold.opacity(0.35), radius: 14, x: 0, y: 8)

            VStack(alignment: .leading, spacing: 5) {
                Text("ChaseINGreen")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, AppTheme.softGold, AppTheme.gold],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: .black.opacity(0.75), radius: 1, x: 1, y: 2)

                Text("Trade smarter. Protect profits.")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppTheme.secondaryText)
            }

            Spacer()
        }
        .padding()
        .background(
            LinearGradient(
                colors: [
                    .white.opacity(0.14),
                    .white.opacity(0.05),
                    AppTheme.gold.opacity(0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .stroke(AppTheme.gold.opacity(0.45), lineWidth: 1.2)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .shadow(color: AppTheme.gold.opacity(0.18), radius: 18, x: 0, y: 10)
        #endif
    }

    private var emergencyTopStrip: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")

            Text("LIVE ACCOUNT WARNING")
                .font(.caption.bold())

            Spacer()

            Text("VERIFY BROKER PRICE")
                .font(.caption2.bold())
        }
        .foregroundStyle(.white)
        .padding()
        .background(
            LinearGradient(
                colors: [.red, .orange],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

private struct DashboardQuoteCard: View {
    let quote: QuoteResponse
    let displayName: String
    let price: String
    let change: String
    let percentChange: String
    let volume: String
    let tint: Color
    let valuationClock: Date
    let lastQuoteUpdate: Date?
    var body: some View {
                    VStack(alignment: .leading, spacing: 12) {
                        DashboardQuoteIdentity(quote: quote, displayName: displayName, price: price)

                        HStack {
                            Text("Change: \(change)")
                            Spacer()
                            Text("%: \(percentChange)")
                        }
                        .font(.subheadline.bold())
                        .foregroundStyle(tint)

                        DashboardQuoteMetrics(quote: quote, volume: volume)

                        Text(quote.acceptedValuation.label(at: max(valuationClock, Date())))
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondaryText)

                        if let lastQuoteUpdate {
                            Text("Updated \(lastQuoteUpdate.formatted(date: .omitted, time: .standard))")
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                        }

                        Text("Tap for full market view")
                            .font(.caption.bold())
                            .foregroundStyle(AppTheme.gold)
                    }
                    .padding()
                    .background(AppTheme.cardBlack)
                    .overlay {
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(AppTheme.gold.opacity(0.45), lineWidth: 1)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct DashboardQuoteIdentity: View {
    let quote: QuoteResponse
    let displayName: String
    let price: String
    var body: some View {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(displayName)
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

                            Text(price)
                                .font(.title.bold())
                                .foregroundStyle(AppTheme.primaryText)
                        }
    }
}

private struct DashboardQuoteMetrics: View {
    let quote: QuoteResponse
    let volume: String
    var body: some View {
        Group {
                        HStack {
                            marketMetric("Open", quote.open)
                            marketMetric("High", quote.high)
                            marketMetric("Low", quote.low)
                        }

                        HStack {
                            marketMetric("Prev Close", quote.previousClose)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Volume")
                                    .font(.caption)
                                    .foregroundStyle(AppTheme.secondaryText)

                                Text(volume)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(AppTheme.primaryText)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
        }
    }
    private func marketMetric(_ title: String, _ value: Double?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)

            Text(MarketNumberFormat.price(value))
                .font(.subheadline.bold())
                .foregroundStyle(AppTheme.primaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

}

#Preview {
    NavigationStack {
        DashboardView(accessToken: "dummy-access-token")
    }
}
