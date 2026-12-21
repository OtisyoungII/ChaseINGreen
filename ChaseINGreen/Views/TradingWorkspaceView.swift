//
//  TradingWorkspaceView.swift
//  ChaseINGreen
//
//  Created by Otis Young on 6/29/26.
//

import SwiftUI

struct TradingWorkspaceView: View {
    private enum AuthorizationState {
        case loading
        case allowed
        case denied
    }

    @StateObject private var viewModel = TradingWorkspaceViewModel()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var authorizationState: AuthorizationState = .loading
    @State private var authorizationRequestID = UUID()
    @State private var workspaceSymbol: WatchSymbol
    @State private var customSymbolText = ""
    @FocusState private var isCustomSymbolFocused: Bool
    @State private var krakenInstruments: [KrakenInstrument] = []
    @State private var krakenConnections: [KrakenConnectionSummary] = []
    @State private var selectedKrakenInstrument: KrakenInstrument?
    @State private var brokerInstrumentContext: BrokerInstrumentContext?
    @State private var krakenOrderSide = "buy"
    @State private var krakenOrderType = "market"
    @State private var krakenQuantity = ""
    @State private var krakenLimitPrice = ""
    @State private var krakenProtectiveStop = ""
    @State private var krakenTriggerPrice = ""
    @State private var krakenSecondaryPrice = ""
    @State private var krakenPreview: KrakenExecutionPreview?
    @State private var krakenPreviewError: String?
    @State private var isLoadingKrakenPreview = false
    @State private var krakenContextGeneration = UUID()
    @State private var krakenRosterGeneration = UUID()
    @State private var krakenContextValidated = false
    @State private var isKrakenTraderExpanded = false
    @State private var selectedKrakenManagedTrade: LoggedTradeResponse?
    @State private var krakenSyncTracker = KrakenConnectionSyncTracker()

    private var customSymbolSuggestions: [WatchSymbol] {
        if isKrakenContext {
            let query = customSymbolText
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .uppercased()
            guard !query.isEmpty else { return [] }
            let krakenMatches = krakenInstruments
                .filter {
                    $0.canonicalSymbol.localizedCaseInsensitiveContains(query)
                        || $0.displaySymbol.localizedCaseInsensitiveContains(query)
                        || $0.alternateSymbol.localizedCaseInsensitiveContains(query)
                        || $0.base.localizedCaseInsensitiveContains(query)
                }
                .map { instrument in
                    WatchSymbol(
                        requestSymbol: instrument.canonicalSymbol,
                        displayName: (instrument.displayName.map {
                            "\($0) (\(instrument.displaySymbol))"
                        } ?? instrument.displaySymbol),
                        tradeSymbol: instrument.canonicalSymbol,
                        systemImage: "bitcoinsign.circle.fill",
                        isCustom: true
                    )
                }
            let publicMatches = WatchSymbol.suggestions(
                matching: customSymbolText,
                limit: 6
            )
            var seen = Set<String>()
            return (krakenMatches + publicMatches)
                .filter {
                    seen.insert(WatchSymbol.comparisonKey($0.requestSymbol)).inserted
                }
                .prefix(8)
                .map { $0 }
        }
        return WatchSymbol.suggestions(
            matching: customSymbolText,
            limit: 6
        )
    }

    private var isKrakenContext: Bool {
        (selectedAccountProvider ?? "").lowercased().contains("kraken")
    }
    @State private var symbolInputError: String?
    @State private var selectedAquaAccountID: String?
    @State private var selectedAquaDirection: String?
    @State private var aquaInstruments: [MatchTraderInstrument] = []
    @State private var aquaContextActive = false
    @State private var selectedAccountProvider: String?
    @State private var selectedAccountContextID: String?
    @State private var selectedAccountDisplayName: String?
    @State private var selectedFocusedPositionID: String?
    @State private var workspaceLoadTask: Task<Void, Never>?
    @State private var journals: [TradeJournalResponse] = []
    @State private var journalError: String?
    @State private var selectedJournal: TradeJournalResponse?
    @State private var journalNotes = ""
    @State private var isSavingJournal = false
    @State private var activeTradePrompt: TradeActionPrompt?
    @ObservedObject private var alertNavigation =
        TradeAlertNavigationStore.shared

    private let versionOneCards: [TradingWorkspaceCard] = [
        .traderOS,
        .quoteSource,
        .timeframes,
        .openTrades,
        .journal,
    ]
    
    let accessToken: String
    let symbol: String
    let direction: String?
    let broker: String?
    let accountKey: String?
    let focusedPositionID: String?
    let followsTradeAlerts: Bool
    let roomRoute: BrokerRoomWorkspaceRoute?
    @State private var roomRouteInvalidated = false
    private var roomRouteStillSelected: Bool {
        guard let route = roomRoute else { return true }
        guard BrokerRoomContextPolicy.matchesAccount(route: route,
            selectedProvider: selectedAccountProvider, selectedID: selectedAccountContextID) else { return false }
        // Clearing/replacing an instrument must not clear the account selection.
        // If a venue context exists, it must still belong to the exact routed account.
        guard let context = brokerInstrumentContext else { return true }
        return context.accountID?.lowercased() == route.accountID.uuidString.lowercased()
            && context.connectionID?.lowercased() == route.connectionID.lowercased()

    }
    
    init(
        accessToken: String,
        symbol: String = "TQQQ",
        direction: String? = nil,
        broker: String? = nil,
        accountKey: String? = nil,
        focusedPositionID: String? = nil,
        instrumentContext: BrokerInstrumentContext? = nil,
        followsTradeAlerts: Bool = false,
        roomRoute: BrokerRoomWorkspaceRoute? = nil
    ) {
        self.accessToken = accessToken
        self.symbol = symbol.uppercased()
        self.direction = direction
        self.broker = broker
        self.accountKey = accountKey
        self.focusedPositionID = focusedPositionID
        self.followsTradeAlerts = followsTradeAlerts
        self.roomRoute = roomRoute
        _brokerInstrumentContext = State(initialValue: instrumentContext)
        _selectedAquaAccountID = State(
            initialValue: roomRoute?.nativeAccountID ?? accountKey
        )
        _selectedAquaDirection = State(
            initialValue: Self.normalizedDirectionValue(direction)
        )
        _selectedAccountProvider = State(initialValue: broker)
        _selectedAccountContextID = State(initialValue: roomRoute.map { BrokerRoomContextPolicy.provider($0.provider) == "kraken" ? $0.connectionID : $0.accountID.uuidString } ?? accountKey)
        _selectedFocusedPositionID = State(initialValue: focusedPositionID)
        _workspaceSymbol = State(
            initialValue: Self.resolveSymbol(symbol)
        )
    }
    
    private var selectedSymbol: String {
        workspaceSymbol.tradeSymbol.uppercased()
    }
    
    private var selectedSymbolTrades: [LoggedTradeResponse] {
        selectedContextTrades.filter {
            if $0.providerKey == "ibkr", let conid = brokerInstrumentContext?.providerPair {
                return $0.providerPair == conid
            }
            return WatchSymbol.comparisonKey($0.symbol)
                == WatchSymbol.comparisonKey(selectedSymbol)
        }
    }

    private var selectedContextTrades: [LoggedTradeResponse] {
        if let route = roomRoute {
            guard !roomRouteInvalidated else { return [] }
            return viewModel.openTrades.filter { $0.showsPositionSnapshot
                && $0.canonicalAccountId?.lowercased() == route.accountID.uuidString.lowercased()
                && BrokerRoomContextPolicy.provider($0.providerKey) == BrokerRoomContextPolicy.provider(route.provider) }
        }
        guard let provider = selectedAccountProvider?
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !provider.isEmpty else {
            return viewModel.openTrades.filter(\.showsPositionSnapshot)
        }

        let providerIdentity = normalizedProviderIdentity(provider)
        return viewModel.openTrades.filter { trade in
            let tradeProvider = normalizedProviderIdentity(trade.providerKey)
            let providerMatches = tradeProvider == providerIdentity
                || (providerIdentity == "aqua" && tradeProvider == "matchtrader")
                || (providerIdentity == "matchtrader" && tradeProvider == "aqua")
            let accountMatches = selectedAccountContextID == nil
                || trade.connectionId == selectedAccountContextID
                || trade.brokerAccountId == selectedAccountContextID
                || trade.canonicalAccountId == selectedAccountContextID
                || trade.accountGroupKey == selectedAccountContextID
            return trade.showsPositionSnapshot && providerMatches && accountMatches
        }
    }

    private var selectedKrakenHoldings: [LoggedTradeResponse] {
        selectedContextTrades.filter {
            $0.providerKey == "kraken"
        }
    }

    private var selectedKrakenMarketValue: Double? {
        let values = selectedKrakenHoldings.compactMap { $0.currentHoldingEconomics.marketValue }
        return values.count != selectedKrakenHoldings.count || values.isEmpty ? nil : values.reduce(0, +)
    }

    private var selectedKrakenAuthoritativePnl: Double? {
        let values = selectedKrakenHoldings.compactMap { $0.currentHoldingEconomics.pnl }
        return values.count != selectedKrakenHoldings.count || values.isEmpty ? nil : values.reduce(0, +)
    }

    private func normalizedProviderIdentity(_ value: String) -> String {
        let compact = value.lowercased().filter(\.isLetter)
        if compact.contains("kraken") { return "kraken" }
        if compact.contains("aqua") { return "aqua" }
        if compact.contains("matchtrader") { return "matchtrader" }
        if compact.contains("interactivebrokers") || compact == "ibkr" {
            return "ibkr"
        }
        return compact
    }
    
    private var sortedOpenTrades: [LoggedTradeResponse] {
        selectedSymbolTrades + selectedContextTrades.filter {
            WatchSymbol.comparisonKey($0.symbol)
                != WatchSymbol.comparisonKey(selectedSymbol)
        }
    }
    
    private var selectedSymbolOpenPnl: Double? {
        TradePresentationPolicy.summarizePnl(selectedSymbolTrades.map(positionPnl)).knownTotal
    }

    private func positionPnl(_ trade: LoggedTradeResponse) -> Double? {
        if trade.providerKey == "kraken" {
            return trade.currentHoldingEconomics.pnl
        }
        if trade.providerKey == "ibkr" { return trade.pnlAvailable == false ? nil : trade.openPnl }
        return viewModel.portfolioMarks[trade.id]?.netPnl
            ?? viewModel.portfolioMarks[trade.id]?.openPnl ?? trade.netPnl ?? trade.openPnl
    }

    private func positionPrice(_ trade: LoggedTradeResponse) -> Double? {
        if trade.providerKey == "kraken" {
            return trade.currentHoldingEconomics.price
        }
        if trade.providerKey == "ibkr" { return trade.currentPrice }
        return viewModel.portfolioMarks[trade.id]?.currentPrice ?? trade.currentPrice
    }

    private var incomingAquaWorkspace: Bool {
        let context = (broker ?? "").lowercased()
        return context.contains("aqua")
            || context.contains("match trader")
            || context.contains("match-trader")
    }

    private var isAquaWorkspace: Bool {
        aquaContextActive
            || isAquaProvider(selectedAccountProvider)
    }

    private var effectiveBroker: String? {
        selectedAccountProvider
            ?? (isAquaWorkspace && selectedAquaAccountID != nil
                ? "Aqua Funding"
                : broker)
    }

    private var effectiveAccountKey: String? {
        if let selectedAccountContextID {
            return selectedAccountContextID
        }
        if isAquaWorkspace {
            return selectedAquaAccountID
        }
        // Once a provider has been explicitly selected, never reuse the
        // account from the original navigation route (for example an Aqua
        // login under Kraken context).
        return selectedAccountProvider == nil ? accountKey : nil
    }

    private var effectiveDirection: String? {
        isAquaWorkspace ? selectedAquaDirection : direction
    }

    private var activeTradeAlert: TradeNotificationRoute? {
        followsTradeAlerts ? alertNavigation.activeRoute : nil
    }

    private var effectiveFocusedPositionID: String? {
        activeTradeAlert?.positionId ?? selectedFocusedPositionID
    }

    private var nonAquaBrokerAccounts: [BrokerAccountResponse] {
        viewModel.brokerAccounts.filter { account in
            let context = [
                account.broker,
                account.platform,
                account.propFirmName
            ]
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()

            return !context.contains("aqua")
                && !context.contains("match trader")
                && !context.contains("match-trader")
        }
    }

    private var selectableBrokerAccounts: [BrokerAccountResponse] {
        viewModel.brokerAccounts.filter {
            $0.isActive
                && $0.normalizedParticipationState == "active"
                && !isTerminalAccountStatus($0.accountStatus)
        }
    }

