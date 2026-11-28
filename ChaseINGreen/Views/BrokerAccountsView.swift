//
//  BrokerAccountsView.swift
//  ChaseINGreen
//
//  Created by Otis Young on 6/1/26.
//

import SwiftUI

struct BrokerAccountsView: View {
    let accessToken: String
    var initialBroker: BrokerPreset? = nil
    @Environment(\.scenePhase) private var scenePhase

    @State private var accounts: [BrokerAccountResponse] = []
    @State private var selectedBroker: BrokerPreset = .aquaFunding
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var hasLoadedAccounts = false
    @State private var didChooseInitialBroker = false

    @State private var showingAddSheet = false
    @State private var accountToEdit: BrokerAccountResponse?
    @State private var accountToInspect: BrokerAccountResponse?
    @State private var accountPendingDelete: BrokerAccountResponse?
    @State private var accountPendingRename: BrokerAccountResponse?
    @State private var renameText = ""
    @State private var isDeleting = false
    @State private var isRenaming = false
    @State private var selectedCategory = "All"

    private var refreshKey: APIRefreshKey {
        APIRefreshKey(
            "broker_accounts",
            broker: selectedBroker.apiValue,
            ownerKey: APIRefreshKey.ownerScope(
                accessToken: accessToken
            ),
            speed: .medium
        )
    }

    private var trailingToolbarPlacement: ToolbarItemPlacement {
    #if os(iOS)
        return .topBarTrailing
    #else
        return .automatic
    #endif
    }

