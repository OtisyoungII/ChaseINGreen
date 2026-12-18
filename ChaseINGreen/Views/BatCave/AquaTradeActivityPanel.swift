//
//  AquaTradeActivityPanel.swift
//  ChaseINGreen
//
//  Broker-confirmed Aqua Funding account and position workspace.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct AquaTradeActivityPanel: View {
    @Environment(\.scenePhase) private var scenePhase
    let connection: MatchTraderConnectionFeatures?
    let accountRosterResponse: MatchTraderPositionsResponse?
    let positionsResponse: MatchTraderPositionsResponse?
    let brokerAccounts: [BrokerAccountResponse]
    let selectedAccountID: String?
    let selectedMarketSymbol: String
    let positionSize: PositionSizeBlock?
    let focusedPositionID: String?
    let isLoading: Bool
    let errorMessage: String?
    let protectionMessage: String?
    let accessToken: String
    let onRefresh: () async -> Void
    let onLivePositionRefresh: () async -> Void
    let onClearBackendTrades: () async throws -> BackendTradeClearResponse
    let onMarketSymbolSelected: (String) -> Void
    let onInstrumentsChanged: ([MatchTraderInstrument]) -> Void
    let onAccountSelected: (String?) -> Void
    let onPositionSelected: (String, String, String?, String) -> Void

    @State private var selectedPosition: MatchTraderLivePosition?
    @State private var aquaInstruments: [MatchTraderInstrument] = []
    @State private var selectedInstrumentSymbol = ""
    @State private var isLoadingInstruments = false
    @State private var instrumentError: String?
    @State private var latestInstrumentRequestID = UUID()
    @State private var showingMarketEntry = false
    // Live trading controls must be visible without discovering a
    // collapsed disclosure card first.
    @State private var isExpanded = true
    @State private var showResetConfirmation = false
    @State private var isResetting = false
    @State private var resetMessage: String?
    @State private var resetError: String?

    private var connectedAccounts: [MatchTraderConnectedAccount] {
        connection?.accounts ?? []
    }

    private var positionAccounts: [MatchTraderPositionAccount] {
        positionsResponse?.accounts ?? []
    }

    private var rosterAccounts: [MatchTraderPositionAccount] {
        accountRosterResponse?.accounts ?? []
    }

    private var activeBrokerAccountIdentifiers: Set<String> {
        Set(
            brokerAccounts
                .filter {
                    $0.normalizedParticipationState == "active"
                        && $0.isActive
                        && !isTerminalAccountStatus($0.accountStatus)
                }
                .flatMap {
                    [$0.accountId, $0.accountNumber, $0.accountName]
                }
                .compactMap { $0 }
                .map(normalizedAccountIdentifier)
        )
    }

    private var tradableAccountIds: Set<String> {
        Set(
            connectedAccounts.compactMap { account -> String? in
                let positionAccount = matchingRosterAccount(account)

                let explicitlyActive = !connectedAccountIdentifiers(account)
                    .isDisjoint(with: activeBrokerAccountIdentifiers)

                // Health contains the complete discovered Match-Trader
                // session, not the user's live working set. If the roster is
                // temporarily unavailable, only persisted ACTIVE accounts may
                // fall back to health identity; never expose all discovered
                // accounts as "tradable."
                guard let positionAccount else {
                    guard explicitlyActive,
                          account.authenticatedForTrading != false,
                          account.systemActive != false else {
                        return nil
                    }
                    return accountIdentifier(account)
                }

                // `available` is the backend's current live-account check.
                // Do not let stale system metadata from an older Aqua roster
                // permanently hide an account that is trading successfully.
                return (positionAccount.participationState ?? "active") == "active"
                    && positionAccount.available == true
                    && !isTerminalAccountStatus(
                        positionAccount.accountStatus
                    )
                    ? accountIdentifier(account)
                    : nil
            }
        )
    }

    private var tradableConnectedAccounts: [MatchTraderConnectedAccount] {
        connectedAccounts.filter { account in
            guard let accountId = accountIdentifier(account) else {
                return false
            }

            return tradableAccountIds.contains(accountId)
        }
    }

    private var displayedAccounts: [MatchTraderConnectedAccount] {
        tradableConnectedAccounts
    }

    private var effectiveSelectedAccountId: String? {
        if let selectedAccountID,
           tradableAccountIds.contains(selectedAccountID) {
            return selectedAccountID
        }

        return nil
    }

    private var selectedPositionAccount: MatchTraderPositionAccount? {
        guard let effectiveSelectedAccountId else {
            return nil
        }

        let live = positionAccounts.first {
            positionAccountIdentifiers($0).contains(
                normalizedAccountIdentifier(
                    effectiveSelectedAccountId
                )
            )
        }
        if live?.available == true {
            return live
        }
        // A timeout/rejection is not a broker-confirmed flat snapshot. Keep
        // the last roster positions visible as stale/retryable evidence.
        return rosterAccounts.first {
            positionAccountIdentifiers($0).contains(
                normalizedAccountIdentifier(effectiveSelectedAccountId)
            )
        } ?? live
    }

    private var selectedPositions: [MatchTraderLivePosition] {
        selectedPositionAccount?.positions ?? []
    }

    private var allTradablePositions: [MatchTraderLivePosition] {
        portfolioAccounts
            .filter {
                $0.available == true
                    && $0.systemActive != false
                    && ($0.participationState ?? "active") == "active"
                    && !isTerminalAccountStatus(
                        $0.accountStatus
                    )
            }
            .flatMap {
                $0.positions ?? []
            }
    }

    private var allTradableTargets: [AquaPositionTarget] {
        var seen = Set<String>()
        return portfolioAccounts
            .filter {
                $0.available == true
                    && $0.systemActive != false
                    && ($0.participationState ?? "active") == "active"
                    && !isTerminalAccountStatus($0.accountStatus)
            }
            .flatMap { account in
                (account.positions ?? []).compactMap { position in
                    guard let resolvedAccountId = position.accountId
                        ?? account.accountId
                        ?? account.tradingAccountId,
                          !resolvedAccountId.isEmpty else { return nil }
                    let target = AquaPositionTarget(
                        position: position,
                        accountId: resolvedAccountId,
                        connectionId: connection?.connectionId
                    )
                    guard seen.insert(target.id).inserted else {
                        return nil
                    }
                    return target
                }
            }
    }

    /// Portfolio state comes from the full ACTIVE roster. The focused account
    /// response may replace only its own roster snapshot; it can never replace
    /// the other accounts in the portfolio.
    private var portfolioAccounts: [MatchTraderPositionAccount] {
        guard let selected = positionAccounts.first,
              selected.available == true else {
            return rosterAccounts
        }
        let selectedIdentifiers = positionAccountIdentifiers(selected)
        var merged = rosterAccounts.filter {
            selectedIdentifiers.isDisjoint(
                with: positionAccountIdentifiers($0)
            )
        }
        merged.append(selected)
        return merged
    }

    private var effectiveInstrument: MatchTraderInstrument? {
        aquaInstruments.first {
            $0.symbol.caseInsensitiveCompare(
                selectedInstrumentSymbol
            ) == .orderedSame
        }
        ?? aquaInstruments.first {
            $0.symbol.caseInsensitiveCompare(
                selectedMarketSymbol
            ) == .orderedSame
        }
        ?? aquaInstruments.first
    }

    private var instrumentLoadKey: String {
        "\(isExpanded)-\(effectiveSelectedAccountId ?? "none")"
    }

    private var focusedPositionLoadKey: String {
        let positionIds = positionAccounts
            .flatMap { $0.positions ?? [] }
            .map(\.id)
            .sorted()
            .joined(separator: ",")

        return "\(focusedPositionID ?? "none")|\(positionIds)"
    }

    private var selectedPositionUpdateKey: String {
        guard let positionId = selectedPosition?.positionId,
              let live = allTradablePositions.first(where: {
                  $0.positionId == positionId
              }) else {
            return "none"
        }

        return [
            positionId,
            String(live.currentPrice ?? 0),
            String(live.profit ?? live.netProfit ?? 0),
            String(live.stopLoss ?? 0),
            String(live.takeProfit ?? 0),
            String(live.volume ?? 0)
        ].joined(separator: "|")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            if isExpanded {
                if let protectionMessage {
                    statusBanner(
                        protectionMessage,
                        color: .green,
                        systemImage: "checkmark.shield.fill"
                    )
                }

                if connection == nil {
                    emptyState(
                        title: "Connect Aqua Funding",
                        message: "Once connected, this area will show only broker-confirmed Aqua accounts and live positions."
                    )
                } else {
                    accountScopePicker

                    if displayedAccounts.isEmpty {
                        emptyState(
                            title: "No Active Aqua Accounts",
                            message: "Choose accounts in Account Command Center to include them in current Aqua trading. Discovered, ignored, and historical accounts stay outside the live portfolio."
                        )
                    } else {
                        accountPicker
                        portfolioSummary
                    }

                    marketEntrySection

                    if isLoading {
                        ProgressView("Loading live Aqua activity...")
                            .frame(maxWidth: .infinity, minHeight: 100)
                    } else if let errorMessage {
                        aquaErrorCard(errorMessage)
                    } else if positionsResponse?.success == false {
                        aquaErrorCard(
                            positionsResponse?.summary
                                ?? positionsResponse?.headline
                                ?? "Aqua live trading access is unavailable."
                        )
                    } else if effectiveSelectedAccountId == nil {
                        emptyState(
                            title: "Select an Aqua Account",
                            message: "Choose any Active Aqua account above to load its broker-confirmed positions and instruments."
                        )
                    } else if selectedPositions.isEmpty {
                        emptyState(
                            title: "No Open Aqua Positions",
                            message: "This selected account currently has no broker-confirmed open positions. Stored manual trades are not mixed into this list."
                        )
                    } else {
                        positionSummary

                        ForEach(selectedPositions) { position in
                            positionRow(position)
                        }
                    }
                }

                cleanStartSection

                if let resetMessage {
                    statusBanner(
                        resetMessage,
                        color: .green,
                        systemImage: "checkmark.circle.fill"
                    )
                }

                if let resetError {
                    statusBanner(
                        resetError,
                        color: .red,
                        systemImage: "exclamationmark.triangle.fill"
                    )
                }
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(AppTheme.softGold.opacity(0.25), lineWidth: 1)
        }
        .task(id: instrumentLoadKey) {
            guard isExpanded else {
                return
            }

            await loadEffectiveInstruments()
        }
        .task(id: focusedPositionLoadKey) {
            openFocusedPositionIfAvailable()
        }
        .task(id: "\(selectedPosition?.positionId ?? "none"):\(String(describing: scenePhase))") {
            guard selectedPosition != nil, scenePhase == .active else {
                return
            }

            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                guard !Task.isCancelled,
                      selectedPosition != nil,
                      scenePhase == .active else {
                    return
                }
                await onLivePositionRefresh()
            }
        }
        .onChange(of: selectedPositionUpdateKey) {
            refreshSelectedPositionSnapshot()
        }
        .sheet(item: $selectedPosition) { position in
            AquaPositionManagementSheet(
                position: position,
                matchingTargets: allTradableTargets.filter {
                    $0.accountId == (position.accountId ?? effectiveSelectedAccountId) && AquaProtectionBatchPolicy.isSameBrokerSymbol(
                        $0.position.symbol,
                        as: position.symbol
                    )
                },
                portfolioTargets: allTradableTargets.filter { $0.accountId == (position.accountId ?? effectiveSelectedAccountId) },
                accountId: position.accountId
                    ?? effectiveSelectedAccountId
                    ?? "",
                accountTitle: accountTitle(
                    accountId: position.accountId
                        ?? effectiveSelectedAccountId
                ),
                instrument: aquaInstruments.first {
                    $0.symbol.caseInsensitiveCompare(
                        position.symbol
                    ) == .orderedSame
                },
                sessionOpen: sessionOpen(for: position.symbol),
                accessToken: accessToken
            ) {
                await onRefresh()
            }
        }
        .sheet(isPresented: $showingMarketEntry) {
            if let accountId = effectiveSelectedAccountId {
                if let effectiveInstrument {
                    AquaMarketEntrySheet(
                        accountId: accountId,
                        accountTitle: accountTitle(
                            accountId: accountId
                        ),
                        instrument: effectiveInstrument,
                        balanceHealth: selectedPositionAccount?.balanceHealth,
                        analysisPositionSize: positionSize,
                        accessToken: accessToken
                    ) {
                        await onRefresh()
                    }
                }
            }
        }
        .confirmationDialog(
            "Clear the entire stored trade database?",
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button(
                "Clear Backend Trade Records",
                role: .destructive
            ) {
                Task {
                    await clearBackendTrades()
                }
            }

            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                "This administrator action permanently removes every stored ChaseInGreen trade for every user, including records stuck as active, plus their linked trade journals. Live Aqua positions are separate and remain available from the broker."
            )
        }
    }

    private func openFocusedPositionIfAvailable() {
        guard let focusedPositionID,
              !focusedPositionID.isEmpty else {
            return
        }

        guard let match = positionAccounts
            .flatMap({ $0.positions ?? [] })
            .first(where: {
                $0.positionId == focusedPositionID
            }) else {
            return
        }

        if let accountId = match.accountId {
            onAccountSelected(accountId)
        }
        selectedPosition = match
    }

    private func refreshSelectedPositionSnapshot() {
        guard let positionId = selectedPosition?.positionId,
              let live = allTradablePositions.first(where: {
                  $0.positionId == positionId
              }) else {
            return
        }

        selectedPosition = live
    }

    private var header: some View {
        Button {
            let expanding = !isExpanded

            withAnimation(.easeInOut(duration: 0.2)) {
                isExpanded.toggle()
            }

            if expanding {
                Task {
                    await onRefresh()
                }
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                headerText

                Spacer(minLength: 12)

                if !tradableAccountIds.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        Text(
                            "\(tradableAccountIds.count) active "
                            + (
                                tradableAccountIds.count == 1
                                    ? "account"
                                    : "accounts"
                            )
                        )
                        .lineLimit(1)

                        Label(
                            "\(tradableAccountIds.count)",
                            systemImage: "checkmark.circle.fill"
                        )
                        .lineLimit(1)
                    }
                    .font(.caption.bold())
                    .foregroundStyle(.green)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.green.opacity(0.10))
                    .clipShape(Capsule())
                    .fixedSize(horizontal: true, vertical: false)
                }

                Image(
                    systemName: isExpanded
                        ? "chevron.up.circle.fill"
                        : "chevron.down.circle.fill"
                )
                .foregroundStyle(AppTheme.softGold)
            }
        }
        .buttonStyle(.plain)
    }

    private var headerText: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(
                "Aqua Trader",
                systemImage: "wave.3.right.circle.fill"
            )
            .font(.title3.bold())
            .foregroundStyle(AppTheme.softGold)

            Text(
                isExpanded
                    ? "Broker-confirmed accounts and positions only. Select a position to manage it."
                    : "Open the dedicated Aqua trader. Connected accounts stay out of the normal workspace."
            )
            .font(.caption)
            .foregroundStyle(AppTheme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
        .layoutPriority(1)
    }

    private var refreshButton: some View {
        Button {
            Task {
                await refreshAquaAccountRoster()
            }
        } label: {
            Label("Refresh Aqua", systemImage: "arrow.clockwise")
                .font(.caption.bold())
        }
        .buttonStyle(.borderedProminent)
        .tint(isLoading ? Color.gray : AppTheme.softGold)
        .foregroundStyle(
            isLoading
                ? AppTheme.secondaryText
                : AppTheme.deepBlack
        )
        .disabled(isLoading)
    }

    @MainActor
    private func refreshAquaAccountRoster() async {
        instrumentError = nil

        do {
            let response = try await APIService.shared
                .discoverMatchTraderAccounts(
                    connectionId: connection?.connectionId,
                    accessToken: accessToken
                )

            guard response.success != false else {
                throw AquaActivityError.operationFailed(
                    response.summary
                        ?? response.headline
                        ?? "Aqua account discovery was not accepted."
                )
            }
        } catch {
            instrumentError = error.localizedDescription
        }

        await onRefresh()
    }

    private var accountScopePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label(
                    "\(tradableConnectedAccounts.count) Active",
                    systemImage: "checkmark.shield.fill"
                )
                .font(.caption.bold())
                .foregroundStyle(.green)

                Spacer()

                refreshButton
            }

            Text(
                "Only accounts you marked Active appear here. Flat Active accounts remain selectable; Available and Ignored accounts stay in Account Command Center."
            )
            .font(.caption2)
            .foregroundStyle(AppTheme.secondaryText)
        }
    }

    private var accountPicker: some View {
        ScrollViewReader { reader in
            HStack(spacing: 8) {
                Button {
                    moveAccountSelection(by: -1, reader: reader)
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.softGold)
                .foregroundStyle(AppTheme.deepBlack)

                ScrollView(.horizontal, showsIndicators: true) {
                    HStack(spacing: 10) {
                        ForEach(displayedAccounts) { account in
                            let accountId = accountIdentifier(account)

                            Button {
                                selectAccount(accountId)
                            } label: {
                                accountTile(
                                    account,
                                    isSelected: accountId
                                        == effectiveSelectedAccountId
                                )
                            }
                            .buttonStyle(.plain)
                            .id(accountId)
                        }
                    }
                    .padding(.vertical, 2)
                }

                Button {
                    moveAccountSelection(by: 1, reader: reader)
                } label: {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.softGold)
                .foregroundStyle(AppTheme.deepBlack)
            }
        }
    }

    private var marketEntrySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isLoadingInstruments {
                ProgressView("Loading this account's Aqua instruments...")
                    .font(.caption)
            } else if let instrumentError {
                Text(instrumentError)
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else if aquaInstruments.isEmpty {
                Text(
                    "Aqua did not return any tradable instruments for this account."
                )
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)
            } else if let effectiveInstrument {
                LabeledContent(
                    "Selected Instrument",
                    value: instrumentLabel(effectiveInstrument)
                )
                .font(.caption)

                LabeledContent(
                    "Market Session",
                    value: effectiveInstrument.sessionOpen.map {
                        $0 ? "Open" : "Market Closed"
                    } ?? "Unknown"
                )
                .font(.caption)
                .foregroundStyle(
                    effectiveInstrument.sessionOpen == false
                        ? Color.orange
                        : AppTheme.primaryText
                )
            }

            Button {
                showingMarketEntry = true
            } label: {
                HStack {
                    Label(
                        "New \(effectiveInstrument?.symbol.uppercased() ?? "Aqua") Market Trade",
                        systemImage: "plus.circle.fill"
                    )
                    .font(.caption.bold())

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                }
                .foregroundStyle(AppTheme.deepBlack)
                .padding(12)
                .background(AppTheme.softGold)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .disabled(
                effectiveSelectedAccountId == nil
                    || effectiveInstrument == nil
                    || effectiveInstrument?.sessionOpen == false
                    || isLoadingInstruments
                    || selectedPositionAccount?.available == false
                    || isLoading
            )

            Text(
                "Only instruments returned by this selected Aqua account are shown. Aqua executes immediately at the broker's current market price and still requires final BUY or SELL confirmation."
            )
            .font(.caption2)
            .foregroundStyle(AppTheme.secondaryText)
        }
    }

    private var portfolioSummary: some View {
        let totalPnl = allTradablePositions
            .compactMap { $0.netProfit ?? $0.profit }
            .reduce(0, +)

        return VStack(alignment: .leading, spacing: 8) {
            Text("Aqua Portfolio Now")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.softGold)

            HStack(spacing: 10) {
                summaryMetric(
                    "Accounts",
                    "\(tradableConnectedAccounts.count)"
                )
                summaryMetric(
                    "Open",
                    "\(allTradablePositions.count)"
                )
                summaryMetric(
                    "Broker P/L",
                    currency(totalPnl)
                )
            }

            Text(
                "Combined visibility only. Trade sizing, drawdown, and execution remain scoped to the selected account."
            )
            .font(.caption2)
            .foregroundStyle(AppTheme.secondaryText)
        }
        .padding(12)
        .background(Color.secondary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    @MainActor
    private func loadEffectiveInstruments() async {
        guard let accountId = effectiveSelectedAccountId else {
            latestInstrumentRequestID = UUID()
            aquaInstruments = []
            selectedInstrumentSymbol = ""
            isLoadingInstruments = false
            return
        }

        let requestID = UUID()
        let startedAt = Date()
        latestInstrumentRequestID = requestID
        isLoadingInstruments = true
        instrumentError = nil
        debugInstrumentActivity(
            "start scope=instruments account=\(accountId)"
        )

        do {
            let response = try await APIService.shared
                .fetchMatchTraderInstruments(
                    accountId: accountId,
                    accessToken: accessToken
                )

            guard latestInstrumentRequestID == requestID,
                  effectiveSelectedAccountId == accountId else {
                return
            }

            guard response.success == true else {
                throw AquaActivityError.operationFailed(
                    response.summary
                        ?? response.headline
                        ?? "Aqua instruments are unavailable."
                )
            }

            aquaInstruments = (response.instruments ?? [])
                .filter {
                    $0.tradable != false
                        && !$0.symbol.isEmpty
                }
                .sorted {
                    $0.symbol.localizedStandardCompare(
                        $1.symbol
                    ) == .orderedAscending
                }

            onInstrumentsChanged(aquaInstruments)

            let nextSymbol: String

            if let current = aquaInstruments.first(where: {
                $0.symbol.caseInsensitiveCompare(
                    selectedMarketSymbol
                ) == .orderedSame
            }) {
                nextSymbol = current.symbol
            } else {
                nextSymbol = (
                    aquaInstruments.first?.symbol
                    ?? ""
                )
            }

            selectedInstrumentSymbol = nextSymbol

            // Account execution capability and the global analysis ticker are
            // intentionally independent. Loading an Aqua catalog must never
            // replace the market the trader chose to analyze.
            isLoadingInstruments = false
            debugInstrumentActivity(
                "complete scope=instruments account=\(accountId) elapsed=\(elapsedSeconds(since: startedAt)) count=\(aquaInstruments.count)"
            )
        } catch {
            guard latestInstrumentRequestID == requestID,
                  effectiveSelectedAccountId == accountId else {
                return
            }

            aquaInstruments = []
            onInstrumentsChanged([])
            selectedInstrumentSymbol = ""
            instrumentError = error.localizedDescription
            isLoadingInstruments = false
            let nsError = error as NSError
            debugInstrumentActivity(
                "\(nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorTimedOut ? "timeout" : "failure") scope=instruments account=\(accountId) elapsed=\(elapsedSeconds(since: startedAt)) error=\(nsError.domain)#\(nsError.code)"
            )
        }
    }

    private func elapsedSeconds(since start: Date) -> String {
        String(format: "%.2fs", Date().timeIntervalSince(start))
    }

    private func debugInstrumentActivity(_ message: String) {
#if DEBUG
        print("[AquaActivity] \(message)")
#endif
    }

    private func selectAccount(_ accountId: String?) {
        guard let accountId,
              tradableAccountIds.contains(accountId) else {
            latestInstrumentRequestID = UUID()
            aquaInstruments = []
            onInstrumentsChanged([])
            onAccountSelected(nil)
            return
        }

        latestInstrumentRequestID = UUID()
        aquaInstruments = []
        onInstrumentsChanged([])

        onAccountSelected(
            effectiveSelectedAccountId == accountId
                ? nil
                : accountId
        )
    }

    private func sessionOpen(for symbol: String) -> Bool? {
        aquaInstruments.first {
            $0.symbol.caseInsensitiveCompare(symbol) == .orderedSame
        }?.sessionOpen
    }

    private func moveAccountSelection(
        by offset: Int,
        reader: ScrollViewProxy
    ) {
        guard !displayedAccounts.isEmpty else {
            return
        }

        let identifiers = displayedAccounts.compactMap(accountIdentifier)
        guard !identifiers.isEmpty else {
            return
        }

        guard let selectedAccountId = effectiveSelectedAccountId,
              let currentIndex = identifiers.firstIndex(
                  of: selectedAccountId
              ) else {
            let firstAccountId = identifiers[0]
            selectAccount(firstAccountId)
            withAnimation {
                reader.scrollTo(firstAccountId, anchor: .center)
            }
            return
        }

        let nextIndex = min(
            max(currentIndex + offset, 0),
            identifiers.count - 1
        )
        let nextAccountId = identifiers[nextIndex]

        selectAccount(nextAccountId)
        withAnimation {
            reader.scrollTo(nextAccountId, anchor: .center)
        }
    }

    private func instrumentLabel(
        _ instrument: MatchTraderInstrument
    ) -> String {
        let display = instrument.displayName?
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        guard let display,
              !display.isEmpty,
              display.caseInsensitiveCompare(
                instrument.symbol
              ) != .orderedSame else {
            return instrument.symbol.uppercased()
        }

        return "\(instrument.symbol.uppercased()) — \(display)"
    }

    private func accountTile(
        _ account: MatchTraderConnectedAccount,
        isSelected: Bool
    ) -> some View {
        let positionAccount = matchingPositionAccount(
            account
        ) ?? matchingRosterAccount(account)
        let positionCount = positionAccount?.effectivePositionCount ?? 0
        let knownPositions = positionAccount?.positions ?? []
        let balanceHealth = positionAccount?.balanceHealth

        return VStack(alignment: .leading, spacing: 5) {
            Text(richAccountTitle(account))
                .font(.caption.bold())
                .foregroundStyle(AppTheme.primaryText)

            Text("Login \(account.tradingAccountId ?? "—")")
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)

            if let offerName = account.offerName,
               !offerName.isEmpty {
                Text(offerName)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
                    .lineLimit(1)
            }

            let accountContext = [
                account.accountType,
                account.group,
                account.leverage.map {
                    "1:\($0.formatted(.number.precision(.fractionLength(0))))"
                }
            ]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " • ")

            if !accountContext.isEmpty {
                Text(accountContext)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
                    .lineLimit(1)
            }

            if let balance = balanceHealth?.balance {
                Text("Balance \(currency(balance))")
                    .font(.caption2.bold())
                    .foregroundStyle(AppTheme.primaryText)
            } else if let initialDeposit = account.initialDeposit {
                Text("Starting \(currency(initialDeposit))")
                    .font(.caption2.bold())
                    .foregroundStyle(AppTheme.primaryText)
            }

            if let equity = balanceHealth?.equity {
                Text("Equity \(currency(equity))")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
            }

            if positionAccount?.available == false {
                Label(
                    "Trading access unavailable",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.caption2.bold())
                .foregroundStyle(.orange)
            } else {
                Label(
                    "\(positionCount) open",
                    systemImage: positionCount > 0
                        ? "chart.line.uptrend.xyaxis"
                        : "checkmark.circle"
                )
                .font(.caption2.bold())
                .foregroundStyle(positionCount > 0 ? .orange : .green)
            }

            ForEach(
                Array(knownPositions.prefix(2).enumerated()),
                id: \.offset
            ) { _, position in
                Text(
                    "\(position.symbol.uppercased()) "
                        + "\((position.officialSide ?? position.side ?? "—").uppercased())"
                )
                .font(.caption2.bold())
                .foregroundStyle(AppTheme.secondaryText)
                .lineLimit(1)
            }

            if knownPositions.count > 2 {
                Text("+\(knownPositions.count - 2) more")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.mutedText)
            }
        }
        .padding(12)
        .frame(width: 190, alignment: .leading)
        .background(
            isSelected
                ? AppTheme.softGold.opacity(0.14)
                : Color.secondary.opacity(0.06)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(
                    isSelected
                        ? AppTheme.softGold.opacity(0.55)
                        : Color.clear,
                    lineWidth: 1
                )
        }
    }

    private var positionSummary: some View {
        HStack(spacing: 10) {
            summaryMetric(
                "Open",
                "\(selectedPositions.count)"
            )
            summaryMetric(
                "Net P/L",
                currency(
                    selectedPositions
                        .compactMap { $0.netProfit ?? $0.profit }
                        .reduce(0, +)
                )
            )
            summaryMetric(
                "Volume",
                selectedPositions
                    .compactMap(\.volume)
                    .reduce(0, +)
                    .formatted(
                        .number.precision(.fractionLength(2))
                    )
            )
        }
    }

    private func positionRow(
        _ position: MatchTraderLivePosition
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(position.symbol.uppercased())
                    .font(.headline.bold())
                    .foregroundStyle(AppTheme.primaryText)

                Text((position.side ?? "—").uppercased())
                    .font(.caption.bold())
                    .foregroundStyle(
                        position.side?.lowercased() == "long"
                            ? .green
                            : .red
                    )

                Spacer()

                Text(
                    currency(
                        position.netProfit
                            ?? position.profit
                            ?? 0
                    )
                )
                .font(.headline.bold())
                .foregroundStyle(
                    (position.netProfit ?? position.profit ?? 0) >= 0
                        ? .green
                        : .red
                )
            }

            LazyVGrid(
                columns: [
                    GridItem(.adaptive(minimum: 95), spacing: 10)
                ],
                spacing: 8
            ) {
                positionMetric("Volume", number(position.volume))
                positionMetric("Open", price(position.openPrice))
                positionMetric("Current", price(position.currentPrice))
                positionMetric("Stop", price(position.stopLoss))
                positionMetric("Target", price(position.takeProfit))
            }

            Text("Position \(position.positionId ?? "—")")
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
                .lineLimit(1)

            Button {
                openPositionManager(position)
            } label: {
                Label(
                    "Manage Live Trade",
                    systemImage: "slider.horizontal.3"
                )
                .font(.caption.bold())
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(AppTheme.softGold.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
        }
        .padding()
        .background(Color.secondary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture {
            openPositionManager(position)
        }
        .accessibilityAction(named: "Manage Live Trade") {
            openPositionManager(position)
        }
    }

    private func isTerminalAccountStatus(
        _ value: String?
    ) -> Bool {
        guard let value else {
            return false
        }

        let normalized = value
            .lowercased()
            .replacingOccurrences(of: "-", with: "_")
            .replacingOccurrences(of: " ", with: "_")

        return [
            "archived",
            "blocked",
            "breached",
            "closed",
            "disabled",
            "failed",
            "inactive",
            "passed",
            "payment_requested",
            "terminated",
            "violated",
        ].contains(normalized)
    }

    private func openPositionManager(
        _ position: MatchTraderLivePosition
    ) {
            // Position payloads can identify the account by UUID while the
            // workspace/sizing routes use the trading login. Propagate the
            // canonical connected-account identifier to the parent so the
            // next Trader OS request stays scoped to the same Aqua account.
            let accountId = positionSelectionAccountId(position)

            onPositionSelected(
                position.symbol,
                accountId,
                position.side,
                position.id
            )
            selectedPosition = position
    }

    private var cleanStartSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()

            Text("System Clean Start")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.primaryText)

            Text(
                "Empty the backend logged-trades table for every user so all ChaseInGreen dashboards show zero stored trades. Live Aqua positions come from the broker and remain separate."
            )
            .font(.caption2)
            .foregroundStyle(AppTheme.secondaryText)

            Button(role: .destructive) {
                showResetConfirmation = true
            } label: {
                Label(
                    isResetting
                        ? "Clearing Backend Trades..."
                        : "Clear All Backend Trades",
                    systemImage: "trash"
                )
                .font(.caption.bold())
                .frame(maxWidth: .infinity)
                .padding(11)
                .background(Color.red.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .disabled(isResetting)
        }
    }

    @MainActor
    private func clearBackendTrades() async {
        isResetting = true
        resetMessage = nil
        resetError = nil

        defer {
            isResetting = false
        }

        do {
            let response = try await onClearBackendTrades()

            guard response.success != false else {
                throw AquaActivityError.operationFailed(
                    response.summary
                        ?? response.headline
                        ?? "Backend trade cleanup failed."
                )
            }

            resetMessage = response.summary
                ?? "Stored test trades were removed."

            await onRefresh()
        } catch {
            resetError = error.localizedDescription
        }
    }

    private func accountIdentifier(
        _ account: MatchTraderConnectedAccount
    ) -> String? {
        account.tradingAccountId
            ?? account.accountUUID
            ?? account.accountName
    }

    private func connectedAccountIdentifiers(
        _ account: MatchTraderConnectedAccount
    ) -> Set<String> {
        Set(
            [
                account.tradingAccountId,
                account.accountUUID,
                account.accountName
            ]
            .compactMap { value in
                value.map(normalizedAccountIdentifier)
            }
            .filter { !$0.isEmpty }
        )
    }

    private func positionAccountIdentifiers(
        _ account: MatchTraderPositionAccount
    ) -> Set<String> {
        Set(
            [
                account.accountId,
                account.tradingAccountId,
                account.accountUUID,
                account.accountName
            ]
            .compactMap { value in
                value.map(normalizedAccountIdentifier)
            }
            .filter { !$0.isEmpty }
        )
    }

    private func matchingPositionAccount(
        _ account: MatchTraderConnectedAccount
    ) -> MatchTraderPositionAccount? {
        let identifiers = connectedAccountIdentifiers(
            account
        )

        return positionAccounts.first { positionAccount in
            !identifiers.isDisjoint(
                with: positionAccountIdentifiers(
                    positionAccount
                )
            )
        }
    }

    private func matchingRosterAccount(
        _ account: MatchTraderConnectedAccount
    ) -> MatchTraderPositionAccount? {
        let identifiers = connectedAccountIdentifiers(account)

        return rosterAccounts.first { rosterAccount in
            !identifiers.isDisjoint(
                with: positionAccountIdentifiers(rosterAccount)
            )
        }
    }

    private func normalizedAccountIdentifier(
        _ value: String
    ) -> String {
        value.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        .lowercased()
    }

    private func connectedAccount(
        accountId: String?
    ) -> MatchTraderConnectedAccount? {
        guard let accountId else {
            return nil
        }

        return connectedAccounts.first {
            accountIdentifier($0) == accountId
        }
    }

    private func positionSelectionAccountId(
        _ position: MatchTraderLivePosition
    ) -> String {
        let raw = position.accountId
            ?? effectiveSelectedAccountId
            ?? ""

        guard !raw.isEmpty else {
            return ""
        }

        let normalized = normalizedAccountIdentifier(raw)

        if let match = connectedAccounts.first(where: {
            connectedAccountIdentifiers($0).contains(normalized)
        }), let canonical = accountIdentifier(match) {
            return canonical
        }

        return raw
    }

    private func richAccountTitle(
        _ account: MatchTraderConnectedAccount
    ) -> String {
        let fallbackAccount = brokerAccounts.first { brokerAccount in
            let accountId = accountIdentifier(account)

            return brokerAccount.accountId == accountId
                || brokerAccount.accountNumber == accountId
        }

        let size = compactAccountSize(
            account.initialDeposit
                ?? fallbackAccount?.startingBalance
                ?? fallbackAccount?.balance
        )
        let stage = accountStage(account)

        let richTitle = [size, "Aqua", stage]
            .compactMap { $0 }
            .joined(separator: " • ")

        if richTitle != "Aqua" {
            return richTitle
        }

        return account.accountName
            ?? account.offerName
            ?? "Aqua Account"
    }

    private func accountTitle(
        accountId: String?
    ) -> String {
        guard let account = connectedAccount(accountId: accountId) else {
            return accountId.map { "Aqua • \($0)" }
                ?? "Aqua Account"
        }

        return richAccountTitle(account)
    }

    private func compactAccountSize(
        _ value: Double?
    ) -> String? {
        guard let value, value > 0 else {
            return nil
        }

        if value >= 1_000_000 {
            return "$" + (value / 1_000_000).formatted(
                .number.precision(.fractionLength(0...1))
            ) + "M"
        }

        if value >= 1_000 {
            return "$" + (value / 1_000).formatted(
                .number.precision(.fractionLength(0...1))
            ) + "K"
        }

        return value.formatted(.currency(code: "USD"))
    }

    private func accountStage(
        _ account: MatchTraderConnectedAccount
    ) -> String? {
        let context = [
            account.offerName,
            account.offerDescription,
            account.accountType
        ]
        .compactMap { $0 }
        .joined(separator: " ")
        .lowercased()

        if context.contains("funded") {
            return "Funded"
        }

        if context.contains("evaluation")
            || context.contains("challenge") {
            return "Evaluation"
        }

        if account.systemDemo == true
            || account.offerDemo == true {
            return "Demo"
        }

        if context.contains("real")
            || context.contains("live") {
            return "Live"
        }

        return nil
    }

    private func aquaErrorCard(
        _ rawMessage: String
    ) -> some View {
        let authenticationError = rawMessage.contains("401")
            || rawMessage.lowercased().contains("authentication")

        return VStack(alignment: .leading, spacing: 7) {
            Label(
                authenticationError
                    ? "Aqua Trading Session Needs Reconnect"
                    : "Aqua Activity Unavailable",
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(.caption.bold())
            .foregroundStyle(.orange)

            Text(
                authenticationError
                    ? "The app connection exists, but Aqua rejected the saved trading credential. Reconnect Aqua, then refresh this panel."
                    : rawMessage
            )
            .font(.caption2)
            .foregroundStyle(AppTheme.secondaryText)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func emptyState(
        title: String,
        message: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(AppTheme.softGold)

            Text(message)
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func summaryMetric(
        _ title: String,
        _ value: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
            Text(value)
                .font(.caption.bold())
                .foregroundStyle(AppTheme.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func positionMetric(
        _ title: String,
        _ value: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
            Text(value)
                .font(.caption.bold())
                .foregroundStyle(AppTheme.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func statusBanner(
        _ message: String,
        color: Color,
        systemImage: String
    ) -> some View {
        Label(message, systemImage: systemImage)
            .font(.caption)
            .foregroundStyle(color)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func currency(_ value: Double) -> String {
        value.formatted(
            .currency(code: "USD")
                .precision(.fractionLength(2))
        )
    }

    private func price(_ value: Double?) -> String {
        guard let value else {
            return "—"
        }
        return value.formatted(
            .number.precision(.fractionLength(2...5))
        )
    }

    private func number(_ value: Double?) -> String {
        guard let value else {
            return "—"
        }
        return value.formatted(
            .number.precision(.fractionLength(0...4))
        )
    }
}

struct AquaMarketEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var numericInputFocused: Bool
    @State private var verifiedTicketInstrument: MatchTraderInstrument?
    @State private var ticketQuote: MatchTraderLiveQuoteResponse?
    @State private var ticketQuoteReceivedAt: Date?
    @State private var ticketCandles: [MarketCandle] = []
    @State private var ticketChartError: String?
    @State private var ticketRefresh = UUID()
    @State private var ticketChartLoading = false
    @State private var ticketQuoteLoading = false
    @State private var ticketTimeframe = "15m"
    @State private var loadedTicketTimeframe: String?
    @State private var ticketMarketMessage: String?

    let accountId: String
    let accountTitle: String
    let instrument: MatchTraderInstrument
    let balanceHealth: MatchTraderBalanceHealthFeatures?
    let analysisPositionSize: PositionSizeBlock?
    let accessToken: String
    let onComplete: () async -> Void

    var officialScope: OfficialManualTicketScope? = nil
    var initialManualValues: [String: String] = [:]
    @State private var initializedManualTicket = false
    @State private var sizingMode = "FIXED"
    @State private var sizingAmount = ""
    @State private var sizingMessage: String?
    @ObservedObject private var manualSession = AuthSessionCoordinator.shared
    @Environment(\.scenePhase) private var manualScenePhase
    @State private var selectedTicketFollowers = Set<UUID>()
    @State private var officialOrderType = "MARKET"
    @State private var activationText = ""
    @State private var pendingID = ""
    @State private var confirmationPriceMove = "0"
    @State private var confirmationMaximumLoss = ""
    @State private var confirmationMaximumMargin = ""
    @State private var officialPreview: OfficialManualTicketPreview?
    @State private var frozenOrder: OfficialManualOrderIntent?
    @State private var unresolvedOrders: [OfficialManualOrderIntent] = []
    @State private var attemptedOrderIDs = Set<String>()
    @State private var recoveryChecked = false
    @State private var ticketTask: Task<Void, Never>?
    @State private var ticketGeneration = UUID()
    @State private var side = "BUY"
    @State private var volumeText = ""
    @State private var stopLossText = ""
    @State private var takeProfitText = ""
    @State private var trailingDistanceText = "0"
    @State private var accountPositionSize: PositionSizeBlock?
    @State private var preTradeContext: PreTradeContextResponse?
    @State private var isLoadingRisk = true
    @State private var isWorking = false
    @State private var showingConfirmation = false
    @State private var errorMessage: String?
    @State private var entryCompleted = false

    private var ticketInstrument: MatchTraderInstrument { verifiedTicketInstrument ?? instrument }

    private var effectivePositionSize: PositionSizeBlock? {
        accountPositionSize ?? analysisPositionSize
    }

    private var symbol: String {
        instrument.symbol.uppercased()
    }

    private var volume: Double? {
        Double(volumeText)
    }

    private var isTradingBlocked: Bool {
        balanceHealth?.tradingAllowed == false
            || effectivePositionSize?.tradeAllowed == false
    }

    private var canReview: Bool {
        guard let volume, volume > 0 else {
            return false
        }

        return effectivePositionSize != nil
            && !isLoadingRisk
            && !isTradingBlocked
            && !isWorking
            && !entryCompleted
    }

    var body: some View {
        if let scope = officialScope {
            officialTicket(scope)
        } else {
            legacyTicket
        }
    }

    private func officialTicket(_ scope: OfficialManualTicketScope) -> some View {
        NavigationStack {
            Form {
                ticketMarket(scope)
                Section("Aqua manual order ticket") {
                    LabeledContent("Account", value: accountTitle == accountId ? accountId : "\(accountTitle) · \(accountId)")
                    LabeledContent("Instrument", value: symbol)
                    DisclosureGroup("Administrative details") { Text("Canonical \(scope.accountID) · Connection \(scope.connectionID)").font(.caption) }
                    HStack {
                        Button("BUY", systemImage: side == "BUY" ? "checkmark.circle.fill" : "circle") { side = "BUY" }
                        Button("SELL", systemImage: side == "SELL" ? "checkmark.circle.fill" : "circle") { side = "SELL" }
                    }.buttonStyle(.borderedProminent).tint(side == "BUY" ? .green : .red)
                    Picker("Order type", selection: $officialOrderType) {
                        Text("Market").tag("MARKET"); Text("Pending limit").tag("LIMIT"); Text("Pending stop").tag("STOP")
                    }
                    HStack {
                        TextField("Quantity / volume", text: $volumeText).appDecimalKeyboard().focused($numericInputFocused)
                        if let step = ticketInstrument.volumeStep, step > 0 {
                            Button("−") { adjustTicketNumber($volumeText, by: -step) }.accessibilityLabel("Decrease quantity")
                            Button("+") { adjustTicketNumber($volumeText, by: step) }.accessibilityLabel("Increase quantity")
                        }
                    }.buttonStyle(.bordered)
                    if officialOrderType != "MARKET" {
                        TextField("Activation price", text: $activationText).appDecimalKeyboard().focused($numericInputFocused)
                        Button("Use current entry reference") { seedTicketActivation() }.buttonStyle(.bordered)
                        if !pendingID.isEmpty { Text("Amending selected pending order").font(.caption) }
                    }
                    if let minimum = ticketInstrument.minimumVolume, let step = ticketInstrument.volumeStep {
                        Text("Minimum \(minimum.formatted()) · increment \(step.formatted()) lots").font(.caption)
                    }
                    ticketProtection("Stop loss", value: $stopLossText, stop: true)
                    ticketProtection("Take profit", value: $takeProfitText, stop: false)
                }
                Section { Text("Manual order · this account only. Copy Trader is OFF.").font(.caption) }
                Section { DisclosureGroup("Advanced risk sizing") {
                    Picker("Sizing method", selection: $sizingMode) {
                        Text("Fixed quantity").tag("FIXED")
                        Text("Equity risk %").tag("EQUITY_RISK")
                        Text("Account-currency risk").tag("DOLLAR_RISK")
                    }
                    TextField(sizingMode == "FIXED" ? "Requested quantity" : sizingMode == "EQUITY_RISK" ? "Risk percentage" : "Risk amount in account currency", text: $sizingAmount)
                        .appDecimalKeyboard()
                    Button("Calculate Size") { calculateOfficialSize(scope) }
                        .buttonStyle(.bordered).disabled(isWorking || stopLossText.isEmpty || sizingAmount.isEmpty || !ManualPositionManagementPolicy.permits(manualSession.capabilityProfile))
                    if let sizingMessage { Text(sizingMessage).font(.caption) }
                    Text("Uses verified account equity, protection, contract rules and remaining capacity. Calculation does not authorize execution.").font(.caption)
                } }
                Section { DisclosureGroup("Confirmation tolerances") {
                    if officialOrderType == "MARKET" {
                        TextField("Allowed price movement", text: $confirmationPriceMove).appDecimalKeyboard().focused($numericInputFocused)
                        HStack {
                            Button("Exact") { confirmationPriceMove = "0" }
                            ForEach([0.01, 0.05, 0.1], id: \.self) { percent in
                                Button("\(percent.formatted())%") { selectTicketTolerance(percent) }
                            }
                        }.buttonStyle(.bordered)
                        if Double(confirmationPriceMove) == 0 {
                            Text("Exact-price mode: any price movement will stop submission and require a new review.").font(.caption).foregroundStyle(.orange)
                        }
                    }
                    TextField("Maximum modeled loss in account currency", text: $confirmationMaximumLoss).appDecimalKeyboard()
                    TextField("Maximum required margin in account currency", text: $confirmationMaximumMargin).appDecimalKeyboard()
                    Text("Zero requires an unchanged quote. Choose your acceptable movement before review. This is not a guaranteed fill price.").font(.caption)
                }
                }
                Section("Order recovery") {
                    ForEach(unresolvedOrders) { intent in
                        Text("\(intent.ticket.symbol) · \(intent.state) · \(intent.intent_id)")
                        Button("Check broker result — never resubmit") {
                            Task { await processOfficialOrder(intent, scope: scope, reconcileOnly: true) }
                        }.buttonStyle(.bordered).disabled(isWorking)
                    }
                    if !recoveryChecked { Text("Checking unresolved orders before any new submission.") }
                }
                Section("Order review") {
                    if stopLossText.isEmpty { Text("No stop selected. This order will not have broker-side stop protection.").foregroundStyle(.orange) }
                    Button("Review manual \(side) order") { endTicketEditing(); prepareOfficialReview(scope) }
                        .buttonStyle(.bordered)
                        .disabled(isWorking || !selectedTicketFollowers.isEmpty || !recoveryChecked || !unresolvedOrders.isEmpty || !ManualPositionManagementPolicy.permits(manualSession.capabilityProfile))
                    if isWorking { ProgressView() }
                    if let errorMessage { Text(errorMessage).foregroundStyle(.orange) }
                    if let p = officialPreview {
                        if p.execution_policy == "QUALIFIED_RISK" {
                            Text("STOP · Supervised preview only · \(p.observed_at)").foregroundStyle(.orange)
                            Text(p.blockers.joined(separator: " · "))
                        }
                        Text("\(p.side) \(p.quantity) \(p.symbol) · \(p.order_type)").font(.headline)
                        Text("Bid \(p.bid) · Ask \(p.ask) · Spread \(p.spread)")
                        Text("Entry basis \(p.entry_basis) · Stop distance \(p.stop_distance)")
                        if let risk = p.account_protection {
                            LabeledContent("Estimated risk", value: risk.modeled_loss ?? "Unavailable")
                            LabeledContent("Estimated margin", value: risk.required_margin ?? "Broker validates")
                            DisclosureGroup("Account risk details") {
                            Text("Account protection · \(risk.result)").font(.headline)
                            Text("Account currency: \(risk.currency ?? "Unavailable")").font(.caption)
                            LabeledContent("Combined modeled risk", value: risk.combined_risk ?? "Unavailable")
                            LabeledContent("Additional modeled risk", value: risk.modeled_loss ?? "Unavailable")
                            LabeledContent("Required margin", value: risk.required_margin ?? "Unavailable")
                            LabeledContent("Free margin", value: risk.free_margin ?? "Unavailable")
                            LabeledContent("Effective leverage", value: risk.effective_leverage ?? "Unavailable")
                            LabeledContent("Drawdown floor", value: risk.drawdown_floor ?? "Unavailable")
                            LabeledContent("Daily loss capacity", value: risk.daily_remaining_capacity ?? (risk.daily_rule == "NOT_APPLICABLE" ? "Not applicable" : "Unavailable"))
                            Text("Financial estimates appear only when qualified. Broker acceptance does not certify compliance with your challenge rules; unavailable estimates are not zero.").font(.caption)
                        }
                        }
                        Text("Order preview — not submitted").foregroundStyle(.orange)
                        if let intent = frozenOrder {
                            Text("Frozen \(intent.ticket.side) \(intent.ticket.quantity) \(intent.ticket.symbol) · account \(intent.native_account_id)")
                            Text("SL \(stopLossText.isEmpty ? "none" : stopLossText) · TP \(takeProfitText.isEmpty ? "none" : takeProfitText) · expires \(intent.expires_at)")
                            if let limits = intent.ticket.confirmation_limits {
                                LabeledContent("Pre-submission price range", value: "\(limits.minimum_price)–\(limits.maximum_price)")
                                LabeledContent("Maximum modeled loss", value: limits.maximum_loss ?? "Not calculated")
                                LabeledContent("Maximum combined risk", value: limits.maximum_combined_risk ?? "Not calculated")
                                LabeledContent("Maximum required margin", value: limits.maximum_margin ?? "Broker validates")
                                Text("Market execution can exceed the reviewed range. Broker results are independently checked; an unknown or out-of-bounds result is never automatically retried.").font(.caption)
                            }
                            if intent.ticket.order_type != "MARKET" {
                                LabeledContent("Activation price", value: activationText)
                                if !pendingID.isEmpty { LabeledContent("Amend pending order", value: pendingID) }
                            }
                            Button("Submit LIVE \(intent.ticket.side) · \(intent.ticket.quantity) \(intent.ticket.symbol) · \(intent.native_account_id)", role: .destructive) {
                                let generation = ticketGeneration
                                let sessionID = manualSession.sessionGeneration
                                Task { @MainActor in
                                    guard generation == ticketGeneration, manualSession.isCurrentSession(sessionID),
                                          frozenOrder?.id == intent.id, frozenOrder?.evidence_hash == intent.evidence_hash else { return }
                                    await processOfficialOrder(intent, scope: scope, reconcileOnly: false)
                                }
                            }
                                .buttonStyle(.borderedProminent)
                                .disabled(!intent.can_confirm || !selectedTicketFollowers.isEmpty || isWorking || attemptedOrderIDs.contains(intent.id) || !unresolvedOrders.isEmpty)
                            if !intent.can_confirm && p.blockers.isEmpty { Text("ChaseINGreen cannot submit this ticket. Review the account and current order status.").font(.caption) }
                        }
                        ForEach(p.warnings ?? [], id: \.self) { Text($0).font(.caption).foregroundStyle(.orange) }
                        ForEach(p.blockers, id: \.self) { Text($0).font(.caption) }
                        DisclosureGroup("Technical evidence") { Text("Evidence hash \(p.evidence_hash)").font(.caption2).textSelection(.enabled) }
                    }
                }
            }.navigationTitle("Manual order ticket").appInlineNavigationTitle()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                    ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { endTicketEditing() } }
                }
                .task(id: manualSession.sessionGeneration) {
                    if !initializedManualTicket {
                        initializedManualTicket = true
                        side = initialManualValues["side"] ?? "BUY"; volumeText = initialManualValues["quantity"] ?? instrument.minimumVolume.map { String($0) } ?? ""
                        stopLossText = initialManualValues["stop"] ?? ""; takeProfitText = initialManualValues["target"] ?? ""
                    }
                    await loadTicketSpecifications(scope)
                    await recoverOfficialOrders(scope)
                }
                .onChange(of: [side,volumeText,stopLossText,takeProfitText,officialOrderType,activationText,pendingID,sizingMode,sizingAmount,confirmationPriceMove,confirmationMaximumLoss,confirmationMaximumMargin]) { _, _ in
                    ticketGeneration = UUID(); ticketTask?.cancel(); isWorking = false; officialPreview = nil; frozenOrder = nil
                }
                .onChange(of: selectedTicketFollowers) { _, _ in ticketGeneration = UUID(); ticketTask?.cancel(); isWorking = false; officialPreview = nil; frozenOrder = nil }
                .onChange(of: manualSession.sessionGeneration) { _, _ in ticketGeneration = UUID(); ticketTask?.cancel(); officialPreview = nil; frozenOrder = nil; recoveryChecked = false; unresolvedOrders = []; isWorking = false }
                .onDisappear { ticketGeneration = UUID(); ticketTask?.cancel() }
        }
    }

    private func ticketMarket(_ scope: OfficialManualTicketScope) -> some View {
        Section("\(symbol) · broker market") {
            if let quote = ticketQuote {
                Text("Bid \(quote.bid.map { String($0) } ?? "—") · Ask \(quote.ask.map { String($0) } ?? "—")")
                if let bid = quote.bid, let ask = quote.ask { Text("Spread \(ask - bid)").font(.caption) }
                TimelineView(.periodic(from: .now, by: 1)) { clock in
                    let age = quote.providerTimestamp.map { clock.date.timeIntervalSince1970 - $0 / 1000 }
                    let current = quote.freshness == "fresh" && age.map { (0..<20).contains($0) } == true
                    Text("\(current ? "Current broker quote" : "Retained quote — refresh before using") · received \(ticketQuoteReceivedAt?.formatted(date: .omitted, time: .standard) ?? "—")").font(.caption)
                }
            }
            Picker("Timeframe", selection: $ticketTimeframe) {
                ForEach(["1m", "5m", "15m", "30m", "1h", "4h", "1d", "1w", "1mo"], id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.menu)
            if !ticketCandles.isEmpty {
                Text("Broker candles · \(loadedTicketTimeframe ?? "unknown timeframe")\(loadedTicketTimeframe == ticketTimeframe ? "" : " · retained while requested timeframe loads")").font(.caption)
                CandleChartView(candles: ticketCandles, currentPrice: ticketQuote?.price, showAILevels: false,
                    context: nil, chartHeight: 210, draftProtection: ticketDraftLevels)
            } else if ticketChartLoading { ProgressView("Loading broker candles") }
            if let ticketChartError { Text(ticketChartError).font(.caption).foregroundStyle(.orange) }
            if let ticketMarketMessage { Text(ticketMarketMessage).font(.caption).foregroundStyle(.orange) }
            Button("Refresh market") { ticketRefresh = UUID() }.buttonStyle(.bordered)
                .disabled(ticketChartLoading || ticketQuoteLoading)
        }
        .task(id: ticketRefresh) {
            ticketQuoteLoading = true
            defer { if !Task.isCancelled { ticketQuoteLoading = false } }
            await loadTicketQuote(scope)
        }
        .task(id: "\(ticketRefresh)|\(ticketTimeframe)|\(scope.accountID)|\(scope.connectionID)|\(symbol)") {
            ticketChartLoading = true
            ticketChartError = nil
            defer { if !Task.isCancelled { ticketChartLoading = false } }
            let timeframe = ticketTimeframe, generation = manualSession.sessionGeneration
            do {
                let candles = try await APIService.shared.fetchMarketCandles(for: symbol, timeframe: timeframe,
                    provider: "match_trader", accountId: scope.accountID.uuidString,
                    connectionID: scope.connectionID.uuidString, instrumentID: symbol, accessToken: accessToken)
                guard !Task.isCancelled, timeframe == ticketTimeframe, manualSession.isCurrentSession(generation) else { return }
                ticketCandles = candles
                loadedTicketTimeframe = timeframe
                ticketChartError = candles.isEmpty ? "No broker candles returned for this timeframe." : nil
            } catch {
                guard !Task.isCancelled, timeframe == ticketTimeframe, manualSession.isCurrentSession(generation) else { return }
                ticketCandles = []
                loadedTicketTimeframe = nil
                ticketChartError = "Chart unavailable: \(error.localizedDescription)"
            }
        }
    }

    private var ticketDraftLevels: [String: Double] {
        var result: [String: Double] = [:]
        if let stop = Double(stopLossText), stop.isFinite, stop > 0 { result["SL"] = stop }
        if let target = Double(takeProfitText), target.isFinite, target > 0 { result["TP"] = target }
        return result
    }

    private func selectTicketTolerance(_ percent: Double) {
        guard let quote = ticketQuote, quote.freshness == "fresh",
              let price = side == "BUY" ? quote.ask : quote.bid,
              price.isFinite, price > 0,
              let precision = ticketInstrument.pricePrecision, (0...8).contains(precision) else {
            ticketMarketMessage = "A current broker price and precision are required for a percentage tolerance."; return
        }
        confirmationPriceMove = String(format: "%.*f", locale: Locale(identifier: "en_US_POSIX"), precision, price * percent / 100)
    }

    private func endTicketEditing() {
        numericInputFocused = false
        AppKeyboard.dismiss()
    }

    private func adjustTicketNumber(_ field: Binding<String>, by increment: Double) {
        let next = (Double(field.wrappedValue) ?? 0) + increment
        guard next.isFinite, next > 0 else { return }
        field.wrappedValue = NSDecimalNumber(value: next).rounding(accordingToBehavior:
            NSDecimalNumberHandler(roundingMode: .plain, scale: 8, raiseOnExactness: false,
                raiseOnOverflow: false, raiseOnUnderflow: false, raiseOnDivideByZero: false)).stringValue
    }

    private func ticketProtection(_ title: String, value: Binding<String>, stop: Bool) -> some View {
        VStack(alignment: .leading) {
            HStack {
                TextField("\(title) · optional", text: value).appDecimalKeyboard().focused($numericInputFocused)
                if let precision = ticketInstrument.pricePrecision, (0...8).contains(precision) {
                    let tick = pow(10.0, -Double(precision))
                    Button("−") { adjustTicketNumber(value, by: -tick) }.buttonRepeatBehavior(.enabled).accessibilityLabel("Decrease \(title)")
                    Button("+") { adjustTicketNumber(value, by: tick) }.buttonRepeatBehavior(.enabled).accessibilityLabel("Increase \(title)")
                }
            }.buttonStyle(.bordered)
            HStack {
                Button("Set \(title) from market") { seedTicketProtection(value, stop: stop) }
                if !value.wrappedValue.isEmpty { Button("Remove") { value.wrappedValue = "" } }
            }.buttonStyle(.bordered)
        }
    }

    private func seedTicketProtection(_ field: Binding<String>, stop: Bool) {
        guard let quote = ticketQuote, quote.success == true,
              quote.freshness == "fresh", let timestamp = quote.providerTimestamp,
              timestamp.isFinite, (0..<20).contains(Date().timeIntervalSince1970 - timestamp / 1000),
              let precision = ticketInstrument.pricePrecision, (0...8).contains(precision),
              let price = stop ? (side == "BUY" ? quote.bid : quote.ask) : (side == "BUY" ? quote.ask : quote.bid),
              price.isFinite, price > 0 else {
            ticketMarketMessage = "A fresh broker quote and price precision are required to initialize protection."; return
        }
        let tick = pow(10.0, -Double(precision))
        let direction = (side == "BUY") == stop ? -1.0 : 1.0
        let priceString = String(format: "%.*f", locale: Locale(identifier: "en_US_POSIX"), precision, price + direction * tick)
        field.wrappedValue = priceString
        ticketMarketMessage = "Draft only: adjust this price. Broker stop-distance validation still applies; protection is not placed."
    }

    @MainActor private func loadTicketSpecifications(_ scope: OfficialManualTicketScope) async {
        guard ticketInstrument.minimumVolume == nil || ticketInstrument.volumeStep == nil || ticketInstrument.pricePrecision == nil else { return }
        let generation = manualSession.sessionGeneration
        do {
            let catalog = try await APIService.shared.fetchMatchTraderInstruments(accountId: accountId,
                accessToken: accessToken, canonicalAccountID: scope.accountID, connectionID: scope.connectionID.uuidString)
            guard !Task.isCancelled, manualSession.isCurrentSession(generation),
                  let exact = catalog.instruments?.first(where: { $0.symbol == symbol }) else { return }
            verifiedTicketInstrument = exact
            if volumeText.isEmpty, let minimum = exact.minimumVolume, minimum > 0 { volumeText = String(minimum) }
        } catch { ticketMarketMessage = "Instrument specifications unavailable: \(error.localizedDescription)" }
    }

    private func seedTicketActivation() {
        guard let quote = ticketQuote, quote.freshness == "fresh",
              let timestamp = quote.providerTimestamp,
              (0..<20).contains(Date().timeIntervalSince1970 - timestamp / 1000),
              let price = side == "BUY" ? quote.ask : quote.bid,
              let precision = ticketInstrument.pricePrecision, (0...8).contains(precision) else {
            ticketMarketMessage = "Refresh the broker quote before selecting an entry reference."; return
        }
        activationText = String(format: "%.*f", locale: Locale(identifier: "en_US_POSIX"), precision, price)
        ticketMarketMessage = "Reference only: choose a limit or stop price on the appropriate side of market before review."
    }

    @MainActor private func loadTicketQuote(_ scope: OfficialManualTicketScope) async {
        let generation = manualSession.sessionGeneration
        do {
            let quote = try await APIService.shared.fetchMatchTraderQuote(accountId: accountId, symbol: symbol,
                accessToken: accessToken, canonicalAccountID: scope.accountID, connectionID: scope.connectionID)
            guard !Task.isCancelled, manualSession.isCurrentSession(generation), quote.symbol == symbol,
                  quote.accountId == accountId else { return }
            ticketQuote = quote
            ticketQuoteReceivedAt = quote.observedAt.flatMap(AquaProtectionDraftPolicy.observationDate)
            ticketMarketMessage = quote.warning
        } catch { if !Task.isCancelled { ticketMarketMessage = "Broker quote unavailable: \(error.localizedDescription)" } }
    }

    // One admitted preparation supplies both the display preview and frozen review.
    // Confirmation still performs fresh independent broker reads; never submit here.
    private func prepareOfficialReview(_ scope: OfficialManualTicketScope) {
        guard !isWorking, selectedTicketFollowers.isEmpty, recoveryChecked, unresolvedOrders.isEmpty,
              ManualPositionManagementPolicy.permits(manualSession.capabilityProfile) else { return }
        guard let quantity = Double(volumeText), quantity.isFinite, quantity > 0 else {
            errorMessage = "Enter a positive quantity before review."; return
        }
        if officialOrderType != "MARKET", Double(activationText).map({ $0.isFinite && $0 > 0 }) != true {
            errorMessage = "Enter a pending activation price before review."; return
        }
        ticketTask?.cancel()
        officialPreview = nil; frozenOrder = nil; errorMessage = nil; isWorking = true
        let generation = ticketGeneration, sessionID = manualSession.sessionGeneration
        ticketTask = Task {
            defer { if generation == ticketGeneration { isWorking = false } }
            do {
                let intent = try await APIService.shared.prepareOfficialManualTicket(scope: scope,
                    symbol: symbol, side: side, quantity: volumeText, orderType: officialOrderType,
                    stop: stopLossText, target: takeProfitText.isEmpty ? nil : takeProfitText,
                    activation: officialOrderType == "MARKET" ? nil : activationText,
                    pendingID: officialOrderType == "MARKET" || pendingID.isEmpty ? nil : pendingID,
                    accessToken: accessToken,
                    priceMove: officialOrderType == "MARKET" ? confirmationPriceMove : "0",
                    maximumLoss: confirmationMaximumLoss.isEmpty ? nil : confirmationMaximumLoss,
                    maximumMargin: confirmationMaximumMargin.isEmpty ? nil : confirmationMaximumMargin,
                    waiting: { seconds in
                        await MainActor.run {
                            guard generation == ticketGeneration, manualSession.isCurrentSession(sessionID) else { return }
                            errorMessage = "Waiting for broker read capacity. Review resumes in \(Int(seconds))s; nothing submitted."
                        }
                    })
                guard !Task.isCancelled, generation == ticketGeneration, manualSession.isCurrentSession(sessionID),
                      UUID(uuidString: intent.account_id) == scope.accountID,
                      UUID(uuidString: intent.connection_id) == scope.connectionID,
                      intent.native_account_id == accountId else { return }
                errorMessage = nil
                officialPreview = intent.ticket
                frozenOrder = intent
            } catch {
                if !Task.isCancelled, generation == ticketGeneration {
                    errorMessage = "Order review blocked: \(error.localizedDescription). No order submitted."
                }
            }
        }
    }

    private func calculateOfficialSize(_ scope: OfficialManualTicketScope) {
        ticketTask?.cancel(); officialPreview = nil; frozenOrder = nil; sizingMessage = nil
        isWorking = true; errorMessage = nil
        let generation = ticketGeneration, session = manualSession.sessionGeneration
        ticketTask = Task { @MainActor in
            defer { if generation == ticketGeneration { isWorking = false } }
            do {
                let result = try await APIService.shared.calculateOfficialManualSize(scope: scope, symbol: symbol,
                    side: side, mode: sizingMode, amount: sizingAmount, orderType: officialOrderType,
                    stop: stopLossText, target: takeProfitText.isEmpty ? nil : takeProfitText,
                    activation: officialOrderType == "MARKET" ? nil : activationText,
                    pendingID: officialOrderType == "MARKET" || pendingID.isEmpty ? nil : pendingID, accessToken: accessToken)
                guard !Task.isCancelled, generation == ticketGeneration, manualSession.isCurrentSession(session),
                      result.account_id == scope.accountID, result.connection_id == scope.connectionID,
                      result.ticket.native_account_id == accountId, !result.execution_authorized else { return }
                volumeText = result.quantity
                sizingMessage = "Calculated quantity \(result.quantity) · modeled loss \(result.modeled_loss) · margin \(result.required_margin). Validate the current ticket before review."
            } catch {
                if !Task.isCancelled, generation == ticketGeneration {
                    errorMessage = "Size unavailable: current account risk, contract, currency and margin evidence must qualify. Nothing submitted."
                }
            }
        }
    }

    @MainActor private func recoverOfficialOrders(_ scope: OfficialManualTicketScope) async {
        let sessionID = manualSession.sessionGeneration
        guard ManualPositionManagementPolicy.permits(manualSession.capabilityProfile) else { return }
        do {
            let rows = try await APIService.shared.unresolvedOfficialOrders(scope: scope, accessToken: accessToken)
            guard manualSession.isCurrentSession(sessionID), rows.allSatisfy({ UUID(uuidString: $0.account_id) == scope.accountID && UUID(uuidString: $0.connection_id) == scope.connectionID }) else { return }
            unresolvedOrders = rows; recoveryChecked = true
        } catch { recoveryChecked = false; errorMessage = "Order recovery unavailable; new submission remains blocked." }
    }
    @MainActor private func processOfficialOrder(_ intent: OfficialManualOrderIntent, scope: OfficialManualTicketScope, reconcileOnly: Bool) async {
        guard ManualPositionManagementPolicy.permits(manualSession.capabilityProfile),
            UUID(uuidString: intent.account_id) == scope.accountID, UUID(uuidString: intent.connection_id) == scope.connectionID,
            !isWorking else { return }
        if !reconcileOnly {
            guard intent.native_account_id == accountId, intent.ticket.native_account_id == accountId,
                intent.ticket.symbol == symbol, intent.ticket.side == side, intent.ticket.order_type == officialOrderType,
                intent.state == "previewed", !intent.automatic_retry,
                selectedTicketFollowers.isEmpty, intent.can_confirm, recoveryChecked, unresolvedOrders.isEmpty, !attemptedOrderIDs.contains(intent.id),
                manualScenePhase == .active else {
                errorMessage = "Submission was not started. Return to the active ticket and resolve any pending order before confirming."
                return
            }
            guard AquaProtectionDraftPolicy.observationDate(intent.expires_at).map({ $0 > Date() }) == true else {
                frozenOrder = nil; officialPreview = nil
                errorMessage = "Review expired. Your inputs are preserved; review current prices again. Nothing was submitted."
                return
            }
            attemptedOrderIDs.insert(intent.id)
            unresolvedOrders = [intent] // Retain exact identity before network; never retry.
        }
        let sessionID = manualSession.sessionGeneration
        isWorking = true
        defer { isWorking = false }
        do {
            if reconcileOnly {
                var status = try await APIService.shared.officialOrderStatus(intent, scope: scope, accessToken: accessToken)
                if !status.submission_attempted, !status.safeToReviewNew,
                   let expiry = AquaProtectionDraftPolicy.observationDate(status.intent.expires_at) {
                    let delay = expiry.timeIntervalSinceNow + 1
                    if delay > 0, delay <= 22 {
                        errorMessage = "Checking the exact order's final submission status. Nothing will be resent."
                        try await Task.sleep(for: .seconds(delay))
                        status = try await APIService.shared.officialOrderStatus(intent, scope: scope, accessToken: accessToken)
                    }
                }
                guard manualSession.isCurrentSession(sessionID), status.intent.id == intent.id,
                      UUID(uuidString: status.intent.account_id) == scope.accountID,
                      UUID(uuidString: status.intent.connection_id) == scope.connectionID else { return }
                if !status.submission_attempted {
                    if status.safeToReviewNew {
                        unresolvedOrders.removeAll { $0.id == intent.id }
                        errorMessage = "Broker submission was not attempted. The confirmation window expired; your draft is preserved for a new review."
                    } else {
                        errorMessage = "No submission recorded yet. Confirmation window ends \(status.intent.expires_at); check again after it expires."
                    }
                    return
                }
            }
            let result = try await APIService.shared.confirmOfficialOrder(intent, scope: scope, accessToken: accessToken, reconcileOnly: reconcileOnly)
            guard manualSession.isCurrentSession(sessionID), result.intent_id == intent.id,
                UUID(uuidString: result.account_id) == scope.accountID, UUID(uuidString: result.connection_id) == scope.connectionID else { return }
            frozenOrder = nil; officialPreview = nil
            errorMessage = result.outcomeMessage
            if result.verified {
                let refreshMessage = await APIService.shared.refreshAfterVerifiedAquaAction(account: scope.accountID, accessToken: accessToken)
                guard manualSession.isCurrentSession(sessionID) else { return }
                if let refreshMessage { errorMessage = result.outcomeMessage + " " + refreshMessage }
            }
            await recoverOfficialOrders(scope)
        } catch {
            guard manualSession.isCurrentSession(sessionID) else { return }
            frozenOrder = nil
            let failure = error.localizedDescription
            do {
                let status = try await APIService.shared.officialOrderStatus(intent, scope: scope, accessToken: accessToken)
                guard manualSession.isCurrentSession(sessionID), status.intent.id == intent.id,
                      status.intent.account_id.lowercased() == scope.accountID.uuidString.lowercased(),
                      status.intent.connection_id.lowercased() == scope.connectionID.uuidString.lowercased() else { return }
                if status.safeToReviewNew {
                    unresolvedOrders.removeAll { $0.id == intent.id }
                    errorMessage = "\(failure). Server confirms this intent is safe to replace. Review again; nothing is automatically submitted."
                } else if !status.submission_attempted {
                    errorMessage = "\(failure). No submission is recorded yet. Check this exact intent after its confirmation window expires before reviewing again."
                } else {
                    errorMessage = "Submission recorded; broker result requires reconciliation. Nothing will be resent."
                }
            } catch {
                errorMessage = "Outcome unknown. Check broker result; do not submit again."
            }
        }
    }

    private var legacyTicket: some View {
        NavigationStack {
            Form {
                Section("Immediate Market Order") {
                    LabeledContent("Account", value: accountTitle)
                    LabeledContent("Instrument", value: symbol.uppercased())

                    if let minimumVolume = instrument.minimumVolume {
                        LabeledContent(
                            "Broker minimum",
                            value: format(minimumVolume)
                        )
                    }

                    if let maximumVolume = instrument.maximumVolume {
                        LabeledContent(
                            "Broker maximum",
                            value: format(maximumVolume)
                        )
                    }

                    if let volumeStep = instrument.volumeStep {
                        LabeledContent(
                            "Broker volume step",
                            value: format(volumeStep)
                        )
                    }

                    Picker("Side", selection: $side) {
                        Text("BUY").tag("BUY")
                        Text("SELL").tag("SELL")
                    }
                    .pickerStyle(.segmented)

                    Text(
                        "Aqua does not offer a future entry price here. This order executes immediately at the broker's available market price."
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)
                }

                Section("Account-Specific Risk Size") {
                    if isLoadingRisk {
                        ProgressView("Calculating from this Aqua account...")
                    } else if let size = effectivePositionSize {
                        if let recommended = size.recommendedSize {
                            LabeledContent(
                                "Recommended",
                                value: format(recommended)
                            )
                        }

                        if let maximum = size.maxSize {
                            LabeledContent(
                                "Maximum",
                                value: format(maximum)
                            )
                        }

                        if let dollarRisk = size.dollarRisk {
                            LabeledContent(
                                "Dollar Risk",
                                value: dollarRisk.formatted(
                                    .currency(code: "USD")
                                )
                            )
                        }

                        TextField("Volume", text: $volumeText)
                            .appTextField()

                        if let summary = size.summary {
                            Text(summary)
                                .font(.caption)
                                .foregroundStyle(AppTheme.secondaryText)
                        }

                        ForEach(size.warnings ?? [], id: \.self) { warning in
                            Label(
                                warning,
                                systemImage: "exclamationmark.triangle.fill"
                            )
                            .font(.caption)
                            .foregroundStyle(.orange)
                        }
                    } else {
                        Text("Risk sizing could not be loaded. This live order remains blocked until it is available.")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    if isTradingBlocked {
                        Label(
                            "Trading is blocked by the account or risk calculator.",
                            systemImage: "hand.raised.fill"
                        )
                        .font(.caption.bold())
                        .foregroundStyle(.red)
                    }
                }

                Section("Optional Protection") {
                    if let context = preTradeContext {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Trader OS Suggested Levels")
                                .font(.caption.bold())
                                .foregroundStyle(AppTheme.softGold)

                            HStack(spacing: 12) {
                                protectionLevel("S1", context.support1 ?? context.supportLevel)
                                protectionLevel("S2", context.support2)
                                protectionLevel("R1", context.resistance1 ?? context.resistanceLevel)
                                protectionLevel("R2", context.resistance2)
                            }

                            Button("Apply Suggested \(side) Protection") {
                                applySuggestedProtection()
                            }
                            .buttonStyle(.bordered)

                            Text(
                                "These levels are recommendations from the current broker-backed setup. Review and adjust them before submitting; they never place an order automatically."
                            )
                            .font(.caption2)
                            .foregroundStyle(AppTheme.secondaryText)
                        }
                    }

                    TextField("Stop Loss", text: $stopLossText)
                        .appTextField()
                    TextField("Take Profit", text: $takeProfitText)
                        .appTextField()
                    TextField(
                        "Trailing Distance (0 = off)",
                        text: $trailingDistanceText
                    )
                    .appTextField()
                }

                Section("Final Review") {
                    Text(
                        "Trader OS and WAIT READY are decision support only. They never submit this order. You choose the side, size, account, and final confirmation."
                    )
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)

                    Button("Review \(side) Market Order") {
                        reviewOrder()
                    }
                    .disabled(!canReview)
                }

                if let errorMessage {
                    Section(
                        entryCompleted
                            ? "Entry Opened — Protection Required"
                            : "Could Not Open Position"
                    ) {
                        Text(errorMessage)
                            .foregroundStyle(.red)

                        if entryCompleted {
                            Text(
                                "The market entry already exists. Close this sheet, refresh the account, and manage that position. Submitting again would create a duplicate trade."
                            )
                            .font(.caption.bold())
                            .foregroundStyle(.orange)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .foregroundStyle(.primary)
            .navigationTitle("New Aqua Trade")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .disabled(isWorking)
            .task {
                await loadAccountRiskSize()
                await loadProtectionContext()
            }
            .onChange(of: side) {
                applySuggestedProtection()
            }
            .confirmationDialog(
                "Submit \(side) market order?",
                isPresented: $showingConfirmation,
                titleVisibility: .visible
            ) {
                Button(
                    "Submit \(side) \(format(volume)) \(symbol.uppercased())",
                    role: side == "SELL" ? .destructive : nil
                ) {
                    Task {
                        await submitOrder()
                    }
                }

                Button("Cancel", role: .cancel) {}
            } message: {
                Text(
                    "Send an immediate \(side) order for \(format(volume)) \(symbol.uppercased()) to \(accountTitle)? The fill price can move before Aqua accepts it."
                )
            }
        }
    }

    @MainActor
    private func loadAccountRiskSize() async {
        isLoadingRisk = true
        errorMessage = nil

        defer {
            isLoadingRisk = false
        }

        do {
            let response = try await APIService.shared.fetchPositionSize(
                symbol: symbol,
                broker: "Aqua Funding",
                accountKey: accountId,
                accountBalance: balanceHealth?.balance,
                accountEquity: balanceHealth?.equity
                    ?? balanceHealth?.balance,
                buyingPower: balanceHealth?.buyingPower,
                bestProbability: nil, // Sizing confidence is not a market probability.
                riskScore: analysisPositionSize?.availableRiskScore,
                sizeProfile: analysisPositionSize?.sizeProfile,
                propFirm: true,
                accessToken: accessToken
            )

            accountPositionSize = response.positionSize

            if let recommended = response.positionSize?.recommendedSize,
               recommended > 0 {
                volumeText = format(recommended)
            }
        } catch {
            accountPositionSize = nil
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadProtectionContext() async {
        do {
            preTradeContext = try await APIService.shared
                .fetchPreTradeContext(
                    PreTradeContextRequest(
                        symbol: symbol,
                        direction: side == "BUY" ? "long" : "short",
                        broker: "Aqua Funding",
                        accountKey: accountId,
                        useMatchTraderQuote: true,
                        matchTraderAccountID: accountId,
                        includeMatchTraderTimeframes: true,
                        accountSize: balanceHealth?.equity
                            ?? balanceHealth?.balance,
                        plannedSize: volume
                    ),
                    accessToken: accessToken
                )

            applySuggestedProtection()
        } catch {
            preTradeContext = nil
        }
    }

    @MainActor
    private func applySuggestedProtection() {
        guard let context = preTradeContext else {
            return
        }

        let suggestedStop: Double?
        let suggestedTarget: Double?

        if side == "SELL" {
            suggestedStop = context.resistance1
                ?? context.resistanceLevel
                ?? context.resistance2
            suggestedTarget = context.support1
                ?? context.supportLevel
                ?? context.target1
        } else {
            suggestedStop = context.support1
                ?? context.supportLevel
                ?? context.support2
            suggestedTarget = context.resistance1
                ?? context.resistanceLevel
                ?? context.target1
        }

        if let suggestedStop {
            stopLossText = format(suggestedStop)
        }

        if let suggestedTarget {
            takeProfitText = format(suggestedTarget)
        }
    }

    private func protectionLevel(
        _ title: String,
        _ value: Double?
    ) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption2.bold())
                .foregroundStyle(AppTheme.secondaryText)
            Text(format(value))
                .font(.caption.bold())
                .foregroundStyle(AppTheme.primaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    @MainActor
    private func reviewOrder() {
        errorMessage = nil

        guard !entryCompleted else {
            errorMessage = (
                "This entry already opened. Do not submit it again; " +
                "manage the new live position instead."
            )
            return
        }

        guard let size = effectivePositionSize else {
            errorMessage = "Load the account-specific risk size before reviewing this order."
            return
        }

        guard let volume, volume > 0 else {
            errorMessage = "Enter a valid volume greater than zero."
            return
        }

        if let minimum = size.minSize,
           volume < minimum {
            errorMessage = "Volume is below the calculated minimum of \(format(minimum))."
            return
        }

        if let brokerMinimum = instrument.minimumVolume,
           volume < brokerMinimum {
            errorMessage = "Volume is below Aqua's minimum of \(format(brokerMinimum)) for \(symbol)."
            return
        }

        if let maximum = size.maxSize,
           volume > maximum {
            errorMessage = "Volume exceeds the calculated maximum of \(format(maximum))."
            return
        }

        if let brokerMaximum = instrument.maximumVolume,
           volume > brokerMaximum {
            errorMessage = "Volume exceeds Aqua's maximum of \(format(brokerMaximum)) for \(symbol)."
            return
        }

        guard !isTradingBlocked else {
            errorMessage = "The account or risk calculator currently blocks this trade."
            return
        }

        showingConfirmation = true
    }

    @MainActor
    private func submitOrder() async {
        guard let volume, volume > 0 else {
            errorMessage = "Enter a valid volume greater than zero."
            return
        }

        let trailingDistance = Double(trailingDistanceText) ?? 0

        guard trailingDistance >= 0 else {
            errorMessage = "Trailing distance cannot be negative."
            return
        }

        isWorking = true
        errorMessage = nil

        defer {
            isWorking = false
        }

        do {
            let requestedProtection = (
                Double(stopLossText) != nil
                    || Double(takeProfitText) != nil
                    || trailingDistance > 0
            )
            let response = try await APIService.shared
                .openMatchTraderMarketPosition(
                    MatchTraderMarketEntryRequest(
                        broker: "Aqua Funding",
                        accountId: accountId,
                        symbol: symbol.uppercased(),
                        side: side,
                        volume: volume,
                        stopLoss: Double(stopLossText),
                        takeProfit: Double(takeProfitText),
                        trailingDistance: trailingDistance,
                        userConfirmed: true
                    ),
                    accessToken: accessToken
                )

            guard response.success == true else {
                throw AquaActivityError.operationFailed(
                    response.message
                        ?? response.warnings
                        ?? "Aqua rejected the market order."
                )
            }


            if requestedProtection,
               response.protectionApplied != true {
                entryCompleted = true
                errorMessage = (
                    response.protectionMessage
                        ?? "ENTRY OPENED, but Aqua has not confirmed its protection. Do not submit again; manage the new live position."
                )
                await onComplete()
                return
            }

            await onComplete()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func format(_ value: Double?) -> String {
        guard let value else {
            return "—"
        }

        return value.formatted(
            .number.precision(.fractionLength(0...6))
        )
    }
}

private struct AquaPositionTarget: Identifiable {
    let position: MatchTraderLivePosition
    let accountId: String
    let connectionId: String?

    var id: String {
        AquaProtectionTargetIdentity(
            provider: position.provider ?? "match_trader",
            connectionID: connectionId,
            accountID: accountId,
            positionID: position.positionId ?? position.id
        ).canonicalKey
    }
}

private struct AquaProtectionOperationResult: Identifiable {
    let id = UUID()
    let provider: String
    let connectionId: String?
    let accountId: String
    let positionId: String
    let symbol: String
    let requestedStop: Double?
    let state: AquaProtectionResultState
    let detail: String

    init(
        target: AquaPositionTarget,
        requestedStop: Double?,
        state: AquaProtectionResultState,
        detail: String
    ) {
        provider = target.position.provider ?? "match_trader"
        connectionId = target.connectionId
        accountId = target.accountId
        positionId = target.position.positionId ?? target.position.id
        symbol = target.position.symbol
        self.requestedStop = requestedStop
        self.state = state
        self.detail = detail
    }

    static func failure(
        target: AquaPositionTarget,
        requestedStop: Double? = nil,
        detail: String
    ) -> AquaProtectionOperationResult {
        .init(
            target: target,
            requestedStop: requestedStop,
            state: .failed,
            detail: detail
        )
    }

    var headline: String {
        let marker = state == .protected
            ? "✓"
            : (state == .verificationPending ? "•" : "✗")
        let stop = requestedStop.map {
            " stop \($0.formatted(.number.grouping(.never).precision(.fractionLength(0...5))))"
        } ?? ""
        return "\(marker) \(symbol) • \(accountId) • \(positionId)\(stop)"
    }
}

private struct AquaPositionManagementSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var editorScenePhase
    @State private var reviewGeneration = 0
    @State private var managementCandles: [MarketCandle] = []
    @State private var managementTimeframe = "15m"
    @State private var loadedManagementTimeframe: String?
    @State private var managementChartError: String?

    let position: MatchTraderLivePosition
    let matchingTargets: [AquaPositionTarget]
    let portfolioTargets: [AquaPositionTarget]
    let accountId: String
    let accountTitle: String
    let instrument: MatchTraderInstrument?
    let sessionOpen: Bool?
    let accessToken: String
    let onComplete: () async -> Void

    var officialReview: ((ManualManagementAction, String?) async throws -> String)? = nil
    var officialStatus: String? = nil
    var officialFresh = false
    var officialCurrency: String? = nil
    var officialEquity: Double? = nil
    var officialRelatedReview: (([String], ManualManagementAction, String?) async throws -> String)? = nil
    var officialScope: OfficialManualTicketScope? = nil
    @State private var initialized = false
    @State private var exactCloseQuantity = ""
    @State private var stopLossText = ""
    @State private var takeProfitText = ""
    @State private var trailingDistanceText = ""
    @State private var applyStopLoss = false
    @State private var applyTakeProfit = false
    @State private var applyTrailingStop = false
    @State private var protectionScope: AquaProtectionScope = .position
    @State private var stopPercent = 1.0
    @State private var targetPercent = 2.0
    @State private var closePercent = 25
    @State private var pendingAction: AquaPositionAction?
    @State private var isWorking = false
    @State private var errorMessage: String?
    @State private var confirmationMessage: String?
    @State private var operationResults: [AquaProtectionOperationResult] = []
    @FocusState private var protectionFieldFocused: Bool

    private var partialCloseChoices: [PartialCloseChoice] {
        guard let totalVolume = position.volume,
              let minimumVolume = instrument?.minimumVolume,
              minimumVolume > 0,
              let volumeStep = instrument?.volumeStep,
              volumeStep > 0,
              totalVolume >= minimumVolume + volumeStep else {
            return []
        }

        var seenVolumes = Set<String>()

        return [25, 50, 75].compactMap { percent in
            guard let total = Decimal(string: String(totalVolume)),
                  let minimum = Decimal(string: String(minimumVolume)),
                  let step = Decimal(string: String(volumeStep)),
                  let quantity = ManualPartialCloseDraft.quantity(total: total, minimum: minimum, step: step, preset: percent) else { return nil }
            let closeVolume = NSDecimalNumber(decimal: quantity).doubleValue
            let remainingVolume = totalVolume - closeVolume
            let identity = String(
                format: "%.12f",
                closeVolume
            )

            guard closeVolume >= minimumVolume,
                  closeVolume < totalVolume,
                  remainingVolume >= minimumVolume,
                  seenVolumes.insert(identity).inserted else {
                return nil
            }

            return PartialCloseChoice(
                percent: percent,
                volume: closeVolume
            )
        }
    }

    private var partialCloseUnavailableMessage: String {
        guard let minimumVolume = instrument?.minimumVolume,
              let volumeStep = instrument?.volumeStep else {
            return (
                "Aqua did not provide this instrument's minimum " +
                "volume and step. Partial close is disabled safely; " +
                "use Full Close instead."
            )
        }

        return (
            "This position cannot leave Aqua's minimum " +
            "\(format(minimumVolume)) volume while using its " +
            "\(format(volumeStep)) step. Use Full Close instead."
        )
    }

    private var partialCloseStepMessage: String {
        guard let volumeStep = instrument?.volumeStep else {
            return "The exact broker-supported reduction will be submitted."
        }

        return (
            "Aqua reports a \(format(volumeStep)) volume step for " +
            "\(position.symbol). The volume shown is the exact " +
            "reduction that will be submitted."
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                if let scope = officialScope {
                    Section("\(position.symbol) chart · protection drafts") {
                        Picker("Timeframe", selection: $managementTimeframe) {
                            ForEach(["1m", "5m", "15m", "1h", "4h"], id: \.self) { Text($0).tag($0) }
                        }.pickerStyle(.segmented)
                        if !managementCandles.isEmpty {
                            Text("Broker candles · \(loadedManagementTimeframe ?? "unknown timeframe")\(loadedManagementTimeframe == managementTimeframe ? "" : " · retained while requested timeframe loads")").font(.caption)
                            CandleChartView(candles: managementCandles, currentPrice: position.currentPrice,
                                showAILevels: false, context: nil, chartHeight: 210,
                                draftProtection: managementDraftLevels)
                        }
                        if let managementChartError { Text(managementChartError).font(.caption) }
                    }.task(id: managementTimeframe) {
                        let timeframe = managementTimeframe
                        do {
                            let rows = try await APIService.shared.fetchMarketCandles(for: position.symbol, timeframe: timeframe,
                                provider: "match_trader", accountId: scope.accountID.uuidString,
                                connectionID: scope.connectionID.uuidString, instrumentID: position.symbol, accessToken: accessToken)
                            guard !Task.isCancelled, timeframe == managementTimeframe else { return }
                            managementCandles = rows; loadedManagementTimeframe = timeframe
                            managementChartError = rows.isEmpty ? "No broker candles available." : nil
                        } catch { if !Task.isCancelled { managementChartError = "Broker chart unavailable: \(error.localizedDescription)" } }
                    }
                }
                Section("Live Position") {
                    LabeledContent("Account", value: accountTitle)
                    LabeledContent("Symbol", value: position.symbol)
                    LabeledContent(
                        "Side",
                        value: (position.side ?? "—").uppercased()
                    )
                    LabeledContent(
                        "Volume",
                        value: format(position.volume)
                    )
                    LabeledContent(
                        "Open Price",
                        value: format(position.openPrice)
                    )
                    LabeledContent(
                        "Current Price",
                        value: format(position.currentPrice)
                    )

                    if sessionOpen == false {
                        Label(
                            "Aqua reports this instrument's trading session is closed. Quotes may still move, but entries, exits, and protection changes are unavailable until Aqua reopens the session.",
                            systemImage: "clock.badge.exclamationmark"
                        )
                        .font(.caption)
                        .foregroundStyle(.orange)
                    }
                }

                Section("Unrealized result") {
                    LabeledContent("Broker unrealized P/L", value: position.profit.map(money) ?? "Unavailable")
                    LabeledContent("Broker net P/L", value: position.netProfit.map(money) ?? "Unavailable")
                }
                if let officialStatus {
                    Section("Broker evidence") { Text(officialStatus); Text("Inputs are drafts. Protection exists only after broker confirmation.").font(.caption) }
                }
                Section("Protection") {
                    Toggle(
                        "Apply stop loss",
                        isOn: $applyStopLoss
                    )

                    if applyStopLoss {
                        TextField(
                            "Stop Loss",
                            text: protectionPriceBinding(stop: true)
                        )
                        .appDecimalKeyboard()
                        .appTextField()
                        .focused($protectionFieldFocused)
                        .submitLabel(.done)
                        .onSubmit { dismissKeyboard() }
                    }

                    Toggle(
                        "Apply take profit",
                        isOn: $applyTakeProfit
                    )

                    if applyTakeProfit {
                        TextField(
                            "Take Profit",
                            text: protectionPriceBinding(stop: false)
                        )
                        .appDecimalKeyboard()
                        .appTextField()
                        .focused($protectionFieldFocused)
                        .submitLabel(.done)
                        .onSubmit { dismissKeyboard() }
                    }

                    Toggle("Apply trailing stop", isOn: $applyTrailingStop)
                        .disabled(officialReview != nil)
                    if officialReview != nil { Text("Native trailing-stop support is not qualified.").font(.caption) }

                    if applyTrailingStop {
                        TextField(
                            "Trailing Distance (0 = off)",
                            text: $trailingDistanceText
                        )
                        .appTextField()
                        .focused($protectionFieldFocused)
                        .submitLabel(.done)
                        .onSubmit { dismissKeyboard() }
                    }

                    Stepper(
                        "Stop distance: \(stopPercent.formatted(.number.precision(.fractionLength(1))))%",
                        value: protectionPercentBinding(stop: true),
                        in: 0.1...25,
                        step: 0.1
                    )

                    Button("Set Stop \(stopPercent.formatted(.number.precision(.fractionLength(1))))% Away") {
                        setProtectionPrice(
                            percent: stopPercent,
                            isStop: true
                        )
                    }

                    Stepper(
                        "Target distance: \(targetPercent.formatted(.number.precision(.fractionLength(1))))%",
                        value: protectionPercentBinding(stop: false),
                        in: 0.1...50,
                        step: 0.1
                    )

                    Button("Set Target \(targetPercent.formatted(.number.precision(.fractionLength(1))))% Away") {
                        setProtectionPrice(
                            percent: targetPercent,
                            isStop: false
                        )
                    }

                    if officialReview != nil { Text("Approximate gross estimates use the recorded broker P/L-to-price relationship. They are not verified contract-based net proceeds. Exit fees, financing changes, gaps and slippage are excluded; exact costs remain unavailable.").font(.caption) }
                    if let stopLoss = Double(stopLossText),
                       let estimate = estimatedPnL(at: stopLoss) {
                        LabeledContent(
                            "Estimated result at stop (approx.)",
                            value: money(estimate)
                        )
                    }

                    if let takeProfit = Double(takeProfitText),
                       let estimate = estimatedPnL(at: takeProfit) {
                        LabeledContent(
                            "Estimated result at target (approx.)",
                            value: money(estimate)
                        )
                    }

                    if officialReview != nil && estimatedPnL(at: Double(stopLossText) ?? .nan) == nil {
                        Text("Estimated stop result unavailable: broker price, entry or gross P/L is missing. Retained estimates are not executable quotes.").font(.caption)
                    }
                    Button("Use entry price for break-even draft") {
                        if let entry = position.openPrice {
                            protectionPriceBinding(stop: true).wrappedValue = input(entry)
                            applyStopLoss = true
                        }
                    }.buttonStyle(.bordered)
                    Text("Break-even is the entry price, before commissions, swap, gaps and slippage.").font(.caption)
                    protectionImpact
                    Picker("Protection Scope", selection: $protectionScope) {
                        Text("This Position")
                            .tag(AquaProtectionScope.position)
                        if matchingTargets.count > 1 {
                            Text("All Open \(position.symbol) Positions")
                                .tag(AquaProtectionScope.symbol)
                        }
                        if portfolioTargets.count > 1 {
                            Text("Protect All Eligible Positions in This Account")
                                .tag(AquaProtectionScope.portfolio)
                        }
                    }

                    if protectionScope == .portfolio {
                        Text(
                            "Each position receives its own \(stopPercent.formatted(.number.precision(.fractionLength(1))))% stop from its current broker price. Different instruments never share one absolute stop price."
                        )
                        .font(.caption)
                        .foregroundStyle(.orange)
                    } else if protectionScope == .symbol {
                        Text(
                            "The entered protection values apply to the listed \(position.symbol) positions in this selected account. Review every proposed change together; each broker amendment is independently checked."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    if officialReview != nil && protectionScope == .symbol {
                        ForEach(sameDirectionProtectionTargets) { target in
                            Text("Account \(target.accountId) · Position \(target.position.positionId ?? "unavailable")")
                                .font(.caption.monospaced())
                        }
                        Text("Only the listed positions are included. After your confirmation, qualified changes are submitted one at a time; an unverified result stops the remaining changes.").font(.caption)
                    }
                    Button(officialReview == nil ? "Apply Selected Protection" : "Review selected protection") {
                        dismissKeyboard()
                        Task {
                            await execute(.modifyProtection)
                        }
                    }
                    .disabled(
                        !applyStopLoss
                            && !applyTakeProfit
                            && !applyTrailingStop
                    )

                    Button(officialReview == nil ? "Confirm Move to Break Even" : "Review break-even") {
                        dismissKeyboard()
                        pendingAction = .breakEven
                    }
                }

                Section("Reduce Position") {
                    if officialReview != nil {
                        TextField("Exact quantity to close", text: $exactCloseQuantity).appDecimalKeyboard()
                        Text("Minimum, step and remaining quantity are checked against fresh account-specific provider evidence.").font(.caption)
                    }
                    if partialCloseChoices.isEmpty {
                        Text(
                            partialCloseUnavailableMessage
                        )
                        .font(.caption)
                        .foregroundStyle(.orange)
                    } else {
                        Picker("Close", selection: $closePercent) {
                            ForEach(partialCloseChoices) { choice in
                                Text(
                                    "\(format(choice.volume / (position.volume ?? 1) * 100))% (\(format(choice.volume)))"
                                )
                                .tag(choice.percent)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: closePercent) { _, selected in
                            if officialReview != nil, let choice = partialCloseChoices.first(where: { $0.percent == selected }) { exactCloseQuantity = input(choice.volume) }
                        }

                        Text(
                            partialCloseStepMessage
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Button("Review Partial Close") {
                        dismissKeyboard()
                        pendingAction = .partialClose(closePercent)
                    }
                    .disabled(
                        (officialReview == nil ? partialCloseChoices.isEmpty : Decimal(string: exactCloseQuantity) == nil)
                            || (officialReview == nil && sessionOpen == false)
                    )
                }

                Section("Close Position") {
                    Button(
                        "Review Full Close",
                        role: .destructive
                    ) {
                        dismissKeyboard()
                        pendingAction = .fullClose
                    }
                    .disabled(officialReview == nil && sessionOpen == false)

                    if matchingTargets.count > 1 {
                        Button(
                            "Review Close All \(matchingTargets.count) \(position.symbol) Positions",
                            role: .destructive
                        ) {
                            dismissKeyboard()
                            pendingAction = .fullCloseAll
                        }
                        .disabled(officialReview == nil && sessionOpen == false)

                        Text(
                            "This closes every broker-confirmed \(position.symbol) position shown in this selected Aqua account. Each account is submitted and verified separately."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }

                if let errorMessage {
                    Section("Could Not Complete Action") {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }

                if let confirmationMessage {
                    Section("Broker Confirmation") {
                        Label(
                            confirmationMessage,
                            systemImage: "checkmark.shield.fill"
                        )
                        .foregroundStyle(.green)
                    }
                }

                if !operationResults.isEmpty {
                    Section("Position Results") {
                        ForEach(operationResults) { result in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(result.headline)
                                Text(result.detail)
                                    .foregroundStyle(.secondary)
                            }
                                .font(.caption)
                                .foregroundStyle(
                                    result.state == .protected
                                        ? .green
                                        : (result.state == .verificationPending ? .orange : .red)
                                )
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Manage Aqua Position")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismissKeyboard()
                        dismiss()
                    }
                }

                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        dismissKeyboard()
                    }
                }
            }
            .disabled(isWorking)
            .onChange(of: editorScenePhase) { _, phase in
                if officialReview != nil && phase != .active {
                    reviewGeneration += 1; confirmationMessage = nil; pendingAction = nil
                }
            }
            .onAppear {
                guard !initialized else { return }
                initialized = true
                stopLossText = input(position.stopLoss)
                takeProfitText = input(position.takeProfit)
                trailingDistanceText = input(
                    position.trailingDistance
                )
                applyStopLoss = position.stopLoss != nil
                applyTakeProfit = position.takeProfit != nil
                applyTrailingStop = (
                    position.trailingDistance ?? 0
                ) > 0
                if let first = partialCloseChoices.first,
                   !partialCloseChoices.contains(where: {
                       $0.percent == closePercent
                   }) {
                    closePercent = first.percent
                }
            }
            .onChange(of: partialCloseChoices.map(\.volume), initial: true) { _, _ in
                if officialReview != nil, exactCloseQuantity.isEmpty, let choice = partialCloseChoices.first(where: { $0.percent == closePercent }) ?? partialCloseChoices.first { exactCloseQuantity = input(choice.volume) }
            }
            .confirmationDialog(
                officialReview != nil ? "Review operation — no broker submission" : (pendingAction?.title ?? "Confirm Aqua Action"),
                isPresented: Binding(
                    get: { pendingAction != nil },
                    set: { if !$0 { pendingAction = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let pendingAction {
                    Button(
                        officialReview == nil ? pendingAction.confirmButtonTitle : "Continue to permission review",
                        role: pendingAction.isDestructive
                            ? .destructive
                            : nil
                    ) {
                        Task {
                            await execute(pendingAction)
                        }
                    }
                }

                Button("Cancel", role: .cancel) {
                    pendingAction = nil
                }
            } message: {
                Text(
                    officialReview != nil
                        ? "Read current broker state and validate these inputs. No order or position change will be submitted."
                        : (pendingAction?.message(symbol: position.symbol, account: accountTitle) ?? "")
                )
            }
        }
    }

    @MainActor
    private func execute(
        _ action: AquaPositionAction
    ) async {
        if let officialReview {
            let requestGeneration = reviewGeneration
            isWorking = true; errorMessage = nil; confirmationMessage = nil; pendingAction = nil
            defer { isWorking = false }
            do {
                var outcomes: [String] = []
                if protectionScope == .symbol && action == .modifyProtection {
                    guard applyStopLoss || applyTakeProfit, let officialRelatedReview else {
                        throw AquaActivityError.operationFailed("Select stop loss or take profit to review.")
                    }
                    let ids = sameDirectionProtectionTargets.compactMap { $0.position.positionId }
                    guard !ids.isEmpty, ids.count <= 10, Set(ids).count == ids.count else { throw AquaActivityError.operationFailed("Select up to ten unique positions in this account") }
                    let selectedAction: ManualManagementAction
                    let selectedValue: String
                    if applyStopLoss && applyTakeProfit {
                        selectedAction = .protection
                        let data = try JSONSerialization.data(withJSONObject: ["stop": normalizedProtection(stopLossText), "take_profit": normalizedProtection(takeProfitText)], options: [.sortedKeys])
                        selectedValue = String(decoding: data, as: UTF8.self)
                    } else {
                        selectedAction = applyStopLoss ? .stop : .target
                        selectedValue = try normalizedProtection(applyStopLoss ? stopLossText : takeProfitText)
                    }
                    let result = try await officialRelatedReview(ids, selectedAction, selectedValue)
                    guard requestGeneration == reviewGeneration, editorScenePhase == .active else { return }
                    confirmationMessage = result
                    return
                }
                switch action {
                case .modifyProtection:
                    guard applyStopLoss || applyTakeProfit else { throw AquaActivityError.operationFailed("Select stop loss or take profit to review.") }
                    if applyStopLoss && applyTakeProfit {
                        let data = try JSONSerialization.data(withJSONObject: ["stop": normalizedProtection(stopLossText), "take_profit": normalizedProtection(takeProfitText)], options: [.sortedKeys])
                        outcomes.append(try await officialReview(.protection, String(decoding: data, as: UTF8.self)))
                    } else if applyStopLoss { outcomes.append(try await officialReview(.stop, normalizedProtection(stopLossText))) }
                    else { outcomes.append(try await officialReview(.target, normalizedProtection(takeProfitText))) }
                case .breakEven: outcomes.append(try await officialReview(.breakEven, nil))
                case .partialClose: outcomes.append(try await officialReview(.partial, exactCloseQuantity))
                case .fullClose: outcomes.append(try await officialReview(.close, nil))
                case .fullCloseAll:
                    guard let officialRelatedReview else { throw AquaActivityError.operationFailed("Exact-account batch review unavailable") }
                    let ids = matchingTargets.filter { $0.accountId == accountId && $0.position.symbol == position.symbol }.compactMap { $0.position.positionId }
                    guard !ids.isEmpty, ids.count <= 10, Set(ids).count == ids.count else { throw AquaActivityError.operationFailed("Select up to ten unique positions in this account") }
                    outcomes.append(try await officialRelatedReview(ids, .close, nil))
                }
                guard requestGeneration == reviewGeneration, editorScenePhase == .active else { return }
                confirmationMessage = outcomes.joined(separator: "\n")
            } catch { errorMessage = error.localizedDescription }
            return // Official accounts must never reach legacy session mutation transport.
        }
        guard position.positionId != nil,
              !accountId.isEmpty else {
            errorMessage = "The live Aqua position or account ID is missing."
            pendingAction = nil
            return
        }

        if sessionOpen == false,
           action.isExecutionAction {
            errorMessage = (
                "Aqua reports the \(position.symbol) trading session is closed. The position remains open; try again after the broker reopens the session."
            )
            pendingAction = nil
            return
        }

        let stopLoss = applyStopLoss
            ? Double(stopLossText)
            : nil
        let takeProfit = applyTakeProfit
            ? Double(takeProfitText)
            : nil
        let trailingDistance = applyTrailingStop
            ? Double(trailingDistanceText)
            : nil

        if action == .modifyProtection,
           !applyStopLoss,
           !applyTakeProfit,
           !applyTrailingStop {
            errorMessage = (
                "Select at least one protection control."
            )
            pendingAction = nil
            return
        }

        if action == .modifyProtection,
           protectionScope == .portfolio,
           (!applyStopLoss || applyTakeProfit || applyTrailingStop) {
            errorMessage = (
                "Portfolio-wide protection currently applies an independently calculated stop loss only. Turn on Stop Loss and turn off Target/Trailing Stop for this scope."
            )
            pendingAction = nil
            return
        }

        if action == .modifyProtection,
           (applyStopLoss
                && protectionScope != .portfolio
                && stopLoss == nil)
            || (applyTakeProfit && takeProfit == nil)
            || (applyTrailingStop && trailingDistance == nil) {
            errorMessage = (
                "Every selected protection control needs a valid number."
            )
            pendingAction = nil
            return
        }

        if let trailingDistance,
           trailingDistance < 0 {
            errorMessage = "Trailing distance cannot be negative."
            pendingAction = nil
            return
        }

        isWorking = true
        errorMessage = nil
        confirmationMessage = nil
        operationResults = []

        defer {
            isWorking = false
            pendingAction = nil
        }

        let selectedTarget = AquaPositionTarget(
            position: position,
            accountId: accountId,
            connectionId: portfolioTargets.first {
                $0.position.positionId == position.positionId
                    && $0.accountId == accountId
            }?.connectionId
        )
            let scopedTargets: [AquaPositionTarget]
            if action == .fullCloseAll {
                scopedTargets = matchingTargets
            } else if action == .modifyProtection {
                switch protectionScope {
                case .position:
                    scopedTargets = [selectedTarget]
                case .symbol:
                    scopedTargets = matchingTargets
                case .portfolio:
                    scopedTargets = portfolioTargets
                }
            } else {
                scopedTargets = [selectedTarget]
            }

            guard scopedTargets.allSatisfy({ $0.accountId == accountId && $0.connectionId == selectedTarget.connectionId }) else {
                errorMessage = "Protection scope contains another account or connection. Nothing submitted."
                return
            }
            // Capture and deduplicate the immutable batch before the first
            // broker request. Subsequent UI/account changes cannot alter it.
            let uniqueIndices = AquaProtectionBatchPolicy.uniqueIndices(
                for: scopedTargets.map {
                    AquaProtectionTargetIdentity(
                        provider: $0.position.provider ?? "match_trader",
                        connectionID: $0.connectionId,
                        accountID: $0.accountId,
                        positionID: $0.position.positionId ?? $0.position.id
                    )
                }
            )
            let targets = uniqueIndices.map { scopedTargets[$0] }

            var responses: [
                MatchTraderPositionManagementResponse
            ] = []

            let batchResults = await AquaProtectionBatchPolicy.runSerial(
                captured: targets
            ) { target -> (
                AquaProtectionOperationResult,
                MatchTraderPositionManagementResponse?
            ) in
                let targetPosition = target.position
                guard let targetPositionId = targetPosition.positionId else {
                    let failure = "\(targetPosition.symbol): missing broker position ID"
                    return (
                        .failure(target: target, detail: failure),
                        nil
                    )
                }

                let targetAccountId = target.accountId

                guard !targetAccountId.isEmpty else {
                    let failure = "\(targetPosition.symbol): missing Aqua account identity"
                    return (
                        .failure(target: target, detail: failure),
                        nil
                    )
                }

                let targetStopLoss: Double?
                if action == .modifyProtection,
                   protectionScope == .portfolio {
                    targetStopLoss = AquaProtectionBatchPolicy.stopPrice(
                        for: AquaProtectionStopInput(
                            currentPrice: targetPosition.currentPrice,
                            openPrice: targetPosition.openPrice,
                            side: targetPosition.officialSide ?? targetPosition.side
                        ),
                        percent: stopPercent
                    )
                    guard targetStopLoss != nil else {
                        return (
                            .failure(
                                target: target,
                                detail: "No safe current price/side was available to calculate this position's stop."
                            ),
                            nil
                        )
                    }
                } else {
                    targetStopLoss = stopLoss
                }

                do {
                    let response = try await APIService.shared.manageMatchTraderPosition(
                        MatchTraderPositionManagementRequest(
                            broker: "Aqua Funding",
                            accountId: targetAccountId,
                            positionId: targetPositionId,
                            action: action.apiAction,
                            stopLoss: action == .modifyProtection
                                ? targetStopLoss
                                : nil,
                            takeProfit: action == .modifyProtection
                                && protectionScope != .portfolio
                                ? takeProfit
                                : nil,
                            trailingDistance: action == .modifyProtection
                                && protectionScope != .portfolio
                                ? trailingDistance
                                : nil,
                            volume: nil,
                            closePercent: action.closePercent,
                            userConfirmed: true
                        ),
                        accessToken: accessToken
                    )

                    if response.status == "verification_pending" {
                        return (
                            .init(
                                target: target,
                                requestedStop: targetStopLoss,
                                state: .verificationPending,
                                detail: response.verification?.message
                                    ?? response.message
                                    ?? "Aqua accepted the request; broker confirmation is pending."
                            ),
                            response
                        )
                    }

                    guard response.success == true else {
                        let failure = (
                            "\(targetAccountId)/\(targetPositionId): "
                            + (response.message ?? response.warnings ?? "Aqua rejected protection")
                        )
                        return (
                            .failure(
                                target: target,
                                requestedStop: targetStopLoss,
                                detail: failure
                            ),
                            nil
                        )
                    }
                    return (
                        .init(
                            target: target,
                            requestedStop: targetStopLoss,
                            state: response.verification?.verified == true
                                ? .protected
                                : .verificationPending,
                            detail: response.verification?.message
                                ?? (response.verification?.verified == true
                                    ? "Broker confirmed."
                                    : "Accepted; broker confirmation is pending.")
                        ),
                        response
                    )
                } catch {
                    let failure = "\(targetAccountId)/\(targetPositionId): \(error.localizedDescription)"
                    return (
                        .failure(
                            target: target,
                            requestedStop: targetStopLoss,
                            detail: failure
                        ),
                        nil
                    )
                }
            }
            operationResults = batchResults.map(\.0)
            responses = batchResults.compactMap(\.1)

            // The broker command/verification response owns the immediate UI
            // acknowledgement. Refresh canonical position state afterward so
            // a broader portfolio refresh cannot delay that acknowledgement.
            Task {
                await onComplete()
            }

            if action == .modifyProtection {
                let summary = AquaProtectionBatchSummary(
                    states: operationResults.map(\.state)
                )
                let completionTitle = protectionScope == .portfolio
                    ? "Protect All Complete"
                    : "Protection Update Complete"
                confirmationMessage = (
                    "\(completionTitle) — \(summary.total) eligible, "
                    + "\(summary.protected) protected, \(summary.failed) failed, "
                    + "\(summary.verificationPending) verification pending."
                )
                if targets.count == 1,
                   let verified = responses.first?.verification,
                   verified.verified == true {
                    stopLossText = input(verified.stopLoss)
                    takeProfitText = input(verified.takeProfit)
                    trailingDistanceText = input(
                        verified.trailingDistance
                    )
                }
                dismissKeyboard()
            } else if action == .breakEven {
                confirmationMessage = operationResults.first?.detail
                    ?? "Aqua processed the break-even request."
                dismissKeyboard()
            } else {
                dismissKeyboard()
                dismiss()
            }
    }

    private func input(_ value: Double?) -> String {
        guard let value else {
            return ""
        }
        return value.formatted(
            .number.grouping(.never).precision(.fractionLength(0...5))
        )
    }

    private func format(_ value: Double?) -> String {
        input(value).isEmpty ? "—" : input(value)
    }

    private func protectionPercentBinding(stop: Bool) -> Binding<Double> {
        Binding(get: { stop ? stopPercent : targetPercent }, set: { value in
            if stop { stopPercent = value } else { targetPercent = value }
            setProtectionPrice(percent: value, isStop: stop)
        })
    }
    private func protectionPriceBinding(stop: Bool) -> Binding<String> {
        Binding(get: { stop ? stopLossText : takeProfitText }, set: { value in
            if stop { stopLossText = value } else { takeProfitText = value }
            if let percent = AquaProtectionDraftPolicy.percent(current: position.currentPrice, proposed: Double(value),
                side: position.officialSide ?? position.side, stop: stop, fresh: officialReview == nil || officialFresh) {
                if stop { stopPercent = percent } else { targetPercent = percent }
            }
        })
    }
    private var managementDraftLevels: [String: Double] {
        var levels: [String: Double] = [:]
        if applyStopLoss, let price = Double(stopLossText), price > 0 { levels["SL"] = price }
        if applyTakeProfit, let price = Double(takeProfitText), price > 0 { levels["TP"] = price }
        return levels
    }

    private var sameDirectionProtectionTargets: [AquaPositionTarget] {
        let direction = (position.officialSide ?? position.side ?? "").uppercased()
        return matchingTargets.filter {
            $0.accountId == accountId && $0.position.symbol == position.symbol
                && !direction.isEmpty && ($0.position.officialSide ?? $0.position.side ?? "").uppercased() == direction
        }
    }

    @ViewBuilder private var protectionImpact: some View {
        let scoped = protectionScope == .symbol ? sameDirectionProtectionTargets.map(\.position) : [position]
        ForEach([true, false], id: \.self) { stop in
            let price = Double(stop ? stopLossText : takeProfitText)
            let estimates = scoped.map { value -> Double? in
                guard let price else { return nil }
                return AquaProtectionDraftPolicy.estimatedPL(current: value.currentPrice, entry: value.openPrice,
                    profit: value.profit, proposed: price, fresh: officialReview == nil || officialCurrency != nil)
            }
            let total = !estimates.isEmpty && estimates.allSatisfy { $0 != nil } ? estimates.compactMap { $0 }.reduce(0,+) : nil
            let current = scoped.allSatisfy { $0.profit != nil } ? scoped.compactMap(\.profit).reduce(0,+) : nil
            VStack(alignment: .leading, spacing: 6) {
                Text(stop ? "Stop impact · selected scope" : "Target impact · selected scope").font(.headline)
                ForEach(Array(scoped.enumerated()), id: \.offset) { index, value in
                    LabeledContent(value.positionId ?? "Unknown position", value: estimates[index].map(money) ?? "Unavailable")
                }
                LabeledContent("Combined estimated P/L", value: total.map(money) ?? "Unavailable")
                LabeledContent("Approx. gross profit protected", value: total.map { money(max(0,$0)) } ?? "Unavailable")
                LabeledContent("Approx. gross P/L giveback", value: total.flatMap { proposed in current.map { money(max(0,$0-proposed)) } } ?? "Unavailable")
                LabeledContent("Approx. equity (no new costs; others unchanged)", value: AquaProtectionDraftPolicy.accountImpact(
                    equity: officialEquity, currentPL: current, proposedPL: total).map(money) ?? "Unavailable")
            }
        }
    }

    private func normalizedProtection(_ text: String) throws -> String {
        guard let result = AquaProtectionDraftPolicy.normalizedPrice(text, precision: instrument?.pricePrecision) else {
            throw AquaActivityError.operationFailed("A valid price and verified broker price precision are required.")
        }
        return result
    }

    private func setProtectionPrice(
        percent: Double,
        isStop: Bool
    ) {
        guard let price = AquaProtectionDraftPolicy.price(current: position.currentPrice,
            side: position.officialSide ?? position.side, percent: percent, stop: isStop,
            fresh: officialReview == nil || officialFresh) else {
            errorMessage = "A fresh broker price and direction are required for percentage calculations."
            return
        }
        if isStop { applyStopLoss = true; stopLossText = (try? normalizedProtection(input(price))) ?? input(price) }
        else { applyTakeProfit = true; takeProfitText = (try? normalizedProtection(input(price))) ?? input(price) }
        dismissKeyboard()
    }

    private func estimatedPnL(
        at targetPrice: Double
    ) -> Double? {
        AquaProtectionDraftPolicy.estimatedPL(current: position.currentPrice, entry: position.openPrice,
            profit: position.profit ?? (officialReview == nil ? position.netProfit : nil), proposed: targetPrice,
            fresh: officialReview == nil || officialCurrency != nil)
    }

    private func money(_ value: Double) -> String {
        value.formatted(
            .currency(code: officialCurrency ?? "USD")
        )
    }

    private func dismissKeyboard() {
        protectionFieldFocused = false
#if canImport(UIKit)
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
#endif
    }
}

private struct PartialCloseChoice: Identifiable {
    let percent: Int
    let volume: Double

    var id: Int {
        percent
    }
}

private enum AquaPositionAction: Equatable {
    case modifyProtection
    case breakEven
    case partialClose(Int)
    case fullClose
    case fullCloseAll

    var apiAction: String {
        switch self {
        case .modifyProtection:
            return "modify_sl_tp"
        case .breakEven:
            return "move_to_break_even"
        case .partialClose:
            return "close_percent"
        case .fullClose, .fullCloseAll:
            return "close_position"
        }
    }

    var closePercent: Int? {
        switch self {
        case .partialClose(let percent):
            return percent
        default:
            return nil
        }
    }

    var title: String {
        switch self {
        case .modifyProtection:
            return "Confirm Live Protection Change"
        case .breakEven:
            return "Move Stop to Break Even?"
        case .partialClose(let percent):
            return "Close \(percent)% of This Position?"
        case .fullClose:
            return "Close the Entire Position?"
        case .fullCloseAll:
            return "Close Every Open Position for This Symbol?"
        }
    }

    var confirmButtonTitle: String {
        switch self {
        case .modifyProtection:
            return "Update Live Position"
        case .breakEven:
            return "Move Stop to Break Even"
        case .partialClose(let percent):
            return "Close \(percent)%"
        case .fullClose:
            return "Close Entire Position"
        case .fullCloseAll:
            return "Close All Symbol Positions"
        }
    }

    var isDestructive: Bool {
        switch self {
        case .partialClose, .fullClose, .fullCloseAll:
            return true
        default:
            return false
        }
    }

    func message(
        symbol: String,
        account: String
    ) -> String {
        switch self {
        case .fullCloseAll:
            return "This sends a live full-close request for every visible \(symbol) position in this selected Aqua account. Each close is verified separately."
        default:
            return "This will send a live \(symbol) position change to \(account) through Aqua Funding."
        }
    }

    var isExecutionAction: Bool {
        true
    }
}

private enum AquaActivityError: LocalizedError {
    case operationFailed(String)

    var errorDescription: String? {
        switch self {
        case .operationFailed(let message):
            return message
        }
    }
}

struct AquaOfficialPositionEditor: View {
    let target: ManualBrokerTarget
    let account: BrokerAccountResponse
    let connection: UUID
    let accessToken: String
    var initialContext: ManualManagementContext? = nil
    let reviewBatch: ([String], String, ManualManagementAction, String?) async throws -> String
    let review: (ManualBrokerTarget, ManualManagementAction, String?, Bool) async throws -> String
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @Environment(\.scenePhase) private var phase
    @State private var context: ManualManagementContext?
    @State private var instrument: MatchTraderInstrument?
    @State private var error: String?
    @State private var received: Date?

    private var current: ManualBrokerTarget? { context?.positions.first { $0.id == target.id && $0.symbol == target.symbol } }
    private var fresh: Bool { phase == .active && received.map { (0..<20).contains(Date().timeIntervalSince($0)) } == true && current != nil }
    private func position(_ target: ManualBrokerTarget) -> MatchTraderLivePosition? {
        var fields: [String: Any] = ["position_id": target.id, "symbol": target.symbol,
            "account_id": account.accountId, "side": target.side, "volume": NSDecimalNumber(string: target.volume.text)]
        for (key, number) in [("open_price", target.openPrice), ("stop_loss", target.slPrice), ("take_profit", target.tpPrice),
                              ("current_price", target.currentPrice), ("profit", target.profit), ("net_profit", target.netProfit)] {
            if let number { fields[key] = NSDecimalNumber(string: number.text) }
        }
        guard let data = try? JSONSerialization.data(withJSONObject: fields) else { return nil }
        return try? JSONDecoder().decode(MatchTraderLivePosition.self, from: data)
    }
    var body: some View {
        if let position = position(current ?? target) {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                AquaPositionManagementSheet(position: position,
                    matchingTargets: (context?.positions ?? []).filter { $0.symbol == target.symbol }.compactMap { value in
                        self.position(value).map { AquaPositionTarget(position: $0, accountId: account.accountId, connectionId: connection.uuidString) }
                    }, portfolioTargets: [], accountId: account.accountId,
                    accountTitle: account.displayName ?? account.accountId, instrument: instrument,
                    sessionOpen: instrument?.sessionOpen, accessToken: accessToken, onComplete: {},
                    officialReview: { action, value in
                        return try await review(current ?? target, action, value, true)
                    }, officialStatus: (error.map { $0 + " " } ?? "") + "\(fresh ? "Current broker read" : "Retained evidence — not current") · \(received?.formatted(date: .abbreviated, time: .standard) ?? "observation time unavailable")",
                    officialFresh: fresh, officialCurrency: context?.currency,
                    officialEquity: context?.summary?.equity.flatMap { Double($0.text) },
                    officialRelatedReview: { ids, action, value in
                        guard fresh else { throw AquaActivityError.operationFailed("Fresh exact account required") }
                        let rows = (context?.positions ?? []).filter { ids.contains($0.id) && $0.symbol == target.symbol }
                        guard rows.count == ids.count else { throw AquaActivityError.operationFailed("Position selection changed") }
                        return try await reviewBatch(ids, target.symbol, action, value)
                    }, officialScope: OfficialManualTicketScope(accountID: account.id, connectionID: connection))
            }
            .task(id: "\(phase)|\(session.sessionGeneration)|\(account.id)|\(connection)") {
                guard phase == .active else { return }
                let generation = session.sessionGeneration
                if context == nil, let initialContext, UUID(uuidString: initialContext.canonical_account) == account.id, UUID(uuidString: initialContext.connection) == connection {
                    context = initialContext; received = AquaProtectionDraftPolicy.observationDate(initialContext.observed_at)
                }
                while !Task.isCancelled {
                    do {
                        let result: ManualManagementContext
                        if let retained = context, let received, Date().timeIntervalSince(received) < 10 { result = retained }
                        else { result = try await APIService.shared.manualManagementContext(account: account.id, connection: connection, accessToken: accessToken) }
                        guard !Task.isCancelled, session.isCurrentSession(generation),
                            ManualPositionManagementPolicy.accepts(account: account.id, connection: connection, responseAccount: result.canonical_account,
                                responseConnection: result.connection, generation: generation, currentGeneration: session.sessionGeneration),
                            result.native_account == account.accountId else { return }
                        context = result; received = AquaProtectionDraftPolicy.observationDate(result.observed_at); error = nil
                        // Session state is live evidence, not lifetime instrument metadata.
                        // Reuse the existing bounded refresh; do not create another timer.
                        do {
                            let catalog = try await APIService.shared.fetchMatchTraderInstruments(accountId: account.accountId, accessToken: accessToken,
                                canonicalAccountID: account.id, connectionID: connection.uuidString)
                            guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
                            instrument = catalog.instruments?.first { $0.symbol == target.symbol }
                        } catch {
                            guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
                            self.error = "Position read available; current instrument session and constraints unavailable. Price calculations do not establish execution eligibility."
                        }
                    } catch {
                        guard !Task.isCancelled, session.isCurrentSession(generation) else { return }
                        self.error = "Broker read unavailable; retained evidence is not current. " + ((error as NSError).domain == "APIService" ? error.localizedDescription : "Connection unavailable; retry later.") }
                    do { try await Task.sleep(for: .seconds(30)) } catch { return }
                }
            }
            .onChange(of: session.sessionGeneration) { _, _ in context = nil; instrument = nil; received = nil }
        } else { ContentUnavailableView("Position evidence unavailable", systemImage: "exclamationmark.triangle") }
    }
}