    private var selectedInstrumentIsAquaTradable: Bool {
        guard isAquaWorkspace,
              viewModel.aquaAccountExecutionReady(selectedAquaAccountID) else {
            return false
        }
        return aquaInstruments.contains {
            $0.symbol.caseInsensitiveCompare(selectedSymbol) == .orderedSame
        }
    }

    private var selectedContextBrokerAccount: BrokerAccountResponse? {
        guard let selectedAccountContextID else { return nil }
        let matches = selectableBrokerAccounts.filter {
            $0.id.uuidString.caseInsensitiveCompare(selectedAccountContextID) == .orderedSame || $0.accountId == selectedAccountContextID
        }
        return matches.count == 1 ? matches[0] : nil
    }

    private var selectedProviderPositionSymbols: [WatchSymbol] {
        guard let selectedAccountProvider, !isAquaWorkspace else { return [] }
        let provider = selectedAccountProvider.lowercased()
        var seen = Set<String>()
        return viewModel.openTrades.compactMap { trade in
            let tradeProvider = (trade.platform ?? "").lowercased()
            let accountMatches = selectedAccountContextID == nil
                || trade.brokerAccountId == selectedAccountContextID
                || trade.accountGroupKey == selectedAccountContextID
            let providerMatches = !tradeProvider.isEmpty && (
                tradeProvider.contains(provider)
                || provider.contains(tradeProvider)
                || (provider.contains("ibkr")
                    && tradeProvider.contains("interactive broker"))
            )
            guard accountMatches,
                  providerMatches,
                  let symbol = WatchSymbol.resolve(trade.symbol),
                  seen.insert(symbol.requestSymbol).inserted else {
                return nil
            }
            return symbol
        }
    }

    private var workspaceErrorForDisplay: String? {
        guard let workspaceError = viewModel.errorMessage else {
            return nil
        }

        let normalizedWorkspaceError = workspaceError
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let normalizedAquaError = viewModel.aquaActivityError?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        // The Aqua panel already presents this retryable failure. Avoid a
        // second identical card immediately below it.
        return normalizedWorkspaceError == normalizedAquaError
            ? nil
            : workspaceError
    }
    
    var body: some View {
        Group {
            switch authorizationState {
            case .loading:
                AppBackground {
                    ProgressView("Verifying internal access...")
                        .tint(AppTheme.gold)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            case .allowed:
                if roomRouteInvalidated || !roomRouteStillSelected {
                    VStack(spacing: 16) {
                        Text("Choose an account again").font(.headline)
                        Text("The selected account is no longer available.").foregroundStyle(.secondary)
                        Button("Return to Broker Room", systemImage: "arrow.backward") { dismiss() }
                            .buttonStyle(.borderedProminent)
                    }.padding()
                } else { authorizedWorkspace
                    .productAnalytics("trading_workspace_viewed", accessToken: accessToken) }
            case .denied:
                AppBackground {
                    AppUnavailableView(
                        title: "Internal Workspace",
                        systemImage: "lock.shield",
                        message: "This workspace is available only to authorized internal testers."
                    )
                    .padding()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .ledgerTruthDidChange)) { _ in
            viewModel.invalidateLedgerState()
            Task {
                if isKrakenContext { await loadKrakenTraderContext() }
                try? await viewModel.refreshPersistedBrokerState(accessToken: accessToken)
                await loadWorkspace(force: true)
            }
        }
        .task {
            print(
                "[Navigation] from=trade-home to=trader-workspace "
                + "reason=user-or-authorized-route"
            )
            await verifyInternalAccess(showLoading: true)
        }
    }

    private var authorizedWorkspace: some View {
        WorkspaceSurfaceView(workspace: self)
        .task {
            print("[RefreshOwner] owner=workspace trigger=navigation")
            // A requested or restored Kraken UUID is untrusted until the
            // current server roster confirms exact membership. Do this before
            // the first account-specific Trader OS request.
            if isKrakenContext {
                await loadKrakenTraderContext()
            }
            // Trader OS owns workspace startup. Aqua must never gate the
            // initial Bat Cave render.
            async let workspaceLoad: Void = loadWorkspace(force: false)

            // Aqua health is lightweight and provides saved connection/account
            // metadata without triggering the expensive all-account positions
            // scan.
            if incomingAquaWorkspace {
                await viewModel.loadAquaActivity(
                    accessToken: accessToken,
                    fetchPositions: false,
                    accountId: nil
                )
            }

            // Only fetch live Aqua positions automatically when navigation
            // explicitly targets a particular Aqua account.
            if incomingAquaWorkspace,
               let selectedAquaAccountID {
                await viewModel.loadAquaActivity(
                    accessToken: accessToken,
                    fetchPositions: true,
                    accountId: selectedAquaAccountID,
                    reconcileProtectionEvents: false
                )
            }
            _ = await workspaceLoad

            await loadJournals()

        }
        .onChange(of: viewModel.brokerAccounts.map(\.id)) { restoreIBKRSelection() }
        .onChange(of: alertNavigation.activeRoute) {
            guard let route = activeTradeAlert else {
                return
            }

            Task {
                await followTradeAlert(route)
            }
        }
        .sheet(item: $selectedJournal) { journal in
            journalEditor(journal)
        }
        .sheet(item: $activeTradePrompt) { prompt in
            TradeActionSheet(
                prompt: prompt,
                currentQuotePrice: viewModel.portfolioMarks[prompt.trade.id]?.currentPrice
                    ?? prompt.trade.currentPrice,
                accessToken: accessToken,
                onComplete: {
                    await loadWorkspace(force: true)
                }
            )
        }
    }

    // Each concrete, non-generic view defers its body until SwiftUI evaluates
    // that child. Never inline these bodies into the parent construction chain.
    // The owner snapshot shares existing State locations; it creates no new
    // account, request, or preview state owner.
    private struct WorkspaceSurfaceView: View {
        let workspace: TradingWorkspaceView

        var body: some View {
            workspace.workspaceSurfaceContent
        }
    }

    private struct WorkspaceScrollContentView: View {
        let workspace: TradingWorkspaceView

        var body: some View {
            workspace.workspaceScrollContent
        }
    }

    private struct TradingWorkspaceHeaderView: View {
        let workspace: TradingWorkspaceView

        var body: some View {
            workspace.headerContent
        }
    }

    private struct WorkspaceSymbolPickerView: View {
        let workspace: TradingWorkspaceView

        var body: some View {
            workspace.workspaceSymbolPickerContent
        }
    }

    private struct KrakenTraderDisclosureView: View {
        let workspace: TradingWorkspaceView

        var body: some View {
            workspace.krakenTraderDisclosureContent
        }
    }

    private struct KrakenPreviewFormView: View {
        let workspace: TradingWorkspaceView

        var body: some View {
            workspace.krakenPreviewFormContent
        }
    }

    private struct KrakenCurrentHoldingsView: View {
        let workspace: TradingWorkspaceView

        var body: some View {
            workspace.krakenCurrentHoldingsContent
        }
    }

    private var workspaceSurfaceContent: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(colors: [Color(red: 0.07, green: 0.09, blue: 0.14), Color(red: 0.025, green: 0.035, blue: 0.055)], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()

                ScrollView {
                    WorkspaceScrollContentView(workspace: self)
                }

                if let zoomedCard = viewModel.zoomedCard {
                    zoomOverlay(card: zoomedCard, availableSize: proxy.size)
                }
            }
        }
    }

    private var workspaceScrollContent: some View {
                    VStack(alignment: .leading, spacing: 18) {
                        header

                        BrokerDiagnosticsPanel(
                            accessToken: accessToken
                        ) {
                            await refreshWorkspaceAndAqua()
                        }

                        brokerHealthPanel

                        BrokerManagementPanel(
                            selectedSymbol: selectedSymbol,
                            accessToken: accessToken,
                            focusedProvider: selectedAccountProvider,
                            focusedAccountID: selectedAccountContextID,
                            onProviderSelected: { provider in
                                selectManagedProvider(provider)
                            },
                            onAccountSelected: { provider, accountID, displayName in
                                selectManagedAccount(
                                    provider: provider,
                                    accountID: accountID,
                                    displayName: displayName
                                )
                            },
                            onConnectionDisconnected: { provider, connectionID in
                                reconcileDisconnectedConnection(
                                    provider: provider,
                                    connectionID: connectionID
                                )
                            }
                        ) {
                            await refreshWorkspaceAndAqua()
                        }

                        if isAquaWorkspace {
                            AquaTradeActivityPanel(
                            connection: viewModel.aquaConnection,
                            accountRosterResponse: viewModel.aquaAccountRoster,
                            positionsResponse: viewModel.aquaPositions,
                            brokerAccounts: viewModel.brokerAccounts,
                            selectedAccountID: selectedAquaAccountID,
                            selectedMarketSymbol: workspaceSymbol.tradeSymbol,
                            positionSize: viewModel.positionSize?.positionSize,
                            focusedPositionID: effectiveFocusedPositionID,
                            isLoading: viewModel.isLoadingAquaActivity,
                            errorMessage: viewModel.aquaActivityError,
                            protectionMessage: (
                                viewModel.aquaProtectionNotice
                            ),
                            accessToken: accessToken,
                            onRefresh: {
                                await refreshAquaOnly()
                            },
                            onLivePositionRefresh: {
                                await refreshLiveAquaPosition()
                            },
                            onClearBackendTrades: {
                                try await viewModel.clearAllBackendTrades(
                                    accessToken: accessToken
                                )
                            },
                            onMarketSymbolSelected: { symbol in
                                aquaContextActive = true
                                switchWorkspace(
                                    to: Self.resolveSymbol(symbol)
                                )
                            },
                            onInstrumentsChanged: { instruments in
                                aquaInstruments = instruments
                                if !instruments.isEmpty {
                                    aquaContextActive = true
                                }
                            },
                            onAccountSelected: { accountId in
                                aquaContextActive = true
                                selectedAquaAccountID = accountId
                                // Deselecting an Aqua account returns to the
                                // Aqua roster; it must not resurrect the
                                // provider from the original navigation route.
                                selectedAccountProvider = "Aqua Funding"
                                selectedAccountContextID = accountId
                                selectedAccountDisplayName = accountId
                                selectedAquaDirection = nil
                                aquaInstruments = []

                                guard let accountId else {
                                    viewModel.clearSelectedAquaActivity()
                                    return
                                }

                                Task {
                                    await viewModel.loadAquaActivity(
                                        accessToken: accessToken,
                                        accountId: accountId
                                    )
                                    await loadWorkspace(force: false)
                                }
                            },
                            onPositionSelected: { symbol, accountId, side, positionId in
                                aquaContextActive = true
                                selectedAquaAccountID = accountId
                                selectedAccountProvider = "Aqua Funding"
                                selectedAccountContextID = accountId
                                selectedAccountDisplayName = accountId
                                selectedAquaDirection = normalizedDirection(side)
                                selectedFocusedPositionID = positionId
                                switchWorkspace(
                                    to: Self.resolveSymbol(symbol)
                                )
                            }
                            )
                        }

                        if viewModel.isLoading,
                           !viewModel.openTrades.isEmpty {
                            OpenPositionsPanel(
                                trades: viewModel.openTrades,
                                marks: viewModel.portfolioMarks
                            )
                        }

                        if viewModel.isLoading {
                            ProgressView("Loading Trader Workspace...")
                                .frame(maxWidth: .infinity, minHeight: 180)
                        } else if let errorMessage = workspaceErrorForDisplay {
                            errorCard(errorMessage)
                        } else {
                            cardDeck
                        }
                    }
                    .padding()
                    .frame(maxWidth: 1180) // Reading-width cap; not a display/device breakpoint.
                    .frame(maxWidth: .infinity)
    }

    @MainActor
    private func verifyInternalAccess(showLoading: Bool) async {
        let requestID = UUID()
        authorizationRequestID = requestID
        var wasAlreadyAllowed: Bool = {
            if case .allowed = authorizationState {
                return true
            }
            return false
        }()
        if let cached = AppRefreshCoordinator.shared.cachedProfile(
            accessToken: accessToken
        ), InternalWorkspaceRoutePolicy.permits(
            .deepLink,
            authorization: cached.internalWorkspaceAuthorization
        ) {
            authorizationState = .allowed
            wasAlreadyAllowed = true
        }
        if showLoading && !wasAlreadyAllowed {
            authorizationState = .loading
        }
        do {
            let user: APIService.CurrentUserResponse
            if let fresh = AppRefreshCoordinator.shared.freshCachedProfile(
                accessToken: accessToken
            ) {
                user = fresh
                print("[RefreshCoordinator] event=workspace-profile action=used-fresh-cache")
            } else {
                user = try await AppRefreshCoordinator.shared.revalidateProfile(
                    accessToken: accessToken,
                    trigger: "workspace-authorization"
                )
            }
            guard authorizationRequestID == requestID else { return }
            let isAllowed = InternalWorkspaceRoutePolicy.permits(
                .deepLink,
                authorization: user.internalWorkspaceAuthorization
            )
            authorizationState = isAllowed ? .allowed : .denied
            if !isAllowed {
                dismiss()
            }
        } catch {
            guard authorizationRequestID == requestID else { return }
            let nsError = error as NSError
            let isAuthoritativeDenial =
                nsError.domain == "APIService"
                && (nsError.code == 401 || nsError.code == 403)

            if isAuthoritativeDenial || !wasAlreadyAllowed {
                authorizationState = .denied
                dismiss()
            }
        }
    }