    var body: some View {
        AppBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    headerSection
                    brokerPickerSection
                    accountsSection
                }
                .padding()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await loadAccounts() } }
        }
        .navigationTitle("Broker Accounts")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .toolbar {
            ToolbarItem(placement: trailingToolbarPlacement) {
                Button {
                    showingAddSheet = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(AppTheme.gold)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .ledgerTruthDidChange)) { _ in
            Task { await loadAccounts(force: true) }
        }
        .productAnalytics("accounts_viewed", accessToken: accessToken)
        .task {
            await loadAccounts()
        }
        .refreshable {
            await loadAccounts(force: true)
        }
        .sheet(isPresented: $showingAddSheet) {
            BrokerAccountManualSyncSheet(
                accessToken: accessToken,
                accountToEdit: nil,
                selectedBroker: selectedBroker,
                onSaved: verifySavedAccount
            )
        }
        .sheet(item: $accountToEdit) { account in
            BrokerAccountManualSyncSheet(
                accessToken: accessToken,
                accountToEdit: account,
                selectedBroker: selectedBroker,
                onSaved: verifySavedAccount
            )
        }
        .sheet(item: $accountToInspect) { account in
            BrokerAccountDetailSheet(
                account: account,
                onEdit: {
                    accountToInspect = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        if !account.canRemoveManualAccount {
                            renameText = AccountAliasPresentation.draft(account.displayName)
                            accountPendingRename = account
                        } else {
                            accountToEdit = account
                        }
                    }
                },
                onDelete: {
                    accountToInspect = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        accountPendingDelete = account
                    }
                }
            )
        }
        .confirmationDialog(
            accountPendingDelete.map(deleteConfirmationTitle) ?? "Remove broker account?",
            isPresented: Binding(
                get: { accountPendingDelete != nil },
                set: { if !$0 { accountPendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(
                accountPendingDelete.map(deleteConfirmationAction) ?? "Remove Account",
                role: .destructive
            ) {
                guard let account = accountPendingDelete else { return }

                Task {
                    await deleteAccount(account)
                }
            }

            Button("Cancel", role: .cancel) {
                accountPendingDelete = nil
            }
        } message: {
            Text(accountPendingDelete.map(deleteConfirmationMessage) ?? "Historical records remain saved.")
        }
        .alert(
            "Name this account",
            isPresented: Binding(
                get: { accountPendingRename != nil },
                set: { if !$0 { accountPendingRename = nil } }
            )
        ) {
            TextField("Account display name", text: $renameText)
            Button("Save") {
                guard let account = accountPendingRename else { return }
                Task { await renameAccount(account) }
            }
            .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isRenaming)
            Button("Cancel", role: .cancel) {
                accountPendingRename = nil
            }
        } message: {
            Text("This name is saved to your Chase account across devices. Provider identity, credentials and execution authority are unchanged.")
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Account Command Center")
                .font(.largeTitle.bold())
                .foregroundStyle(AppTheme.primaryText)

            Text("Separate prop firms, brokerage accounts, and crypto exchanges so Trader OS can use the right account rules.")
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondaryText)

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.danger)
            }

            HStack(spacing: 12) {
                DashboardStatCard(
                    title: "Accounts",
                    value: hasLoadedAccounts ? "\(filteredAccounts.count)" : "--",
                    systemImage: "wallet.pass.fill"
                )

                TimelineView(.periodic(from: .now, by: 15)) { _ in
                    let equity = equityPresentation
                    DashboardStatCard(
                        title: equity.title,
                        value: hasLoadedAccounts ? formatMoney(equity.value) : "--",
                        systemImage: "chart.line.uptrend.xyaxis"
                    )
                }
            }
        }
    }

    private var brokerPickerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Broker / Platform")
                .font(.headline.bold())
                .foregroundStyle(AppTheme.softGold)

            Picker("Broker", selection: $selectedBroker) {
                ForEach(BrokerPreset.allCases) { broker in
                    Text(broker.displayName).tag(broker)
                }
            }
            .pickerStyle(.menu)
            .tint(AppTheme.gold)

            Text(selectedBroker.integrationStatus)
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)

            Text(selectedBroker.accountClass.displayName)
                .font(.caption.bold())
                .foregroundStyle(AppTheme.softGold)

            if selectedBroker == .aquaFunding {
                Button {
                    Task { await discoverAquaAccounts() }
                } label: {
                    Label("Discover Aqua Accounts", systemImage: "arrow.triangle.2.circlepath")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .tint(AppTheme.gold)
            }
        }
        .padding()
        .background(AppTheme.cardBlack)
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(AppTheme.cardStroke, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var accountsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Saved Accounts")
                    .font(.headline.bold())
                    .foregroundStyle(AppTheme.softGold)

                Spacer()

                Button {
                    showingAddSheet = true
                } label: {
                    Label("Add", systemImage: "plus")
                        .font(.caption.bold())
                }
                .foregroundStyle(AppTheme.gold)
            }

            if isLoading && accounts.isEmpty {
                ProgressView()
                    .tint(AppTheme.gold)
                    .frame(maxWidth: .infinity)
                    .padding()
            } else if errorMessage != nil && accounts.isEmpty {
                AppUnavailableView(
                    title: "Accounts Temporarily Unavailable",
                    systemImage: "arrow.clockwise.circle",
                    message: "Your saved accounts were not replaced with an empty portfolio. Pull to retry."
                )
            } else if filteredAccounts.isEmpty {
                emptyAccountsView
            } else {
                Picker("Account category", selection: $selectedCategory) {
                    ForEach(AccountWorkspaceClassification.categories, id: \.self) { Text($0).tag($0) }
                }
                Text("Categories describe retained account metadata, not current trading eligibility.")
                    .font(.caption).foregroundStyle(.secondary)
                ForEach(classifiedAccounts.filter { !isHistorical($0) }) { account in accountRow(account) }
                let historical = classifiedAccounts.filter { isHistorical($0) }
                if !historical.isEmpty {
                    DisclosureGroup("Historical / ignored accounts (\(historical.count))") {
                        ForEach(historical) { account in accountRow(account) }
                    }
                }
                if classifiedAccounts.isEmpty { Text("No accounts have verified metadata matching this category.").font(.caption) }
            }

            if isLoading && !accounts.isEmpty {
                Label("Refreshing saved accounts…", systemImage: "arrow.triangle.2.circlepath")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryText)
            } else if errorMessage != nil && !accounts.isEmpty {
                Label("Showing the last saved account list. Pull to retry.", systemImage: "clock.arrow.circlepath")
                    .font(.caption)
                    .foregroundStyle(AppTheme.softGold)
            }
        }
    }

    private var participationSections: [(
        state: String,
        title: String,
        color: Color,
        accounts: [BrokerAccountResponse]
    )] {
        [
            ("active", "ACTIVE", .green),
            ("available", "AVAILABLE", AppTheme.gold),
            ("ignored", "IGNORED", AppTheme.secondaryText)
        ].compactMap { state, title, color in
            let matching = filteredAccounts.filter {
                $0.normalizedParticipationState == state
            }
            guard !matching.isEmpty else { return nil }
            return (state, title, color, matching)
        }
    }

    private func accountRow(_ account: BrokerAccountResponse) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(account.broker.lowercased() == "ibkr" ? AccountEquityPresentation.accountLabel(name: account.displayName ?? account.accountName, number: account.accountNumber, classification: account.accountType) : (account.preferredDisplayName))
                        .font(.subheadline.bold())
                        .foregroundStyle(AppTheme.primaryText)

                    Text(account.accountType ?? account.accountMode ?? "broker account")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(BrokerPreset.from(account.broker)?.displayName ?? account.platform ?? account.broker)
                        .font(.caption.bold())
                        .foregroundStyle(AppTheme.softGold)

                    Text(participationLabel(account))
                        .font(.caption2.bold())
                        .foregroundStyle(participationColor(account))

                    Text(connectionLabel(account))
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }

            if account.broker.lowercased() == "ibkr",
                   ManualAccountIdentityPolicy.showsConnectionDiagnostics(
                    sourceMode: account.sourceMode, connectionMode: account.connectionMode) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(account.connectionName ?? "Unresolved legacy account") • …\(ManualAccountIdentityPolicy.lastFour(account.accountNumber) ?? "----")")
                        .font(.caption.bold())
                    Text("\(account.dataState ?? "unknown") • \(account.sourceMachine ?? "No agent assigned")")
                        .font(.caption2)
                        .foregroundStyle(account.stale == false ? Color.green : Color.orange)
                    Text("Cash: \(formatMoney(account.cashBalance))").font(.caption)
                    if let count = account.positionsCount { Text("Positions: \(count)").font(.caption2) }
                    if let sync = account.lastSuccessfulSync { Text("Last sync: \(sync)").font(.caption2) }
                }
            }

            HStack(spacing: 10) {
                if account.normalizedParticipationState != "active" {
                    Button("Activate") {
                        Task { await setParticipation(account, state: "active") }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                }
                if account.normalizedParticipationState != "ignored" {
                    Button("Ignore") {
                        Task { await setParticipation(account, state: "ignored") }
                    }
                        .buttonStyle(.bordered)
                        .tint(AppTheme.danger)
                } else {
                    Button("Restore as Available") {
                        Task { await setParticipation(account, state: "available") }
                    }
                    .buttonStyle(.bordered)
                    .tint(AppTheme.gold)
                }
                Spacer()
                Button("Name") {
                    renameText = AccountAliasPresentation.draft(account.displayName)
                    accountPendingRename = account
                }
                Button("Details") { accountToInspect = account }
                    .buttonStyle(.borderless)
            }
            .font(.caption.bold())

            if account.canRemoveManualAccount {
                Button("Remove Manual Account", role: .destructive) { accountPendingDelete = account }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("removeManualAccount")
            } else if isConnectedKrakenAccount(account) {
                Button("Remove Kraken Connection", role: .destructive) { accountPendingDelete = account }
                    .buttonStyle(.bordered)
            }

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let fresh = account.ledgerValuations?.allSatisfy { $0.state(at: context.date) == "fresh" } == true
                detailGrid([
                ("Broker-reported snapshot value", formatMoney(account.brokerReportedEquity)),
                ("Starting value", formatMoney(account.startingBalance)),
                ("Manual/reported balance", formatMoney(account.balance)),
                ("Known realized P/L", formatMoney(account.ledgerKnownRealizedPnl)),
                ("Calculated balance", formatMoney(account.ledgerCalculatedBalance)),
                ("Calculated account value", formatMoney(fresh ? account.ledgerCalculatedValue : nil)),
                ("Buying Power", formatMoney(account.buyingPower)),
                ("Available funds", formatMoney(account.availableFunds)),
                ("Ledger open P/L", formatMoney(fresh ? account.ledgerUnrealizedPnl : nil)),
                ("Daily DD Left", formatMoney(account.dailyDrawdownRemaining)),
                ("Max DD Left", formatMoney(account.maxDrawdownRemaining))
            ])
                if let current = account.brokerCurrentState {
                    let acceptedFresh = (current.acceptedValuations ?? account.ledgerValuations)?
                        .allSatisfy { $0.state(at: context.date) == "fresh" } == true
                    let currentAvailable = acceptedFresh && TradePresentationPolicy.currentSnapshotFresh(
                        serverFresh: current.snapshotFresh, receivedAt: current.snapshotReceivedAt,
                        maxAge: current.snapshotMaxAgeSeconds, now: context.date)
                    detailGrid([
                        ("Current holdings value", formatMoney(currentAvailable ? current.currentHoldingsMarketValue : nil)),
                        ("Cash/non-position snapshot value", formatMoney(current.cashNonPositionValue)),
                        ("Current broker account value", formatMoney(currentAvailable ? current.currentAccountValue : nil)),
                        ("Current broker open P/L", formatMoney(currentAvailable ? current.currentUnrealizedPnl : nil))
                    ])
                    Text("Broker snapshot: \(current.snapshotReceivedAt ?? "unavailable")")
                        .font(.caption2)
                }
                if !fresh { Text("Open valuation unavailable or stale; refresh for a current account estimate.").font(.caption2) }
                if let observation = account.ledgerValuations?.compactMap(\.observationDate).min() {
                    Text("Oldest market observation: \(observation.formatted())").font(.caption2)
                }
            }

            Text("Calculated values use starting value plus linked ledger outcomes; account value also includes fresh open P/L. They are not broker equity.")
                .font(.caption2).foregroundStyle(.secondary)
            if account.ledgerStatus == "incomplete" {
                Text("Incomplete: \(account.ledgerUnconfirmedCloses ?? 0) unknown exits, \(account.ledgerUnpricedPositions ?? 0) unpriced positions, \(account.ledgerUnassociatedTrades ?? 0) owner-wide historical trade records without canonical account links (not this account’s trade count). A starting value and currency are required.")
                    .font(.caption2).foregroundStyle(.orange)
            }
            if let updated = account.updatedAt ?? account.lastManualUpdateAt {
                Text("Updated: \(updated)")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 6)
    }

    private var emptyAccountsView: some View {
        VStack(spacing: 12) {
            AppUnavailableView(
                title: "No Accounts Yet",
                systemImage: "wallet.pass",
                message: "Add Aqua, Trade The Pool, IBKR, Fidelity, Webull, Robinhood, Coinbase, Kraken, or Crypto.com so account rules stay separate."
            )

            Button {
                showingAddSheet = true
            } label: {
                Label("Add Broker Account", systemImage: "plus.circle.fill")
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

    private var filteredAccounts: [BrokerAccountResponse] {
        accounts.filter { account in
            BrokerPreset.from(account.broker) == selectedBroker
            || BrokerPreset.from(account.platform) == selectedBroker
        }
    }

    private func isHistorical(_ account: BrokerAccountResponse) -> Bool {
        AccountWorkspaceClassification.historical(status: account.accountStatus, active: account.isActive, participation: account.normalizedParticipationState)
    }
    private var classifiedAccounts: [BrokerAccountResponse] {
        filteredAccounts.filter { account in
            AccountWorkspaceClassification.matches(selectedCategory, status: account.accountStatus,
                active: account.isActive, participation: account.normalizedParticipationState,
                type: account.accountType, ownership: account.ownershipType, funding: account.fundingType,
                connection: account.connectionStatus)
        }
    }
    private var equityPresentation: (title: String, value: Double?) {
        AccountEquityPresentation.aggregate(filteredAccounts.filter { !isHistorical($0) }.map { account in
            let manual = BrokerRoomEvidencePolicy.isManual(sourceMode: account.sourceMode, connectionMode: account.connectionMode)
            let fresh = !manual && BrokerRoomEvidencePolicy.isFresh(
                observedAt: account.lastSuccessfulSync ?? account.brokerCurrentState?.snapshotReceivedAt,
                maxAge: account.brokerCurrentState?.snapshotMaxAgeSeconds,
                providerFresh: account.brokerCurrentState?.snapshotFresh, stale: account.stale)
            let scope = account.propFirmName?.isEmpty == false || ["aqua_funded", "trade_the_pool"].contains(account.broker.lowercased())
                ? "prop" : (["paper", "demo", "simulation"].contains(account.accountMode?.lowercased() ?? "") ? "simulated" : "brokerage")
            return .init(value: account.brokerReportedEquity, fresh: fresh, currency: account.currency, capitalScope: scope)
        })
    }

    private func verifySavedAccount(_ saved: BrokerAccountResponse) async throws {
        // Retain the committed response even if the normal list read fails.
        accounts.removeAll { $0.id == saved.id }
        accounts.append(saved)
        selectedBroker = BrokerPreset.from(saved.broker) ?? selectedBroker
        didChooseInitialBroker = true
        let loaded = try await AppRefreshCoordinator.shared.brokerAccounts(
            accessToken: accessToken, force: true, includeInactive: true)
        try ManualAccountIdentityPolicy.verifyReadBack(savedID: saved.id, listedIDs: loaded.map(\.id))
        accounts = loaded
        hasLoadedAccounts = true
        errorMessage = nil
    }

    private func loadAccounts(force: Bool = false) async {
        if accounts.isEmpty, let cached = AppRefreshCoordinator.shared.cachedBrokerAccounts(accessToken: accessToken, includeInactive: true) {
            accounts = cached; hasLoadedAccounts = true
        }
        guard APIRefreshGate.shared.shouldRefresh(refreshKey, force: force) else {
            return
        }

        APIRefreshGate.shared.begin(refreshKey)

        do {
            isLoading = true
            errorMessage = nil
            let startedAt = Date()
            #if DEBUG
            print("[RefreshPerf] accounts start force=\(force)")
            #endif

            let loaded = try await AppRefreshCoordinator.shared.brokerAccounts(
                accessToken: accessToken,
                force: force,
                includeInactive: true
            )
            accounts = loaded
            hasLoadedAccounts = true
            if !didChooseInitialBroker {
                didChooseInitialBroker = true
                if let initialBroker { selectedBroker = initialBroker }
                if initialBroker == nil, filteredAccounts.isEmpty,
                   let first = accounts.first,
                   let provider = BrokerPreset.from(first.broker)
                    ?? BrokerPreset.from(first.platform) {
                    selectedBroker = provider
                }
            }

            APIRefreshGate.shared.finish(refreshKey)
            isLoading = false
            #if DEBUG
            print("[RefreshPerf] accounts complete ms=\(Int(Date().timeIntervalSince(startedAt) * 1000)) count=\(accounts.count)")
            #endif
        } catch {
            APIRefreshGate.shared.reset(refreshKey)
            isLoading = false
            errorMessage = "Could not load broker accounts: \(error.localizedDescription)"
            #if DEBUG
            print("[RefreshPerf] accounts failed preserved=\(!accounts.isEmpty) error=\(error.localizedDescription)")
            #endif
        }
    }

    private func discoverAquaAccounts() async {
        do {
            isLoading = true
            errorMessage = nil
            _ = try await APIService.shared.fetchMatchTraderPositions(
                MatchTraderSyncRequest(
                    broker: "Aqua Funding",
                    accountId: nil,
                    symbols: [],
                    includeEmptyAccounts: true
                ),
                accessToken: accessToken,
                forceRefresh: true
            )
            APIRefreshGate.shared.reset(refreshKey)
            await loadAccounts(force: true)
        } catch {
            isLoading = false
            errorMessage = "Could not discover Aqua accounts: \(error.localizedDescription)"
        }
    }

    private func deleteAccount(_ account: BrokerAccountResponse) async {
        guard !isDeleting, account.canRemoveManualAccount || isConnectedKrakenAccount(account) else { return }

        do {
            isDeleting = true
            errorMessage = nil

            try await APIService.shared.deleteBrokerAccount(
                accountId: account.id,
                accessToken: accessToken
            )

            await loadAccounts(force: true)
            accountPendingDelete = nil
            APIRefreshGate.shared.reset(refreshKey)
            isDeleting = false
        } catch {
            isDeleting = false
            errorMessage = "Could not delete broker account: \(error.localizedDescription)"
        }
    }

    private func deleteConfirmationTitle(_ account: BrokerAccountResponse) -> String {
        isConnectedKrakenAccount(account)
            ? "Delete Kraken Connection?"
            : "Remove manual account \(account.preferredDisplayName)?"
    }

    private func deleteConfirmationAction(_ account: BrokerAccountResponse) -> String {
        isConnectedKrakenAccount(account) ? "Delete Connection" : "Remove Manual Account"
    }

    private func deleteConfirmationMessage(_ account: BrokerAccountResponse) -> String {
        let name = account.preferredDisplayName
        let suffix = (account.brokerConnectionId ?? account.accountId).suffix(8)
        if isConnectedKrakenAccount(account) {
            return "This removes the saved Kraken API credentials for \(name) (ID …\(suffix)) and stops future synchronization. Historical trading records remain. Reconnecting requires entering credentials again."
        }
        return ManualAccountIdentityPolicy.removalMessage(name: name)
    }

    private func renameAccount(_ account: BrokerAccountResponse) async {
        guard !isRenaming else { return }

        let cleanName = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return }

        do {
            isRenaming = true
            errorMessage = nil
            _ = try await APIService.shared.renameBrokerAccount(
                accountId: account.id,
                displayName: cleanName,
                accessToken: accessToken
            )
            accountPendingRename = nil
            APIRefreshGate.shared.reset(refreshKey)
            await loadAccounts(force: true)
            isRenaming = false
        } catch {
            isRenaming = false
            errorMessage = "Could not save account name: \(error.localizedDescription)"
        }
    }

    private func isConnectedKrakenAccount(_ account: BrokerAccountResponse) -> Bool {
        guard account.brokerConnectionId != nil,
              account.connectionMode?.lowercased() == "api" else {
            return false
        }

        return BrokerPreset.from(account.broker) == .kraken
            || BrokerPreset.from(account.platform) == .kraken
    }

    private func setParticipation(
        _ account: BrokerAccountResponse,
        state: String
    ) async {
        do {
            let updated = try await APIService.shared.updateBrokerAccountParticipation(
                accountId: account.id,
                state: state,
                accessToken: accessToken
            )
            if let index = accounts.firstIndex(where: { $0.id == updated.id }) {
                accounts[index] = updated
            }
        } catch {
            errorMessage = "Could not update account participation: \(error.localizedDescription)"
        }
    }

    private func participationLabel(_ account: BrokerAccountResponse) -> String {
        switch account.normalizedParticipationState {
        case "ignored": return "Ignored"
        case "available": return "Available"
        default: return "Selected for workspace"
        }
    }

    private func participationColor(_ account: BrokerAccountResponse) -> Color {
        switch account.normalizedParticipationState {
        case "ignored": return AppTheme.secondaryText
        case "available": return AppTheme.gold
        default: return .green
        }
    }

    private func connectionLabel(_ account: BrokerAccountResponse) -> String {
        if account.sourceMode?.lowercased() == "manual" { return "Manually maintained" }
        switch account.connectionMode?.lowercased() {
        case "api":
            return "API • \(account.connectionStatus ?? "connected")"
        case "local_agent":
            return "Local agent • \(account.connectionStatus ?? "unknown")"
        case "legacy_unresolved":
            return "Legacy • unresolved"
        case "gateway":
            return "Gateway • \(account.connectionStatus ?? "connected")"
        default:
            return "Manually maintained"
        }
    }

    private func detailGrid(_ rows: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(rows.indices, id: \.self) { index in
                HStack {
                    Text(rows[index].0)
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)

                    Spacer()

                    Text(rows[index].1)
                        .font(.caption.bold())
                        .foregroundStyle(AppTheme.primaryText)
                }
            }
        }
    }

    private func formatMoney(_ value: Double?) -> String {
        guard let value else { return "--" }
        return String(format: "%@%.2f", value >= 0 ? "$" : "-$", abs(value))
    }
}