    @MainActor
    private func loadJournals() async {
        do {
            journals = try await APIService.shared
                .fetchTradeJournals(accessToken: accessToken)
            journalError = nil
        } catch {
            journalError = error.localizedDescription
        }
    }

    private func loadWorkspace(force: Bool) async {
        if let route = roomRoute {
            let generation = AuthSessionCoordinator.shared.sessionGeneration
            let expected = BrokerRoomContextPolicy.provider(route.provider) == "kraken" ? route.connectionID : route.accountID.uuidString
            guard !roomRouteInvalidated, roomRouteStillSelected, selectedAccountContextID == expected,
                  BrokerRoomContextPolicy.provider(selectedAccountProvider ?? "") == BrokerRoomContextPolicy.provider(route.provider) else {
                roomRouteInvalidated = true; viewModel.invalidateLedgerState(); return
            }
            do {
                let roster = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: accessToken, force: false, includeInactive: true)
                guard !Task.isCancelled, AuthSessionCoordinator.shared.isCurrentSession(generation),
                      selectedAccountContextID == expected, roomRouteStillSelected else { return }
                guard let account = roster.first(where: { $0.id == route.accountID }),
                      account.brokerConnectionId == route.connectionID, account.accountId == route.nativeAccountID,
                      BrokerRoomContextPolicy.eligible(owner: account.userId, expectedOwner: route.owner,
                        provider: account.broker, expectedProvider: route.provider, active: account.isActive,
                        status: account.accountStatus, participation: account.participationState) else {
                    roomRouteInvalidated = true; viewModel.invalidateLedgerState(); return
                }
            } catch { roomRouteInvalidated = true; viewModel.invalidateLedgerState(); return }
        }
        let aquaAuthorityAvailable = !isAquaWorkspace
            || viewModel.aquaAccountExecutionReady(selectedAquaAccountID)
        let verifiedKrakenContextID = KrakenConnectionSelectionPolicy
            .accountSpecificContextID(
                eligibleConnectionIDs: krakenConnections.map(\.connectionId),
                selectedConnectionID: selectedAccountContextID,
                rosterValidated: krakenContextValidated
            )
        let krakenAuthorityAvailable = !isKrakenContext
            || verifiedKrakenContextID != nil
        let exactKrakenInstrumentAvailable = !isKrakenContext
            || selectedKrakenInstrument != nil
            || brokerInstrumentContext?.owns(
                canonicalSymbol: workspaceSymbol.requestSymbol
            ) == true
        let accountAuthorityAvailable = aquaAuthorityAvailable
            && krakenAuthorityAvailable
            && exactKrakenInstrumentAvailable
        let requestBroker = accountAuthorityAvailable ? effectiveBroker : nil
        let requestAccountKey = isKrakenContext
            ? verifiedKrakenContextID
            : (accountAuthorityAvailable ? effectiveAccountKey : nil)
        await viewModel.load(
            symbol: selectedSymbol,
            direction: effectiveDirection,
            broker: requestBroker,
            accountKey: brokerInstrumentContext?.accountID ?? requestAccountKey,
            connectionID: brokerInstrumentContext?.connectionID,
            providerSymbol: brokerInstrumentContext?.providerPair,
            useMatchTraderQuote: aquaAuthorityAvailable
                && selectedInstrumentIsAquaTradable,
            matchTraderAccountID: aquaAuthorityAvailable
                ? selectedAquaAccountID
                : nil,
            startingBalance: aquaAuthorityAvailable
                ? selectedContextBrokerAccount?.startingBalance
                : nil,
            currentBalance: aquaAuthorityAvailable
                ? (selectedContextBrokerAccount?.equity
                    ?? selectedContextBrokerAccount?.balance)
                : nil,
            accessToken: accessToken,
            force: force
        )
    }

    private func refreshWorkspaceAndAqua() async {
        await viewModel.loadAquaActivity(
            accessToken: accessToken,
            fetchPositions: false,
            accountId: nil,
            force: true
        )

        if let selectedAquaAccountID {
            async let selectedLoad: Void = viewModel.loadAquaActivity(
                accessToken: accessToken,
                accountId: selectedAquaAccountID,
                force: true
            )
            async let workspaceLoad: Void = loadWorkspace(force: true)
            _ = await (
                selectedLoad,
                workspaceLoad
            )
        } else {
            await loadWorkspace(force: true)
        }
    }

    private func refreshAquaOnly() async {
        await viewModel.loadAquaActivity(
            accessToken: accessToken,
            fetchPositions: false,
            accountId: nil,
            force: true
        )

        if let selectedAquaAccountID {
            await viewModel.loadAquaActivity(
                accessToken: accessToken,
                accountId: selectedAquaAccountID,
                force: true
            )
        }
    }

    private func refreshLiveAquaPosition() async {
        guard let selectedAquaAccountID else {
            return
        }

        await viewModel.loadAquaActivity(
            accessToken: accessToken,
            accountId: selectedAquaAccountID,
            force: true,
            reconcileProtectionEvents: false
        )
    }

    @MainActor
    private func followTradeAlert(
        _ route: TradeNotificationRoute
    ) async {
        aquaContextActive = true
        selectedAquaAccountID = route.accountId
        selectedAccountProvider = "Aqua Funding"
        selectedAccountContextID = route.accountId
        selectedAccountDisplayName = route.accountId
        selectedAquaDirection = normalizedDirection(route.side)

        let nextSymbol = Self.resolveSymbol(route.symbol)
        let symbolChanged = workspaceSymbol != nextSymbol
        workspaceSymbol = nextSymbol

        await viewModel.loadAquaActivity(
            accessToken: accessToken,
            accountId: route.accountId
        )

        if symbolChanged || viewModel.workspace == nil {
            await loadWorkspace(force: false)
        }
    }

    private func normalizedDirection(_ value: String?) -> String? {
        Self.normalizedDirectionValue(value)
    }

    private static func normalizedDirectionValue(
        _ value: String?
    ) -> String? {
        let clean = (value ?? "").lowercased()
        if clean.contains("buy") || clean.contains("long") { return "long" }
        if clean.contains("sell") || clean.contains("short") { return "short" }
        return nil
    }
    private var header: TradingWorkspaceHeaderView {
        TradingWorkspaceHeaderView(workspace: self)
    }

    @ViewBuilder
    private var headerContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Trader workspace")
                .font(.title2.bold())
                .foregroundStyle(AppTheme.primaryText)
            
            WorkspaceFlowLayout(layoutDirection: layoutDirection) {
                Label(workspaceSymbol.displayName, systemImage: "scope")
                    .font(.headline.bold())
                    .foregroundStyle(AppTheme.softGold)
                
                if let effectiveDirection {
                    pill(effectiveDirection.uppercased(), tint: AppTheme.primaryText)
                }

                if let effectiveBroker {
                    pill(effectiveBroker, tint: AppTheme.secondaryText)
                }

                if let selectedAccountDisplayName {
                    pill(selectedAccountDisplayName, tint: AppTheme.softGold)
                }
            }
            
            Text(viewModel.workspace?.effectiveSummary ?? "Trader OS command center for AI, broker quote source, timeframes, open trades, accounts, calendar, ML insights, journal, and stats.")
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondaryText)

            NavigationLink {
                MarketDetailView(
                    requestSymbol: workspaceSymbol.requestSymbol,
                    displayName: workspaceSymbol.displayName,
                    tradeSymbol: workspaceSymbol.tradeSymbol,
                    accessToken: accessToken,
                    broker: effectiveBroker,
                    accountKey: brokerInstrumentContext?.accountID ?? effectiveAccountKey,
                    connectionID: brokerInstrumentContext?.connectionID,
                    instrumentID: brokerInstrumentContext?.providerPair,
                    initialTimeframe: roomRoute?.timeframe
                )
            } label: {
                Label(
                    "Open chart, all timeframes, and Heikin Ashi",
                    systemImage: "chart.xyaxis.line"
                )
                .font(.caption.bold())
                .foregroundStyle(AppTheme.softGold)
            }

            workspaceSymbolPicker
        }
    }

    private var workspaceSymbolPicker: WorkspaceSymbolPickerView {
        WorkspaceSymbolPickerView(workspace: self)
    }

    @ViewBuilder
    private var workspaceSymbolPickerContent: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Switch Market")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.secondaryText)

            ScrollViewReader { reader in
                HStack(spacing: 8) {
                    marketStepButton(
                        systemImage: "chevron.left",
                        offset: -1,
                        items: WatchSymbol.presets,
                        reader: reader
                    )

                    ScrollView(.horizontal, showsIndicators: true) {
                        HStack(spacing: 8) {
                            ForEach(WatchSymbol.presets) { item in
                                Button {
                                    switchWorkspace(to: item)
                                } label: {
                                    Text(item.displayName)
                                        .font(.caption.bold())
                                        .foregroundStyle(
                                            workspaceSymbol == item
                                                ? AppTheme.deepBlack
                                                : AppTheme.primaryText
                                        )
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 8)
                                        .background(
                                            workspaceSymbol == item
                                                ? AppTheme.softGold
                                                : Color.secondary.opacity(0.08)
                                        )
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .id(item.id)
                            }
                        }
                    }

                    marketStepButton(
                        systemImage: "chevron.right",
                        offset: 1,
                        items: WatchSymbol.presets,
                        reader: reader
                    )
                }
            }

            if isKrakenContext {
                krakenTraderDisclosure
            } else {
                customSymbolEntry
                customSymbolFeedback
                if selectedAccountProvider?.lowercased() == "robinhood" {
                    if let account = viewModel.robinhoodAccount(selection: selectedAccountContextID, token: accessToken) {
                        RobinhoodEvidencePanel(account: account, token: accessToken)
                            .id("\(account.id)|\(account.brokerConnectionId ?? "")")
                    } else {
                        Text("Select a single verified Robinhood Crypto account in Broker Room. Securities are separate.")
                    }
                } else {
                    selectedAccountPositionStrip
                }
            }

            if isAquaWorkspace, selectedAquaAccountID != nil {
                Label(
                    "Aqua execution instruments",
                    systemImage: "checkmark.shield.fill"
                )
                .font(.caption.bold())
                .foregroundStyle(AppTheme.softGold)

                Text(
                    "These are execution shortcuts for the selected account. Live Market above remains available for global analysis."
                )
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)

                if aquaInstruments.isEmpty {
                    Text("Account instrument catalog is not loaded yet.")
                        .font(.caption)
                } else {
                    aquaInstrumentStrip
                }

                if !aquaInstruments.isEmpty,
                   !selectedInstrumentIsAquaTradable {
                    Label(
                        "Analysis only — not tradable on selected Aqua account",
                        systemImage: "eye.fill"
                    )
                    .font(.caption.bold())
                    .foregroundStyle(.orange)
                }
            }

            Text("Changing the ticker reloads Trader OS, timeframes, prediction context, and risk sizing without leaving the Bat Cave.")
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
        }
        .padding(.top, 4)
    }

    private var customSymbolEntry: some View {
        HStack(spacing: 8) {
                TextField("Any ticker", text: $customSymbolText)
                    .autocorrectionDisabled()
                    .focused($isCustomSymbolFocused)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .background(Color.secondary.opacity(0.07))
                    .clipShape(RoundedRectangle(cornerRadius: 11))

                Button("Load") {
                    guard let custom = WatchSymbol.resolve(customSymbolText) else {
                        symbolInputError = "Enter a real ticker like AAPL, BTC, Gold, or Silver."
                        return
                    }
                    symbolInputError = nil
                    isCustomSymbolFocused = false
                    switchWorkspace(to: custom)
                    customSymbolText = ""
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.softGold)
                .disabled(
                    customSymbolText
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                        .isEmpty
                )
        }
    }

    @ViewBuilder
    private var customSymbolFeedback: some View {
            if !customSymbolSuggestions.isEmpty {
                workspaceSuggestionStrip(customSymbolSuggestions)
            }

            if let symbolInputError {
                Text(symbolInputError)
                    .font(.caption.bold())
                    .foregroundStyle(.red)
            }
    }

    @ViewBuilder
    private var selectedAccountPositionStrip: some View {
            if !selectedProviderPositionSymbols.isEmpty {
                Label(
                    "Selected account positions",
                    systemImage: "briefcase.fill"
                )
                .font(.caption.bold())
                .foregroundStyle(AppTheme.softGold)
                workspaceSuggestionStrip(selectedProviderPositionSymbols)
            }
    }

    private var krakenTraderDisclosure: KrakenTraderDisclosureView {
        KrakenTraderDisclosureView(workspace: self)
    }

    @ViewBuilder
    private var krakenTraderDisclosureContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                isKrakenTraderExpanded.toggle()
                if isKrakenTraderExpanded {
                    Task { await loadKrakenTraderContext() }
                }
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("KRAKEN TRADER")
                            .font(.caption.bold())
                            .foregroundStyle(AppTheme.softGold)
                        Text(
                            selectedAccountDisplayName
                                ?? "Kraken selected • choose an account when ready"
                        )
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                        .lineLimit(1)
                        Text("\(selectedContextTrades.count) current position\(selectedContextTrades.count == 1 ? "" : "s")")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                    Spacer()
                    Image(systemName: isKrakenTraderExpanded ? "chevron.up" : "chevron.down")
                        .foregroundStyle(AppTheme.softGold)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isKrakenTraderExpanded {
                Text("Select the exact Kraken connection first. That account owns the holdings and execution catalog below; Live Market analysis remains independent.")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
                if !krakenConnections.isEmpty {
                    HStack {
                        Text("ACTIVE KRAKEN CONNECTION")
                        .font(.caption.bold())
                        .foregroundStyle(AppTheme.secondaryText)
                        Spacer()
                        Text("\(krakenConnections.count) connected")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(krakenConnections) { connection in
                                Button {
                                    selectKrakenConnection(connection)
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(connection.displayName ?? connection.connectionName)
                                            .font(.caption.bold())
                                        Text(krakenSyncState(for: connection).label)
                                            .font(.caption2)
                                        if krakenConnections.filter({
                                            ($0.displayName ?? $0.connectionName)
                                                .caseInsensitiveCompare(connection.displayName ?? connection.connectionName) == .orderedSame
                                        }).count > 1 {
                                            Text("…\(connection.connectionId.suffix(8))")
                                                .font(.caption2.monospaced())
                                        }
                                    }
                                    .foregroundStyle(AppTheme.primaryText)
                                    .padding(10)
                                    .background(Color.secondary.opacity(0.08))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(
                                                selectedAccountContextID == connection.connectionId
                                                    ? AppTheme.softGold : Color.clear,
                                                lineWidth: 2
                                            )
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                krakenPortfolioNow
                if selectedAccountContextID != nil {
                    customSymbolEntry
                    customSymbolFeedback
                    krakenInstrumentPicker
                    krakenPreviewForm
                    krakenCurrentHoldings
                } else {
                    Text("Choose a Kraken connection to inspect its holdings and build a validated order preview.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }
        }
        .padding(12)
        .background(Color.secondary.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .sheet(item: $selectedKrakenManagedTrade) { trade in
            KrakenHoldingSheet(trade: trade, account: krakenConnections.first {
                guard let id = UUID(uuidString: $0.connectionId) else { return false }
                return $0.isActive && $0.connectionId == selectedAccountContextID &&
                    trade.providerKey == "kraken" &&
                    UUID(uuidString: trade.brokerAccountId ?? "") == id &&
                    (trade.connectionId == nil || UUID(uuidString: trade.connectionId ?? "") == id)
            })
        }
    }

    private var krakenPortfolioNow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("KRAKEN PORTFOLIO NOW")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.softGold)
            if let connection = krakenConnections.first(where: {
                $0.connectionId == selectedAccountContextID
            }) {
                Text(connection.displayName ?? connection.connectionName)
                    .font(.headline)
                    .foregroundStyle(AppTheme.primaryText)
                detailGrid([
                    ("Holdings", "\(selectedKrakenHoldings.count)"),
                    ("Market Value", selectedKrakenMarketValue.map(formatMoney) ?? "Unavailable"),
                    ("Open P/L", selectedKrakenAuthoritativePnl.map(formatMoney) ?? "Unavailable")
                ])
                HStack {
                    Text(krakenSyncState(for: connection).label)
                        .font(.caption2.bold())
                        .foregroundStyle(
                            krakenSyncState(for: connection) == .failed
                                ? .red : AppTheme.secondaryText
                        )
                    Spacer()
                    Button("Refresh This Account") {
                        Task {
                            await synchronizeKrakenConnection(
                                connection.connectionId,
                                force: true
                            )
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(krakenSyncState(for: connection) == .syncing)
                }
                if selectedKrakenAuthoritativePnl == nil && !selectedKrakenHoldings.isEmpty {
                    Text("Current marks and market values remain available. P/L stays unavailable where Kraken has not supplied authoritative cost basis.")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            } else {
                Text("No Kraken connection selected.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
        .padding(10)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var krakenCurrentHoldings: KrakenCurrentHoldingsView {
        KrakenCurrentHoldingsView(workspace: self)
    }

    @ViewBuilder
    private var krakenCurrentHoldingsContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("RETAINED HOLDINGS")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.softGold)
            if selectedKrakenHoldings.isEmpty {
                Text("No broker-current holdings are available for this Kraken connection.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            } else {
                ForEach(selectedKrakenHoldings) { trade in
                    krakenHoldingCard(trade)
                }
            }
        }
    }

    @ViewBuilder
    private func krakenHoldingCard(_ trade: LoggedTradeResponse) -> some View {
        NormalizedPositionCard(position: trade)
        HStack {
            Button("Details") { selectedKrakenManagedTrade = trade }
            Button("Analyze \(trade.canonicalAsset ?? trade.marketDisplaySymbol)") {
                analyzeKrakenHolding(trade)
            }
        }.buttonStyle(.bordered)
    }

    @ViewBuilder
    private var krakenInstrumentPicker: some View {
        if !krakenInstruments.isEmpty {
            WorkstationInstrumentBrowser(
                items: krakenInstruments.map { WorkstationInstrumentItem(id: $0.providerSymbol, label: $0.displaySymbol,
                    symbol: $0.canonicalSymbol, assetClass: "Spot pairs · class unspecified", detail: "\($0.displayName ?? $0.displaySymbol) · \($0.base)/\($0.quote) · \($0.status)") },
                context: "Kraken · \(selectedAccountContextID ?? "Choose account") · spot catalog, not equity permission",
                accessToken: accessToken, selectedID: selectedKrakenInstrument?.providerSymbol,
                owned: Set(selectedKrakenHoldings.map { WorkstationInstrumentSearch.key($0.canonicalSymbol ?? $0.symbol) })
            ) { identifier in
                guard let instrument = krakenInstruments.first(where: { $0.providerSymbol == identifier }) else { return }
                selectedKrakenInstrument = instrument
                clearKrakenPreview()
                switchWorkspace(to: Self.resolveSymbol(instrument.canonicalSymbol))
            }.id(selectedAccountContextID)

        }
    }

    private var krakenPreviewForm: KrakenPreviewFormView {
        KrakenPreviewFormView(workspace: self)
    }

    @ViewBuilder
    private var krakenPreviewFormContent: some View {
        if let connectionID = selectedAccountContextID,
           let instrument = selectedKrakenInstrument {
            VStack(alignment: .leading, spacing: 10) {
                Text("NEW \(instrument.displaySymbol) TRADE / PREVIEW")
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.softGold)
                Text("Validation does not submit an order. Live confirmation requires a protected, approved ticket.")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)

                if let account = krakenConnections.first(where: { $0.connectionId == connectionID }) {
                    KrakenOrderReadbackView(account: account).id(connectionID)
                }
                Picker("Side", selection: $krakenOrderSide) {
                    Text("Buy").tag("buy")
                    Text("Sell").tag("sell")
                }
                .pickerStyle(.segmented)
                .onChange(of: krakenOrderSide) { clearKrakenPreview() }

                Picker("Order Type", selection: $krakenOrderType) {
                    Text("Market").tag("market")
                    Text("Limit").tag("limit")
                    Text("Stop Loss").tag("stop-loss")
                    Text("Stop Loss Limit").tag("stop-loss-limit")
                    Text("Take Profit").tag("take-profit")
                    Text("Take Profit Limit").tag("take-profit-limit")
                }
                .pickerStyle(.menu)
                .onChange(of: krakenOrderType) { clearKrakenPreview() }

                TextField("Quantity", text: $krakenQuantity)
                #if os(iOS)
                    .appDecimalKeyboard()
                #endif
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: krakenQuantity) { clearKrakenPreview() }
                if krakenOrderType == "limit" {
                    TextField("Limit price", text: $krakenLimitPrice)
                #if os(iOS)
                        .appDecimalKeyboard()
                #endif
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: krakenLimitPrice) { clearKrakenPreview() }
                    if krakenOrderSide == "buy" {
                        TextField("Conditional stop-loss price", text: $krakenProtectiveStop)
                            .textFieldStyle(.roundedBorder)
                            .onChange(of: krakenProtectiveStop) { clearKrakenPreview() }
                        Text("A stop can fill below its trigger. Validation places no order.")
                            .font(.caption2)
                    }
                } else if krakenOrderType != "market" {
                    TextField("Trigger price", text: $krakenTriggerPrice)
                    #if os(iOS)
                        .appDecimalKeyboard()
                    #endif
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: krakenTriggerPrice) { clearKrakenPreview() }
                    if krakenOrderType.hasSuffix("-limit") {
                        TextField("Secondary limit price", text: $krakenSecondaryPrice)
                    #if os(iOS)
                            .appDecimalKeyboard()
                    #endif
                            .textFieldStyle(.roundedBorder)
                            .onChange(of: krakenSecondaryPrice) { clearKrakenPreview() }
                    }
                }

                if krakenOrderType == "limit",
                   let account = krakenConnections.first(where: { $0.connectionId == connectionID }) {
                    KrakenMinimumView(account: account, pair: instrument.providerSymbol,
                                      side: krakenOrderSide, stop: krakenProtectiveStop,
                                      quantity: krakenQuantity, limit: krakenLimitPrice)
                        .id(krakenContextGeneration)
                }
                Button(isLoadingKrakenPreview ? "Validating…" : "Preview with Kraken") {
                    Task {
                        await requestKrakenPreview(
                            connectionID: connectionID,
                            instrument: instrument
                        )
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.softGold)
                .disabled(isLoadingKrakenPreview || krakenQuantity.isEmpty)

                if let error = krakenPreviewError {
                    Text(error).font(.caption).foregroundStyle(.red)
                }
                if let preview = krakenPreview {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Validated \(preview.side.uppercased()) \(preview.normalizedQuantity) \(preview.baseAsset)")
                            .font(.caption.bold())
                        Text("Pair: \(preview.providerPair) • Type: \(preview.orderType)")
                        if let notional = preview.estimatedNotional {
                            Text("Estimated value: \(notional) \(preview.quoteAsset)")
                        }
                        Text("Available: \(preview.availableRelevantBalance) \(preview.relevantBalanceAsset)")
                        ForEach(preview.warnings, id: \.self) { warning in
                            Text(warning)
                        }
                    }
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
                    .padding(10)
                    .background(Color.secondary.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        } else {
            Text("Choose a Kraken account and Kraken instrument to build a preview.")
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)
        }
    }

    private func marketStepButton(
        systemImage: String,
        offset: Int,
        items: [WatchSymbol],
        reader: ScrollViewProxy
    ) -> some View {
        Button {
            guard !items.isEmpty else {
                return
            }

            let currentIndex = items.firstIndex(of: workspaceSymbol) ?? 0
            let nextIndex = min(
                max(currentIndex + offset, 0),
                items.count - 1
            )
            let next = items[nextIndex]

            switchWorkspace(to: next)
            withAnimation {
                reader.scrollTo(next.id, anchor: .center)
            }
        } label: {
            Image(systemName: systemImage)
        }
        .buttonStyle(.borderedProminent)
        .tint(AppTheme.softGold)
        .foregroundStyle(AppTheme.deepBlack)
    }

    private var aquaInstrumentStrip: some View {
        ScrollViewReader { reader in
            HStack(spacing: 8) {
                Button {
                    guard let currentIndex = aquaInstruments.firstIndex(
                        where: {
                            $0.symbol.caseInsensitiveCompare(selectedSymbol)
                                == .orderedSame
                        }
                    ), currentIndex > aquaInstruments.startIndex else {
                        return
                    }

                    let previous = aquaInstruments[
                        aquaInstruments.index(before: currentIndex)
                    ]
                    switchWorkspace(to: Self.resolveSymbol(previous.symbol))
                    withAnimation {
                        reader.scrollTo(previous.symbol, anchor: .center)
                    }
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.softGold)
                .foregroundStyle(AppTheme.deepBlack)

                ScrollView(.horizontal, showsIndicators: true) {
                    HStack(spacing: 8) {
                        ForEach(aquaInstruments) { instrument in
                            Button {
                                switchWorkspace(
                                    to: Self.resolveSymbol(instrument.symbol)
                                )
                            } label: {
                                Text(instrument.symbol.uppercased())
                                    .font(.caption.bold())
                                    .foregroundStyle(
                                        instrument.symbol.caseInsensitiveCompare(
                                            selectedSymbol
                                        ) == .orderedSame
                                            ? AppTheme.deepBlack
                                            : AppTheme.primaryText
                                    )
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 8)
                                    .background(
                                        instrument.symbol.caseInsensitiveCompare(
                                            selectedSymbol
                                        ) == .orderedSame
                                            ? AppTheme.softGold
                                            : Color.secondary.opacity(0.08)
                                    )
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .id(instrument.symbol)
                        }
                    }
                    .padding(.vertical, 2)
                }

                Button {
                    guard let currentIndex = aquaInstruments.firstIndex(
                        where: {
                            $0.symbol.caseInsensitiveCompare(selectedSymbol)
                                == .orderedSame
                        }
                    ) else {
                        return
                    }

                    let nextIndex = aquaInstruments.index(after: currentIndex)
                    guard nextIndex < aquaInstruments.endIndex else {
                        return
                    }

                    let next = aquaInstruments[nextIndex]
                    switchWorkspace(to: Self.resolveSymbol(next.symbol))
                    withAnimation {
                        reader.scrollTo(next.symbol, anchor: .center)
                    }
                } label: {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.softGold)
                .foregroundStyle(AppTheme.deepBlack)
            }
        }
    }

    private func workspaceSuggestionStrip(
        _ items: [WatchSymbol]
    ) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items) { item in
                    Button {
                        symbolInputError = nil
                        customSymbolText = ""
                        isCustomSymbolFocused = false
                        switchWorkspace(to: item)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.displayName)
                                .font(.caption.bold())

                            Text(item.requestSymbol)
                                .font(.caption2)
                                .foregroundStyle(AppTheme.secondaryText)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .foregroundStyle(AppTheme.softGold)
                        .background(AppTheme.softGold.opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func switchWorkspace(
        to item: WatchSymbol
    ) {
        brokerInstrumentContext = nil
        workspaceSymbol = item
        if isKrakenContext {
            reconcileKrakenInstrumentToMarket()
        }
        workspaceLoadTask?.cancel()
        workspaceLoadTask = Task {
            // A symbol/account pair has its own cache key. It does not need
            // to destroy and force-reload every other Trader OS component.
            await loadWorkspace(force: false)
        }
    }

    private func analyzeKrakenHolding(_ trade: LoggedTradeResponse) {
        guard let context = trade.brokerInstrumentContext,
              context.provider.lowercased().contains("kraken") else { return }
        brokerInstrumentContext = context
        selectedAccountProvider = context.provider
        selectedAccountContextID = context.connectionID
        selectedAccountDisplayName = trade.accountNameForDisplay
        workspaceSymbol = Self.resolveSymbol(context.canonicalSymbol)
        reconcileKrakenInstrumentToMarket()
        workspaceLoadTask?.cancel()
        workspaceLoadTask = Task { await loadWorkspace(force: false) }
    }

    private static func resolveSymbol(
        _ raw: String
    ) -> WatchSymbol {
        WatchSymbol.resolve(raw) ?? WatchSymbol.custom(raw)
    }

    private var brokerHealthPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Broker Health", systemImage: "heart.text.square.fill")
                    .font(.headline.bold())
                    .foregroundStyle(AppTheme.softGold)

                Spacer()

                Text("\(viewModel.brokerHealth?.healthyConnections ?? 0)/\(viewModel.brokerHealth?.connectionCount ?? 0) healthy")
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.secondaryText)
            }

            if let heartbeats = viewModel.brokerHealth?.connections, !heartbeats.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(uniqueHeartbeats(heartbeats)) { heartbeat in
                            Button {
                                selectHeartbeat(heartbeat)
                            } label: {
                                brokerHeartbeatTile(heartbeat)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            } else if let companies = viewModel.brokerHealth?.companies, !companies.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(companies.keys.sorted(), id: \.self) { key in
                            if let company = companies[key] {
                                brokerHealthTile(
                                    brokerKey: key,
                                    health: company
                                )
                            }
                        }
                    }
                }
            } else {
                Text("No broker connection health loaded yet. Sync a broker to start showing live account status.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }

            // Provider-owned trader panels own account selection. Keeping a
            // second "Execution Accounts" carousel here created competing
            // Aqua/Kraken focus and transient provider/account mismatches.
        }
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.gray.opacity(0.25), lineWidth: 1)
        }
    }

    private func brokerHeartbeatTile(_ heartbeat: BrokerHeartbeat) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                Circle()
                    .fill(heartbeat.requiresCryptoEvidence ? Color.secondary : healthColor(heartbeat.dataState))
                    .frame(width: 9, height: 9)
                Text(heartbeat.displayName ?? displayBrokerName(heartbeat.provider))
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.primaryText)
                    .lineLimit(1)
            }
            if heartbeat.requiresCryptoEvidence {
                Text("Select to verify crypto evidence").font(.caption)
            } else {
            Text("\(heartbeat.connectionState.uppercased()) • \(heartbeat.dataState.uppercased())")
                .font(.caption2.bold())
                .foregroundStyle(healthColor(heartbeat.dataState))
            Text("\(heartbeat.positionCount) open position\(heartbeat.positionCount == 1 ? "" : "s")")
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
            if let pnl = heartbeat.unrealizedPnl {
                Text("\(pnl.formatted(.currency(code: "USD"))) unrealized")
                    .font(.caption2)
                    .foregroundStyle(pnl >= 0 ? .green : .red)
            }
            }
            if let lastSync = heartbeat.lastSuccessfulSync {
                Text("Last sync \(lastSync)")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
                    .lineLimit(1)
            }
        }
        .padding()
        .frame(width: 210, alignment: .leading)
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(
                    selectedAccountContextID == heartbeat.connectionId
                        ? AppTheme.softGold
                        : Color.clear,
                    lineWidth: 2
                )
        }
    }

    private func uniqueHeartbeats(_ values: [BrokerHeartbeat]) -> [BrokerHeartbeat] {
        var seen = Set<String>()
        return values.filter { seen.insert($0.connectionId.lowercased()).inserted }
    }

    private func brokerAccountContextTile(
        _ account: BrokerAccountResponse
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(account.preferredDisplayName)
                .font(.caption.bold())
                .foregroundStyle(AppTheme.primaryText)
                .lineLimit(1)
            Text(displayBrokerName(account.broker))
                .font(.caption2.bold())
                .foregroundStyle(AppTheme.softGold)
            Text((account.accountStatus ?? "active").uppercased())
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
            if let equity = account.equity ?? account.balance {
                Text(equity.formatted(.currency(code: account.currency ?? "USD")))
                    .font(.caption2.bold())
                    .foregroundStyle(AppTheme.primaryText)
            }
        }
        .padding()
        .frame(width: 190, alignment: .leading)
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(
                    selectedAccountContextID == account.accountId
                        ? AppTheme.softGold
                        : Color.clear,
                    lineWidth: 2
                )
        }
    }

    private func selectHeartbeat(_ heartbeat: BrokerHeartbeat) {
        selectedAccountProvider = heartbeat.provider
        selectedAccountDisplayName = heartbeat.displayName
        if isAquaProvider(heartbeat.provider) {
            aquaContextActive = true
            selectedAquaAccountID = nil
            selectedAccountContextID = nil
            aquaInstruments = []
            viewModel.clearSelectedAquaActivity()
        } else {
            aquaContextActive = false
            selectedAquaAccountID = nil
            selectedAccountContextID = heartbeat.provider.lowercased() == "ibkr" ? nil : heartbeat.connectionId
        }
        if heartbeat.provider.lowercased() == "ibkr" { restoreIBKRSelection() }
        print(
            "[AccountContext] provider=\(heartbeat.provider) "
            + "connection=\(heartbeat.connectionId) cache=preserved"
        )
        if isKrakenProvider(heartbeat.provider) {
            krakenContextValidated = false
            Task {
                await loadKrakenTraderContext()
                await viewModel.refreshPersistedOpenTrades(accessToken: accessToken)
                await loadWorkspace(force: false)
                await synchronizeKrakenConnection(heartbeat.connectionId)
            }
            return
        }
        Task { await loadWorkspace(force: false) }
    }

    private func selectManagedProvider(_ provider: String) {
        brokerInstrumentContext = nil
        selectedAccountProvider = provider
        selectedAccountContextID = nil
        selectedAccountDisplayName = nil
        selectedFocusedPositionID = nil
        aquaContextActive = isAquaProvider(provider)
        selectedAquaAccountID = nil
        if isKrakenProvider(provider) {
            krakenContextValidated = false
            Task {
                await loadKrakenTraderContext()
                await loadWorkspace(force: false)
            }
            return
        }
        Task { await loadWorkspace(force: false) }
    }

    private func selectManagedAccount(
        provider: String,
        accountID: String,
        displayName: String
    ) {
        brokerInstrumentContext = nil
        selectedAccountProvider = provider
        selectedAccountContextID = accountID
        selectedAccountDisplayName = displayName
        selectedFocusedPositionID = nil
        aquaContextActive = isAquaProvider(provider)
        selectedAquaAccountID = aquaContextActive ? accountID : nil
        if isKrakenProvider(provider) {
            krakenContextValidated = false
            Task {
                await loadKrakenTraderContext()
                await viewModel.refreshPersistedOpenTrades(accessToken: accessToken)
                await loadWorkspace(force: false)
                await synchronizeKrakenConnection(accountID)
            }
            return
        }
        Task { await loadWorkspace(force: false) }
    }

    private func restoreIBKRSelection() {
        guard roomRoute == nil, selectedAccountProvider?.lowercased() == "ibkr", selectedAccountContextID == nil else { return }
        let accounts = selectableBrokerAccounts.filter { $0.broker.lowercased() == "ibkr" }
        let owners = Set(accounts.map(\.userId))
        guard owners.count == 1, let owner = owners.first,
              let saved = UserDefaults.standard.string(forKey: "workspace.ibkr.selection." + owner),
              let account = accounts.first(where: { $0.id.uuidString == saved }) else { return }
        selectBrokerAccount(account)
    }

    private func selectBrokerAccount(_ account: BrokerAccountResponse) {
        if account.broker.lowercased() == "ibkr" {
            UserDefaults.standard.set(account.id.uuidString, forKey: "workspace.ibkr.selection." + account.userId)
        }
        brokerInstrumentContext = nil
        selectedAccountProvider = account.broker
        selectedAccountContextID = account.broker.lowercased() == "ibkr" ? account.id.uuidString : account.accountId
        selectedAccountDisplayName = account.preferredDisplayName
        if isAquaProvider("\(account.broker) \(account.platform ?? "")") {
            aquaContextActive = true
            selectedAquaAccountID = account.accountId
            aquaInstruments = []
            Task {
                async let accountLoad: Void = viewModel.loadAquaActivity(
                    accessToken: accessToken,
                    accountId: account.accountId
                )
                async let workspaceLoad: Void = loadWorkspace(force: false)
                _ = await (accountLoad, workspaceLoad)
            }
        } else {
            aquaContextActive = false
            selectedAquaAccountID = nil
            if isKrakenProvider(account.broker) {
                Task {
                    await loadKrakenTraderContext()
                    if isKrakenTraderExpanded {
                        await loadKrakenInstrumentUniverse()
                    }
                    await viewModel.refreshPersistedOpenTrades(accessToken: accessToken)
                    await loadWorkspace(force: false)
                    await synchronizeKrakenConnection(account.accountId)
                }
                return
            }
            Task { await loadWorkspace(force: false) }
        }
    }

    private func isKrakenProvider(_ value: String?) -> Bool {
        (value ?? "").lowercased().contains("kraken")
    }

    private func reconcileDisconnectedConnection(
        provider: String,
        connectionID: String
    ) {
        guard isKrakenProvider(provider),
              selectedAccountContextID == connectionID else {
            return
        }
        selectedAccountContextID = nil
        selectedAccountDisplayName = nil
        selectedFocusedPositionID = nil
        selectedAccountProvider = "kraken"
        krakenContextValidated = false
        if UserDefaults.standard.string(
            forKey: krakenConnectionPreferenceKey
        ) == connectionID {
            UserDefaults.standard.removeObject(
                forKey: krakenConnectionPreferenceKey
            )
        }
        print(
            "[AccountContext] provider=kraken connection=..."
            + "\(connectionID.suffix(8)) action=disconnected-focus-cleared"
        )
    }

    @MainActor
    private func loadKrakenInstrumentUniverse() async {
        do {
            krakenInstruments = try await AppRefreshCoordinator.shared
                .krakenInstruments(accessToken: accessToken)
                .instruments
            print(
                "[InstrumentUniverse] provider=kraken cached="
                + "\(krakenInstruments.count)"
            )
        } catch {
            // Account selection remains valid even when metadata refresh is
            // unavailable. Existing positions and generic research stay up.
            print("[InstrumentUniverse] provider=kraken action=unavailable-preserved")
        }
    }

    @MainActor
    private func loadKrakenTraderContext() async {
        let generation = UUID()
        krakenRosterGeneration = generation
        do {
            let connectionResponse = try await APIService.shared.fetchKrakenConnections(
                accessToken: accessToken
            )
            guard krakenRosterGeneration == generation else { return }
            krakenConnections = connectionResponse.connections.filter {
                $0.isActive && !["disconnected", "disabled"]
                    .contains($0.status.lowercased())
            }
            krakenContextValidated = true

            let storedID = UserDefaults.standard.string(
                forKey: krakenConnectionPreferenceKey
            )
            let requestedID = isKrakenContext ? selectedAccountContextID : nil
            let resolution = KrakenConnectionSelectionPolicy.resolve(
                eligibleConnectionIDs: krakenConnections.map(\.connectionId),
                requestedConnectionID: requestedID,
                storedConnectionID: storedID,
                explicitSelection: roomRoute != nil
            )
            if resolution.storedSelectionRejected {
                UserDefaults.standard.removeObject(
                    forKey: krakenConnectionPreferenceKey
                )
            }
            if resolution.requestedSelectionRejected && isKrakenContext {
                selectedAccountContextID = nil
                selectedAccountDisplayName = nil
                selectedFocusedPositionID = nil
            }
            let chosen = krakenConnections.first {
                $0.connectionId == resolution.selectedConnectionID
            }
            if let chosen {
                selectKrakenConnection(chosen, reloadWorkspace: false)
            }

            // Instrument metadata is independent of connection authority. A
            // catalog failure must not invalidate an exact current account.
            Task {
                do {
                    let instrumentResponse = try await AppRefreshCoordinator.shared
                        .krakenInstruments(accessToken: accessToken)
                    guard krakenRosterGeneration == generation else { return }
                    krakenInstruments = instrumentResponse.instruments
                    reconcileKrakenInstrumentToMarket()
                } catch {
                    print(
                        "[InstrumentUniverse] provider=kraken "
                        + "action=unavailable-preserved"
                    )
                }
            }
        } catch {
            guard krakenRosterGeneration == generation else { return }
            krakenContextValidated = false
            print("[KrakenTrader] action=context-unavailable cached-state=preserved")
        }
    }

    private var krakenConnectionPreferenceKey: String {
        "kraken.selected-connection."
            + APIRefreshKey.ownerScope(accessToken: accessToken)
    }

    private func selectKrakenConnection(
        _ connection: KrakenConnectionSummary,
        reloadWorkspace: Bool = true
    ) {
        guard krakenConnections.contains(where: {
            $0.connectionId == connection.connectionId
        }) else {
            return
        }
        krakenContextValidated = true
        selectedAccountProvider = "kraken"
        selectedAccountContextID = connection.connectionId
        selectedAccountDisplayName = connection.displayName ?? connection.connectionName
        selectedFocusedPositionID = nil
        aquaContextActive = false
        selectedAquaAccountID = nil
        UserDefaults.standard.set(
            connection.connectionId,
            forKey: krakenConnectionPreferenceKey
        )
        clearKrakenPreview()
        if reloadWorkspace {
            Task {
                // Exact persisted holdings render before the optional broker
                // refresh. Selection never borrows another connection's state.
                await viewModel.refreshPersistedOpenTrades(accessToken: accessToken)
                guard selectedAccountContextID == connection.connectionId else { return }
                await loadWorkspace(force: false)
                await synchronizeKrakenConnection(connection.connectionId)
            }
        }
    }

    private func krakenSyncState(
        for connection: KrakenConnectionSummary
    ) -> KrakenConnectionSyncState {
        krakenSyncTracker.state(
            for: connection.connectionId,
            hasLastSync: connection.lastSyncAt != nil
        )
    }

    @MainActor
    private func synchronizeKrakenConnection(
        _ connectionID: String,
        force: Bool = false
    ) async {
        guard krakenSyncTracker.begin(
            connectionID: connectionID,
            eligibleConnectionIDs: Set(krakenConnections.map(\.connectionId)),
            force: force
        ) else { return }
        print("[KrakenTrader] connection=...\(connectionID.suffix(8)) action=sync-start")
        do {
            _ = try await APIService.shared.syncKrakenConnection(
                connectionId: connectionID,
                accessToken: accessToken
            )
            try await viewModel.refreshPersistedBrokerState(accessToken: accessToken)
            if selectedAccountContextID == connectionID {
                await loadWorkspace(force: true)
            }
            krakenSyncTracker.complete(connectionID: connectionID)
            print("[KrakenTrader] connection=...\(connectionID.suffix(8)) action=sync-complete")
        } catch {
            krakenSyncTracker.fail(connectionID: connectionID)
            print("[KrakenTrader] connection=...\(connectionID.suffix(8)) action=sync-failed last-known=preserved")
        }
    }

    private func reconcileKrakenInstrumentToMarket() {
        let key = WatchSymbol.comparisonKey(selectedSymbol)
        selectedKrakenInstrument = krakenInstruments.first {
            (brokerInstrumentContext?.providerPair != nil
                && $0.providerSymbol == brokerInstrumentContext?.providerPair)
                || WatchSymbol.comparisonKey($0.canonicalSymbol) == key
                || WatchSymbol.comparisonKey($0.displaySymbol) == key
        }
        clearKrakenPreview()
    }

    private func clearKrakenPreview() {
        krakenContextGeneration = UUID()
        krakenPreview = nil
        krakenPreviewError = nil
    }

    @MainActor
    private func requestKrakenPreview(
        connectionID: String,
        instrument: KrakenInstrument
    ) async {
        let generation = krakenContextGeneration
        isLoadingKrakenPreview = true
        krakenPreviewError = nil
        defer { isLoadingKrakenPreview = false }
        do {
            let response = try await APIService.shared.previewKrakenExecution(
                KrakenExecutionPreviewRequest(
                    connectionId: connectionID,
                    canonicalSymbol: instrument.canonicalSymbol,
                    providerPair: instrument.providerSymbol,
                    side: krakenOrderSide,
                    orderType: krakenOrderType,
                    quantity: krakenQuantity,
                    limitPrice: krakenOrderType == "limit" ? optionalKrakenText(krakenLimitPrice) : nil,
                    triggerPrice: ["market","limit"].contains(krakenOrderType) ? nil : optionalKrakenText(krakenTriggerPrice),
                    secondaryPrice: krakenOrderType.hasSuffix("-limit") ? optionalKrakenText(krakenSecondaryPrice) : nil,
                    protectiveStop: krakenOrderSide == "buy" && krakenOrderType == "limit" ? optionalKrakenText(krakenProtectiveStop) : nil
                ),
                accessToken: accessToken
            )
            guard generation == krakenContextGeneration,
                  response.preview.connectionId.lowercased() == connectionID.lowercased(),
                  selectedAccountContextID == connectionID,
                  selectedKrakenInstrument?.providerSymbol == instrument.providerSymbol else {
                return
            }
            krakenPreview = response.preview
        } catch {
            guard generation == krakenContextGeneration else { return }
            krakenPreviewError = error.localizedDescription
        }
    }

    private func optionalKrakenText(_ value: String) -> String? {
        let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? nil : clean
    }

    private func brokerHealthTile(
        brokerKey: String,
        health: BrokerCompanyHealth
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Circle()
                    .fill(healthColor(health.status))
                    .frame(width: 9, height: 9)

                Text(displayBrokerName(brokerKey))
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.primaryText)
                    .lineLimit(1)
            }

            Text((health.status ?? "unknown").uppercased())
                .font(.caption2.bold())
                .foregroundStyle(healthColor(health.status))

            Text("\(health.connected ?? 0)/\(health.total ?? 0) connections")
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
        }
        .padding()
        .frame(width: 150, alignment: .leading)
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func healthColor(_ status: String?) -> Color {
        switch (status ?? "").lowercased() {
        case "healthy", "connected", "synced", "active", "live":
            return .green
        case "partial", "warning", "degraded":
            return .yellow
        case "offline", "error", "failed", "disconnected":
            return .red
        default:
            return .gray
        }
    }

    private func isAquaProvider(_ value: String?) -> Bool {
        let normalized = (value ?? "").lowercased()
        return normalized.contains("aqua")
            || normalized.contains("match trader")
            || normalized.contains("match-trader")
            || normalized.contains("match_trader")
    }

    private func isTerminalAccountStatus(_ value: String?) -> Bool {
        let normalized = (value ?? "").lowercased()
        return [
            "breached", "closed", "disabled", "expired",
            "failed", "inactive", "terminated",
        ].contains { normalized.contains($0) }
    }

    private func displayBrokerName(_ value: String) -> String {
        switch value.lowercased() {
        case "aqua_funded":
            return "Aqua"
        case "trade_the_pool":
            return "TTP"
        case "match_trader":
            return "Match-Trader"
        case "ibkr":
            return "IBKR"
        case "crypto_com":
            return "Crypto.com"
        case "trade_station":
            return "TradeStation"
        default:
            return value
                .replacingOccurrences(of: "_", with: " ")
                .capitalized
        }
    }
    
    private var cardDeck: some View {
        WorkspaceCardLayout(accessibilityText: dynamicTypeSize.isAccessibilitySize,
                            layoutDirection: layoutDirection) {
            ForEach(versionOneCards) { card in
                workspaceCard(card)
            }
        }
    }

    private func workspaceCard(_ card: TradingWorkspaceCard) -> some View {
        Button {
            viewModel.zoom(card)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(card.title, systemImage: card.systemImage)
                        .font(.headline.bold())
                        .foregroundStyle(AppTheme.softGold)
                    
                    Spacer()
                    
                    Text(selectedSymbol)
                        .font(.caption.bold())
                        .foregroundStyle(AppTheme.secondaryText)
                }
                
                Divider()
                
                cardContent(card)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                tapHint
            }
            .padding()
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(Color.gray.opacity(0.25), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }
    
    private var tapHint: some View {
        Text("Tap for details")
            .font(.caption2.bold())
            .foregroundStyle(AppTheme.softGold)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
    
    @ViewBuilder
    private func cardContent(_ card: TradingWorkspaceCard) -> some View {
        switch card {
        case .traderOS:
            TraderOSWorkspaceCard(traderOS: viewModel.traderOS, selectedSymbol: selectedSymbol)

        case .positionSize:
            PositionSizeWorkspaceCard(positionSize: viewModel.positionSize, selectedSymbol: selectedSymbol)

        case .quoteSource:
            QuoteSourceWorkspaceCard(quote: viewModel.traderOS?.quoteResolution, selectedSymbol: selectedSymbol)

        case .timeframes:
            TimeframesWorkspaceCard(multiTimeframe: viewModel.traderOS?.multiTimeframe, selectedSymbol: selectedSymbol)
            
        case .liveMonitor:
            VStack(alignment: .leading, spacing: 8) {
                Text("Trade Doctor")
                    .font(.headline.bold())
                    .foregroundStyle(AppTheme.primaryText)
                
                if selectedSymbolTrades.isEmpty {
                    Text("No tracked open trade for \(selectedSymbol).")
                    Text("Pre-trade context only until broker sync confirms a live position.")
                } else {
                    detailGrid([
                        ("Symbol Trades", "\(selectedSymbolTrades.count)"),
                        ("Symbol P/L", formatMoney(selectedSymbolOpenPnl)),
                        ("All Open", "\(viewModel.openTrades.count)")
                    ])
                    
                    ForEach(Array(selectedSymbolTrades.prefix(4)), id: \.id) { trade in
                        tradeRow(trade)
                    }
                }
            }
            
        case .openTrades:
            VStack(alignment: .leading, spacing: 8) {
                detailGrid([
                    ("Tracked Open", "\(selectedContextTrades.count)"),
                    ("\(selectedSymbol)", "\(selectedSymbolTrades.count)"),
                    ("Symbol P/L", formatMoney(selectedSymbolOpenPnl))
                ])
                
                if selectedSymbolTrades.isEmpty {
                    Text("No open \(selectedSymbol) trade found.")
                        .foregroundStyle(AppTheme.softGold)
                }
                
                ForEach(Array(sortedOpenTrades.prefix(6)), id: \.id) { trade in
                    tradeRow(trade)
                }
            }
            
        case .calendar:
            if let calendar = viewModel.calendar {
                detailGrid([
                    ("Days", "\(calendar.summary.totalDays)"),
                    ("Green", "\(calendar.summary.greenDays)"),
                    ("Red", "\(calendar.summary.redDays)"),
                    ("Win Rate", "\(Int(calendar.summary.winRate.rounded()))%")
                ])
            } else {
                Text("Calendar not loaded yet.")
            }
            
        case .brokerAccounts:
            VStack(alignment: .leading, spacing: 10) {
                let selectedAccount = selectedBrokerAccount()
                let selectedPreset = selectedAccount.flatMap {
                    BrokerPreset.from($0.broker) ?? BrokerPreset.from($0.platform)
                }

                detailGrid([
                    ("Accounts", "\(nonAquaBrokerAccounts.count)"),
                    ("Current", selectedPreset?.displayName ?? selectedAccount?.broker ?? broker ?? "Auto"),
                    ("Type", accountTypeLabel(for: selectedAccount))
                ])

                if nonAquaBrokerAccounts.isEmpty {
                    Text("No non-Aqua broker accounts loaded. Aqua accounts stay inside Aqua Live Activity.")
                        .foregroundStyle(AppTheme.softGold)
                }

                ForEach(Array(nonAquaBrokerAccounts.prefix(5)), id: \.id) { account in
                    accountRow(account)
                }
            }
            
        case .stats:
            if let stats = viewModel.tradeStats {
                let netPnl = stats.totalNetPnl ?? stats.totalRealizedPnl
                
                detailGrid([
                    ("Closed", "\(stats.totalClosedTrades)"),
                    ("Win Rate", formatPercent(stats.winRate)),
                    ("Net P/L", stats.monetaryTotalsComparable == false ? "Currency unavailable" : LaunchAccountingPolicy.monetaryText(netPnl, currency: stats.currency)),
                    ((stats.openPnlUnavailableCount ?? 0) > 0 ? "Known Open P/L (\(stats.openPnlUnavailableCount ?? 0) unpriced)" : "Open P/L", stats.openMonetaryTotalsComparable == false ? "Currency unavailable" : (stats.displayOpenPnl.map { LaunchAccountingPolicy.monetaryText($0, currency: stats.openCurrency) } ?? "Unavailable"))
                ])
            } else {
                Text("Stats not loaded yet.")
            }
            
        case .journal:
            VStack(alignment: .leading, spacing: 8) {
                if let journalError {
                    Text(journalError)
                        .foregroundStyle(.red)
                } else if journals.isEmpty {
                    Text("No journal entries yet. Confirmed broker trades will appear here for review.")
                        .lineLimit(4)
                } else {
                    detailGrid([
                        ("Entries", "\(journals.count)"),
                        ("Latest", journals.first?.symbol ?? "--"),
                        ("Learning", "Connected")
                    ])

                    ForEach(Array(journals.prefix(3))) { journal in
                        journalSummary(journal)
                    }
                }
            }
            
        case .mlInsights:
            MLInsightsCard(
                memory: viewModel.mlInsights?.memory,
                patterns: viewModel.mlInsights?.patterns,
                profile: viewModel.mlInsights?.profile,
                calendar: viewModel.mlInsights?.calendar,
                message: viewModel.mlInsights?.message
            )
        }
    }

    private func tradeRow(_ trade: LoggedTradeResponse) -> some View {
        Button {
            selectedFocusedPositionID = trade.externalPositionId
                ?? trade.id.uuidString
            activeTradePrompt = .editTrade(trade)
        } label: {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(
                    viewModel.portfolioMarks[trade.id]?.displaySymbol
                        ?? trade.marketDisplaySymbol
                )
                    .font(.headline.bold())
                    .foregroundStyle(trade.symbol.uppercased() == selectedSymbol ? AppTheme.softGold : AppTheme.primaryText)

                Spacer()

                if let pnl = positionPnl(trade) {
                    Text(formatMoney(pnl))
                        .font(.caption.bold())
                        .foregroundStyle(pnl >= 0 ? .green : .red)
                }
            }

            HStack(spacing: 14) {
                detailMini(
                    title: "Entry",
                    value: trade.knownEntryPrice.map(formatPrice) ?? "Unavailable"
                )
                detailMini(
                    title: "Current",
                    value: formatPrice(
                        positionPrice(trade)
                    )
                )
                detailMini(title: "Qty", value: MarketNumberFormat.quantity(trade.quantity))
            }

            if trade.providerKey == "ibkr" {
                Text(trade.isLivePosition ? "IBKR broker snapshot" : "Last-known IBKR snapshot • stale")
                    .font(.caption2.bold())
                    .foregroundStyle(trade.isLivePosition ? AppTheme.secondaryText : .orange)
            }

            if let broker = trade.platform {
                Text("Broker: \(broker)")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }

            Text(
                trade.providerKey == "kraken"
                    ? "Review the holding and check matching journal orders."
                    : "Tap to manage this tracked trade."
            )
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
        }
        .padding(.vertical,4)
        }
        .buttonStyle(.plain)
    }

    private func accountRow(_ account: BrokerAccountResponse) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(account.preferredDisplayName)
                    .font(.subheadline.bold())
                    .foregroundStyle(AppTheme.primaryText)

                Spacer()

                Text(BrokerPreset.from(account.broker)?.displayName ?? account.broker)
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.softGold)
            }

            HStack(spacing:16) {
                detailMini(title: "Equity", value: formatMoney(account.equity ?? account.balance))
                detailMini(title: "Daily DD", value: formatMoney(account.dailyDrawdownRemaining))
                detailMini(title: "Max DD", value: formatMoney(account.maxDrawdownRemaining))
            }
        }
        .padding(.vertical,4)
    }

    private func detailGrid(_ rows:[(String,String)]) -> some View {
        VStack(alignment:.leading, spacing:8) {
            ForEach(rows.indices,id:\.self) { index in
                HStack {
                    Text(rows[index].0)
                        .foregroundStyle(AppTheme.secondaryText)

                    Spacer()

                    Text(rows[index].1)
                        .fontWeight(.bold)
                        .foregroundStyle(AppTheme.primaryText)
                }
            }
        }
    }

    private func detailMini(title:String,value:String) -> some View {
        VStack(alignment:.leading,spacing:2){
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)

            Text(value)
                .font(.caption.bold())
                .foregroundStyle(AppTheme.primaryText)
        }
    }

    private func pill(_ text:String,tint:Color)->some View {
        Text(text)
            .font(.caption.bold())
            .foregroundStyle(tint)
            .padding(.horizontal,10)
            .padding(.vertical,5)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
    }

    private func timeframeIcon(_ value:String?) -> String {
        let clean = (value ?? "").lowercased()

        if clean.contains("bull") || clean.contains("up") || clean.contains("long") { return "🟢" }
        if clean.contains("bear") || clean.contains("down") || clean.contains("short") { return "🔴" }
        if clean.contains("wait") || clean.contains("mixed") || clean.contains("chop") { return "🟡" }

        return "⚪️"
    }

    private func selectedBrokerAccount() -> BrokerAccountResponse? {
        if let selectedContextBrokerAccount {
            return selectedContextBrokerAccount
        }
        guard let accountKey else { return nil }
        let matches = nonAquaBrokerAccounts.filter {
            $0.id.uuidString.caseInsensitiveCompare(accountKey) == .orderedSame || $0.accountId == accountKey
        }
        return matches.count == 1 ? matches[0] : nil
    }

    private func accountTypeLabel(for account: BrokerAccountResponse?) -> String {
        guard let account else { return "Auto Detect" }

        let preset = BrokerPreset.from(account.broker) ?? BrokerPreset.from(account.platform)

        if preset?.isPropFirm == true { return "Prop Firm" }
        if preset?.isCryptoExchange == true { return "Crypto Exchange" }

        return "Brokerage"
    }

    private func zoomOverlay(card: TradingWorkspaceCard, availableSize: CGSize) -> some View {
        ZStack {
            Color.black.opacity(0.60)
                .ignoresSafeArea()

            VStack(alignment:.leading,spacing:18){
                HStack{
                    Label(card.title, systemImage: card.systemImage)
                        .font(.title2.bold())
                        .foregroundStyle(AppTheme.softGold)

                    Spacer()

                    Button {
                        viewModel.closeZoom()
                    } label: {
                        Image(systemName:"xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(AppTheme.gold)
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("Close workspace details")
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Workspace Details").font(.headline)
                        Text("Review the selected market, quote, timeframe, and open-position context.")
                            .foregroundStyle(AppTheme.secondaryText)
                        Divider()
                        if card == .journal {
                            journalDetailContent
                        } else {
                            cardContent(card)
                        }
                    }
                }
                .frame(minHeight: 0)
            }
            .padding()
            .frame(width: max(0, min(760, availableSize.width - 32)),
                   height: max(0, availableSize.height - 32))
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius:24))
            .padding()
        }
    }

    private func journalSummary(
        _ journal: TradeJournalResponse
    ) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(journal.symbol ?? "Trade")
                    .font(.subheadline.bold())
                    .foregroundStyle(AppTheme.primaryText)
                Text(journal.broker ?? "ChaseINGreen Journal")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            }

            Spacer()

            if let pnl = journal.netPnl {
                Text(formatMoney(pnl))
                    .font(.caption.bold())
                    .foregroundStyle(pnl >= 0 ? .green : .red)
            }
        }
        .padding(.vertical, 4)
    }

    private var journalDetailContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if journals.isEmpty {
                Text("Confirmed trades will appear here without creating a second history source.")
                    .foregroundStyle(AppTheme.secondaryText)
            }

            ForEach(journals) { journal in
                Button {
                    journalNotes = journal.notes ?? ""
                    selectedJournal = journal
                } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        journalSummary(journal)
                        if let notes = journal.notes, !notes.isEmpty {
                            Text(notes)
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                                .lineLimit(3)
                        }
                        Text("Review journal")
                            .font(.caption.bold())
                            .foregroundStyle(AppTheme.softGold)
                    }
                    .padding()
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func journalEditor(
        _ journal: TradeJournalResponse
    ) -> some View {
        NavigationStack {
            Form {
                Section("Confirmed trade") {
                    LabeledContent("Symbol", value: journal.symbol ?? "--")
                    LabeledContent("Broker", value: journal.broker ?? "--")
                    if let pnl = journal.netPnl {
                        LabeledContent("Net P/L", value: formatMoney(pnl))
                    }
                }

                Section("Your notes") {
                    TextEditor(text: $journalNotes)
                        .frame(minHeight: 150)
                }
            }
            .navigationTitle("Trade Journal")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        selectedJournal = nil
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSavingJournal ? "Saving…" : "Save") {
                        Task {
                            await saveJournal(journal)
                        }
                    }
                    .disabled(isSavingJournal)
                }
            }
        }
    }

    @MainActor
    private func saveJournal(
        _ journal: TradeJournalResponse
    ) async {
        isSavingJournal = true
        defer { isSavingJournal = false }

        do {
            let updated = try await APIService.shared
                .updateTradeJournal(
                    id: journal.id,
                    notes: journalNotes.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ),
                    accessToken: accessToken
                )

            if let index = journals.firstIndex(where: {
                $0.id == updated.id
            }) {
                journals[index] = updated
            }
            selectedJournal = nil
            journalError = nil
        } catch {
            journalError = error.localizedDescription
        }
    }

    private func errorCard(_ message:String)->some View{
        VStack(alignment:.leading,spacing:8){
            Text("Workspace Error")
                .font(.headline.bold())
                .foregroundStyle(AppTheme.softGold)

            Text(message)
                .foregroundStyle(AppTheme.secondaryText)
        }
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius:18))
    }

    private func formatPrice(_ value:Double?)->String{
        return MarketNumberFormat.price(value)
    }

    private func formatPercent(_ value:Double?)->String{
        guard let value else { return "--" }
        return String(format:"%.1f%%",value)
    }

    private func formatMoney(_ value:Double?)->String{
        guard let value else { return "--" }
        return String(format:"%@%.2f", value >= 0 ? "+$" : "-$", abs(value))
    }
}

private struct KrakenHoldingSheet: View {
    @Environment(\.dismiss) private var dismiss
    let trade: LoggedTradeResponse

    let account: KrakenConnectionSummary?

    var body: some View {
        NavigationStack {
            Form {
                Section("Retained holding evidence") {
                    NormalizedPositionCard(position: trade)
                }

                if let account {
                    Section("Account orders and protection") {
                        KrakenOrderReadbackView(account: account).id(account.connectionId)
                    }
                    Section("Close managed position") {
                        Text("Only the journal-owned lot can be sold. Existing investments are excluded. A reserved lot cannot be sold while its stop is working.")
                        if let pair = trade.providerPair, !pair.isEmpty {
                            KrakenMinimumView(account: account, pair: pair, side: "sell",
                                              stop: "", quantity: "", limit: "")
                        } else {
                            Text("Exact Kraken pair unavailable. Select the matching pair in Kraken Trader.")
                        }
                    }
                } else {
                    Text("Observation only. No matching active account binding.")
                }
            }
            .navigationTitle("Kraken holding")
            .appInlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

}

/// Immutable account route from the room. A different route owns a different VM.
struct BrokerRoomWorkspaceDestination: View {
    let accessToken: String
    let route: BrokerRoomWorkspaceRoute
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @Environment(\.scenePhase) private var phase
    @State private var context: BrokerInstrumentContext?
    @State private var message = "Validating selected account and instrument…"
    var body: some View {
        Group {
            if let context, session.capabilityProfile?.canOpenBoundBrokerWorkspace == true {
                TradingWorkspaceView(accessToken: accessToken, symbol: context.canonicalSymbol,
                    broker: route.provider, accountKey: route.accountID.uuidString,
                    instrumentContext: context, roomRoute: route)
                    .id("\(session.sessionGeneration)|\(route)")
            } else { Text(message).padding() }
        }
        .task(id: "\(session.sessionGeneration)|\(phase)|\(route)") {
            context = nil
            guard phase == .active, session.capabilityProfile?.canOpenBoundBrokerWorkspace == true else { return }
            let generation = session.sessionGeneration
            do {
                let accounts = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: accessToken, force: true, includeInactive: true)
                guard let account = accounts.first(where: { $0.id == route.accountID }),
                      account.userId == route.owner, account.brokerConnectionId == route.connectionID,
                      account.accountId == route.nativeAccountID,
                      APIRefreshKey.ownerScope(accessToken: account.userId) == APIRefreshKey.ownerScope(accessToken: accessToken),
                      BrokerRoomContextPolicy.eligible(owner: account.userId, expectedOwner: route.owner,
                        provider: account.broker, expectedProvider: route.provider, active: account.isActive,
                        status: account.accountStatus, participation: account.participationState) else { throw CancellationError() }
                var symbol: String?
                switch BrokerRoomContextPolicy.provider(route.provider) {
                case "kraken":
                    let result = try await APIService.shared.fetchKrakenInstruments(accessToken: accessToken)
                    if result.success { symbol = result.instruments.first { $0.providerSymbol == route.instrumentID }?.canonicalSymbol }
                case "aqua":
                    let result = try await APIService.shared.fetchMatchTraderInstruments(accountId: account.accountId, accessToken: accessToken, canonicalAccountID: account.id, connectionID: account.brokerConnectionId)
                    if result.success != false && result.accountId == account.accountId {
                        symbol = result.instruments?.first { $0.symbol == route.instrumentID }?.symbol
                    }
                default:
                    // Use retained exact-account instrument evidence; never reinterpret a native identifier.
                    let positions = try await AppRefreshCoordinator.shared.openTrades(accessToken: accessToken, force: false)
                    symbol = positions.first { $0.canonicalAccountId?.lowercased() == route.accountID.uuidString.lowercased()
                        && ($0.providerSymbol ?? $0.symbol) == route.instrumentID }?.symbol
                }
                guard let symbol, !Task.isCancelled, session.isCurrentSession(generation) else { throw CancellationError() }
                context = BrokerInstrumentContext(provider: route.provider, connectionID: route.connectionID,
                    providerPair: route.instrumentID, canonicalSymbol: symbol, canonicalAsset: nil,
                    displayName: symbol, accountID: route.accountID.uuidString)
            } catch {
                guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
                message = "Selected account or instrument is unavailable. Return to the broker room and choose again."
            }
        }
    }
}

private struct KrakenOrderReadbackView: View {
    let account: KrakenConnectionSummary
    @State private var pendingAction: KrakenOrderReadback.Record?
    @State private var reducedQuantity = ""
    @State private var actionIsCancel = true
    @State private var reportGeneration: UInt64?
    @State private var report: KrakenOrderReadback?
    @State private var failure: String?
    @State private var loading = false