// MARK: - Broker Account Detail Sheet

private struct BrokerAccountDetailSheet: View {
    let account: BrokerAccountResponse
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    
    private var broker: BrokerPreset {
        BrokerPreset.from(account.broker)
        ?? BrokerPreset.from(account.platform)
        ?? .aquaFunding
    }
    
    private var title: String {
        account.preferredDisplayName
    }
    
    var body: some View {
        NavigationStack {
            AppBackground {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        BrokerAccountCard(account: account)
                        accountIdentityCard
                        accountMetricsCard
                        accountRulesCard
                        actionCard
                    }
                    .padding()
                }
            }
            .navigationTitle("Account Details")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                    .foregroundStyle(AppTheme.secondaryText)
                }
            }
        }
    }
    
    private var accountIdentityCard: some View {
        sectionCard("Identity", systemImage: "person.text.rectangle") {
            detailRow("Name", title)
            detailRow("Broker", broker.displayName)
            detailRow("Class", broker.accountClass.displayName)
            detailRow("Mode", account.accountMode)
            detailRow("Type", account.accountType)
            detailRow("Last 4", ManualAccountIdentityPolicy.lastFour(account.accountNumber))
            detailRow("Status", account.accountStatus ?? "active")
        }
    }
    
    private var accountMetricsCard: some View {
        sectionCard("Balances", systemImage: "dollarsign.circle.fill") {
            detailRow("Starting", formatMoney(account.startingBalance))
            detailRow("Balance", formatMoney(account.balance))
            detailRow("Broker Equity", formatMoney(account.brokerReportedEquity))
            detailRow("Buying Power", formatMoney(account.buyingPower))
            detailRow("Cash", formatMoney(account.cashBalance))
            detailRow("Available", formatMoney(account.availableFunds))
        }
    }
    
    private var accountRulesCard: some View {
        sectionCard(broker.isPropFirm ? "Prop Rules" : "Account Rules", systemImage: "shield.lefthalf.filled") {
            if broker.isPropFirm {
                detailRow("Prop Firm", account.propFirmName)
                detailRow("Model", account.propModel)
                detailRow("Daily DD Limit", formatMoney(account.dailyDrawdownLimit))
                detailRow("Max DD Limit", formatMoney(account.maxDrawdownLimit))
                detailRow("Daily DD Left", formatMoney(account.dailyDrawdownRemaining))
                detailRow("Max DD Left", formatMoney(account.maxDrawdownRemaining))
                detailRow("Profit Target", formatMoney(account.profitTarget))
                detailRow("Target Left", formatMoney(account.profitTargetRemaining))
                detailRow("Payout Target", formatMoney(account.payoutTarget))
            } else if broker.isCryptoExchange {
                Text("Crypto exchange account. No prop-firm drawdown rules should be attached.")
                    .font(AppTheme.captionFont)
                    .foregroundStyle(AppTheme.secondaryText)
            } else {
                Text("Brokerage account. Cash/margin rules apply. Prop-firm drawdown rules should not be attached.")
                    .font(AppTheme.captionFont)
                    .foregroundStyle(AppTheme.secondaryText)
            }
        }
    }
    
    private var actionCard: some View {
        sectionCard("Actions", systemImage: "slider.horizontal.3") {
            Button {
                onEdit()
            } label: {
                Label("Edit Account", systemImage: "pencil")
                    .font(.headline.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            .foregroundStyle(AppTheme.deepBlack)
            .background(AppTheme.gold)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            
            if account.canRemoveManualAccount {
              Button {
                  onDelete()
              } label: {
                Label("Remove Manual Account", systemImage: "trash")
                    .font(.headline.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .background(.red.opacity(0.75))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            } else {
                Text("Connected accounts use their broker connection lifecycle. A Chase account action cannot close a broker position.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
    
    private func sectionCard<Content: View>(
        _ title: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(AppTheme.headlineFont)
                .foregroundStyle(AppTheme.softGold)
            
            content()
        }
        .appCard()
    }
    
    private func detailRow(_ title: String, _ value: String?) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(AppTheme.secondaryText)
            
            Spacer()
            
            Text(value?.isEmpty == false ? value! : "--")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.primaryText)
                .multilineTextAlignment(.trailing)
        }
    }
    
    private func detailGrid(_ rows: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(rows.indices, id: \.self) { index in
                HStack {
                    Text(rows[index].0)
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                    
                    Spacer()
                    
                    Text(rows[index].1)
                        .font(.caption.bold())
                        .foregroundStyle(AppTheme.primaryText)
                }
            }
        }
    }
    
    private func formatMoney(_ value: Double?) -> String {
        guard let value else { return "--" }
        
        return String(
            format: "%@%.2f",
            value >= 0 ? "$" : "-$",
            abs(value)
        )
    }
}

#Preview {
    NavigationStack {
        BrokerAccountsView(accessToken: "dummy-access-token")
    }
}