    var body: some View {
        VStack(alignment: .leading) {
            Button(loading ? "Checking Kraken…" : "Check account orders and fills") {
                Task { await load() }
            }.disabled(loading)
            if let failure { Text(failure).foregroundStyle(.orange) }
            if let report {
                Text("\(account.connectionName) · \(report.received_at)")
                if let error = report.reconciliation_error { Text(error).foregroundStyle(.orange) }
                if let f = report.performance {
                    Text("Baseline \(f.baseline) \(f.currency) · Realized \(f.realized_net) · \(f.stopped ? "STOP" : "±10% review")")
                    Text("Protection \(f.protection ?? "no managed lot recorded")")
                }
                ForEach(["working", "closed", "fills"], id: \.self) { section in
                    let rows = report.records.filter { $0.section == section }
                    let status = report.sections[section] ?? "UNKNOWN"
                    DisclosureGroup(section.capitalized + " · " + (status == "RETURNED" ? String(rows.count) : status.replacingOccurrences(of: "_", with: " "))) {
                        ForEach(rows, id: \.reference) { row in
                            VStack(alignment: .leading) {
                                Text("\(row.symbol) · \(row.side) · \(row.order_type) · \(row.status)")
                                Text("Filled \(row.filled ?? "unknown") of \(row.quantity ?? "unknown") · fee \(row.fee ?? "unknown")")
                                Text("Price \(row.price ?? "unknown") · …\(row.reference.suffix(8))")
                                if row.section == "working" {
                                    if let blocker = row.management_blocker {
                                        Text(reason(blocker)).foregroundStyle(.orange)
                                    } else if row.intent_id != nil && row.version != nil {
                                        HStack {
                                            Button("Amend quantity down") {
                                                reducedQuantity = ""
                                                actionIsCancel = false
                                                pendingAction = row
                                            }
                                            Button("Cancel entry") {
                                                actionIsCancel = true
                                                pendingAction = row
                                            }
                                        }.disabled(loading)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }.font(.caption).privacySensitive()
        .alert(actionIsCancel ? "Cancel this live entry?" : "Reduce this live entry?",
               isPresented: Binding(get: { pendingAction != nil }, set: { if !$0 { pendingAction = nil } }),
               presenting: pendingAction) { order in
            if !actionIsCancel { TextField("New total quantity, including fills", text: $reducedQuantity) }
            Button(actionIsCancel ? "Confirm live cancellation" : "Confirm live reduction", role: .destructive) {
                let newTotal = actionIsCancel ? nil : reducedQuantity
                Task { await manage(order, newTotal: newTotal) }
            }
            Button("Keep order", role: .cancel) {}
        } message: { row in
            Text("\(account.connectionName) · …\(account.connectionId.suffix(6)) · \(row.symbol) · order …\(row.reference.suffix(8)) · \(row.filled ?? "?") of \(row.quantity ?? "?") filled. Existing fills remain open.")
        }
    }

    private func reason(_ code: String) -> String {
        switch code {
        case "MANUAL_DISPATCH_DISABLED": return "Manual order changes are off on this server."
        case "KEY_PERMISSION_MISSING": return "The Kraken key lacks order-management permission."
        case "MANUAL_AUTHORIZATION_REQUIRED": return "Manual trading access required."
        case "NO_MATCHING_APPROVED_ENTRY": return "No matching approved working entry. This order is observation only."
        default: return "Order changes unavailable."
        }
    }

    @MainActor private func manage(_ row: KrakenOrderReadback.Record, newTotal: String?) async {
        guard !loading, let generation = reportGeneration,
              AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
        loading = true
        report = nil
        defer { loading = false }
        do {
            let accepted = try await APIService.shared.manageKrakenEntry(account, row: row, newTotal: newTotal, generation: generation)
            failure = accepted ? "Broker acknowledgment received. Refresh orders and fills to verify." : "Unconfirmed. Check orders and fills before any further action."
        } catch {
            failure = "Change not confirmed. Reconcile orders and fills. Do not resubmit."
        }
    }

    @MainActor private func load() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        failure = nil
        report = nil
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        do {
            reportGeneration = generation
            report = try await APIService.shared.readKrakenOrders(account, generation: generation)
        } catch {
            let e = error as NSError
            switch (e.domain, e.code) {
            case ("APIService", 404): failure = "Order readback route or account binding unavailable."
            case ("APIService", 403), ("APIService", 401): failure = "ChaseINGreen access denied. Check your session."
            case ("APIService", 409): failure = "Account changed during verification."
            case ("APIService", 502): failure = "Kraken rejected the read or returned an invalid response."
            default: failure = "Order readback unavailable. Order status unknown."
            }
        }
    }
}

private struct KrakenMinimumView: View {
    let account: KrakenConnectionSummary
    let pair, side, stop, quantity, limit: String
    @State private var proposal: KrakenMinimumTicket?
    @State private var generation: UInt64?
    @State private var message: String?
    @State private var confirming = false
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading) {
            Text("Leave the limit empty to use the current ask for buys or bid for sells. Review does not submit an order.")
            Button(quantity.isEmpty ? (side == "buy" ? "Calculate minimum protected buy" : "Review full managed close") : "Review exact Kraken limit order") {
                Task { await prepare() }
            }.disabled(busy || (side == "buy" && stop.isEmpty))
            if let p = proposal {
                let t = p.ticket
                Text("\(account.connectionName) · \(t.scope) · \(t.pair)")
                Text("Bid \(t.bid) / Ask \(t.ask) · \(t.received)")
                Text("Free \(t.available) \(side == "buy" ? t.quote : t.base) · Fee estimate \(t.fee) \(t.quote)")
                Text("Fill or kill · \(t.side) \(t.quantity) at \(t.price) · Expires \(p.expires)")
                if let loss = t.planned_loss {
                    Text("Cost \(t.required ?? "unknown") · Stop \(t.stop ?? "unknown") · Exit fee \(t.exit_fee ?? "unknown")")
                    Text("Planned loss \(loss) \(t.quote). Gaps or slippage can increase loss.")
                }
                if p.manual_enabled {
                    Button("Review real \(side)") { confirming = true }
                        .disabled(busy)
                        .alert("Submit real Kraken \(side)?", isPresented: $confirming) {
                            Button("Cancel", role: .cancel) {}
                            Button("Confirm real \(side)", role: .destructive) { Task { await submit(p) } }
                        } message: {
                            Text("\(account.connectionName) · \(t.scope)\n\(t.quantity) \(t.pair) at \(t.price) FOK\nStop \(t.stop ?? "exit") · Fee \(t.fee) \(t.quote)\nPlanned loss \(t.planned_loss ?? "closing only"). Fill and protection require independent readback.")
                        }
                } else { Text("Manual dispatch disabled by server").foregroundStyle(.orange) }
            }
            if let message { Text(message).foregroundStyle(.orange) }
        }.font(.caption)
    }

    @MainActor private func prepare() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        proposal = nil
        message = nil
        let g = AuthSessionCoordinator.shared.sessionGeneration
        do {
            let p = try await APIService.shared.krakenMinimum(account, pair: pair, side: side,
                stop: side == "buy" ? stop : nil, quantity: quantity, limit: limit, generation: g)
            guard AuthSessionCoordinator.shared.isCurrentSession(g) else { return }
            generation = g
            proposal = p
        } catch { message = error.localizedDescription }
    }

    @MainActor private func submit(_ p: KrakenMinimumTicket) async {
        guard !busy, proposal?.intent == p.intent, let generation,
              AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
        proposal = nil
        busy = true
        defer { busy = false }
        do {
            let state = try await APIService.shared.confirmKrakenMinimum(p, generation: generation)
            message = "\(state). Check orders and fills. Protection unverified. Do not resubmit."
        } catch { message = "Outcome unconfirmed. Check orders and fills. Do not resubmit." }
    }
}
