//
//  BrokerManagementPanel.swift
//  ChaseINGreen
//
//  By: Otis Young II
// --------------------------------------------------------------
// PURPOSE
// --------------------------------------------------------------
// ✅ Bat Cave broker management panel
// ✅ Each broker/company keeps its own connection architecture
// ✅ Aqua official API key is primary; legacy access remains Admin-only
// ✅ Match-Trader remains Aqua Funding's platform provider
// ✅ Trade The Pool remains isolated from Aqua Funding
// ✅ IBKR keeps its official session/gateway architecture
// ✅ ChaseINGreen remains the unified portfolio and Trader OS layer
//
// IMPORTANT RULES
// --------------------------------------------------------------
// ✅ No Match-Trader server URL appears in Swift
// ✅ No broker ID appears in Swift
// ✅ No access-token field appears in the user interface
// ✅ No refresh-token field appears in the user interface
// ✅ No tradingApiToken appears in Swift
// ✅ Aqua credentials are never reused for Trade The Pool
// ✅ Other brokers receive their own adapters
// ✅ No live orders are placed from this view
// --------------------------------------------------------------

import SwiftUI

struct BrokerManagementPanel: View {

    private enum AquaCredentialField: Hashable {
        case username
        case password
    }

    let selectedSymbol: String
    let accessToken: String
    let focusedProvider: String?
    let focusedAccountID: String?
    let onProviderSelected: (String) -> Void
    let onAccountSelected: (String, String, String) -> Void
    let onConnectionDisconnected: (String, String) -> Void
    let onSyncComplete: () async -> Void

    @State private var canUseOfficialAqua = false
    @State private var canUseLegacyAqua = false
    @State private var chosenLane: BrokerLane?
    private var selectedLane: BrokerLane { chosenLane ?? BrokerLane.allCases.first { $0.providerIdentity.caseInsensitiveCompare(focusedProvider ?? "") == .orderedSame || $0.rawValue.caseInsensitiveCompare(focusedProvider ?? "") == .orderedSame } ?? .aqua }
    @Environment(\.scenePhase) private var scenePhase

    @State private var canEnrollIBKR = false
    @State private var ibkrReceiverURL = ""
    @State private var ibkrEnrollmentReview: IBKREnrollmentDescription?
    @State private var ibkrEnrollmentBusy = false
    @State private var ibkrEnrollmentStatus: String?
    @State private var ibkrClaimCode = ""
    @State private var ibkrClaimReview: IBKRMachineClaimReview?
    @State private var ibkrKnownConnections: [IBKROwnerConnectionSummary] = []

    // MARK: - Aqua Funding Login

    @State private var aquaUsername = ""
    @State private var aquaPassword = ""
    @State private var aquaAccountLabel = ""
    @FocusState private var focusedAquaCredential: AquaCredentialField?
    @FocusState private var focusedKrakenField: String?

    @State private var aquaConnection: MatchTraderConnectionFeatures?
    @State private var selectedAquaAccountId: String?
    @State private var aquaSyncedAccounts: [BrokerAccountResponse] = []
    @State private var aquaBalanceHealth: [MatchTraderBalanceHealthFeatures] = []
    @State private var didRestoreAquaConnection = false
    @State private var showAquaReconnectForm = false

    // Kraken credentials are submitted once, then only connection IDs are
    // used for normal synchronization.
    @ObservedObject private var krakenDraft = KrakenConnectionDraft.shared
    private func draftBinding(_ field: KrakenConnectionDraft.Field) -> Binding<String> {
        Binding(get: {
            switch field {
            case .name: return krakenDraft.name
            case .classification: return krakenDraft.classification
            case .key: return krakenDraft.key
            case .secret: return krakenDraft.secret
            }
        }, set: { krakenDraft.update(field, $0) })
    }
    @State private var krakenChecks: [String: String] = [:]
    @State private var canInspectKraken = false
    @State private var krakenConnections: [KrakenConnectionSummary] = []
    @State private var krakenConnectionPendingRename: KrakenConnectionSummary?
    @State private var krakenConnectionPendingDelete: KrakenConnectionSummary?
    @State private var krakenRenameText = ""

    // MARK: - UI State

    @State private var isWorking = false
    @State private var statusMessage: String?
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            if canUseOfficialAqua {
                AquaConnectionLink(title: "Aqua official API key — read-only", onRosterChanged: onSyncComplete)
            }
            lanePicker
            activeLane

            if let statusMessage, errorMessage == nil {
                statusBanner(
                    message: statusMessage,
                    systemImage: AquaAPIIntake.failedStatus(statusMessage) ? "exclamationmark.triangle.fill" : "checkmark.circle.fill",
                    color: AquaAPIIntake.failedStatus(statusMessage) ? .red : .green
                )
            }

            if let errorMessage {
                statusBanner(
                    message: errorMessage,
                    systemImage: "exclamationmark.triangle.fill",
                    color: .red
                )
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.gray.opacity(0.25), lineWidth: 1)
        }
        .task {
            if let user = try? await APIService.shared.fetchCurrentUser(accessToken: accessToken, forceRefresh: false) {
                canUseOfficialAqua = !user.isBanned && (user.isGold || user.isAdmin || user.isSecret)
                canUseLegacyAqua = !user.isBanned && user.isAdmin
                canInspectKraken = !user.isBanned && (user.isGold || user.isAdmin || user.isSecret)
            }
        }
        .task(id: selectedLane) {
            switch selectedLane {
            case .aqua: break // Official API intake never restores a legacy password session.
            case .kraken: await loadKrakenConnections()
            default: break
            }
        }
        .onAppear {
            krakenDraft.expireIfNeeded()
            KrakenDraftPrivacyShield.shared.install()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { krakenDraft.expireIfNeeded() }
        }
        .alert(
            "Rename Kraken connection",
            isPresented: Binding(
                get: { krakenConnectionPendingRename != nil },
                set: { if !$0 { krakenConnectionPendingRename = nil } }
            )
        ) {
            TextField("Connection name", text: $krakenRenameText)
            Button("Save") {
                guard let connection = krakenConnectionPendingRename else { return }
                Task { await renameKrakenConnection(connection) }
            }
            .disabled(krakenRenameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {
                krakenConnectionPendingRename = nil
            }
        } message: {
            Text("Only this stable connection ID is renamed. Credentials and history are unchanged.")
        }
        .confirmationDialog(
            "Delete Kraken Connection?",
            isPresented: Binding(
                get: { krakenConnectionPendingDelete != nil },
                set: { if !$0 { krakenConnectionPendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Connection", role: .destructive) {
                guard let connection = krakenConnectionPendingDelete else { return }
                Task { await disconnectKrakenConnection(connection) }
            }
            Button("Cancel", role: .cancel) {
                krakenConnectionPendingDelete = nil
            }
        } message: {
            if let connection = krakenConnectionPendingDelete {
                Text("This removes the saved Kraken API credentials and stops future synchronization for \(krakenDisplayName(connection)) (ID …\(connection.connectionId.suffix(8))). History stays linked to the old ID. This does not cancel Kraken orders or revoke the key. Verify saved links first.")
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()

                Button("Done") {
                    focusedAquaCredential = nil
                    focusedKrakenField = nil
                }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(
                "Broker Management",
                systemImage: "building.columns.fill"
            )
            .font(.title2.bold())
            .foregroundStyle(AppTheme.softGold)

            Text(
                "Connect each account through its own official broker flow. "
                + "ChaseINGreen combines the accounts afterward for portfolio analysis, "
                + "Trader OS, coaching, risk controls, calendars, and performance comparisons."
            )
            .font(.caption)
            .foregroundStyle(AppTheme.secondaryText)
        }
    }

    // MARK: - Lane Picker

    private var lanePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(BrokerLane.allCases) { lane in
                    Button {
                        chosenLane = lane
                        onProviderSelected(lane.providerIdentity)
                        clearMessages()
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(statusColor(for: lane))
                                .frame(width: 9, height: 9)

                            Text(lane.title)
                                .font(.caption.bold())
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            selectedLane == lane
                                ? AppTheme.softGold.opacity(0.18)
                                : Color.secondary.opacity(0.08)
                        )
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Active Lane

    @ViewBuilder
    private var activeLane: some View {
        switch selectedLane {
        case .aqua:
            aquaLane

        case .tradeThePool:
            tradeThePoolLane

        case .ibkr:
            ibkrLane

        case .kraken:
            krakenLane

        case .robinhood:
            robinhoodLane

        case .webull,
             .fidelity,
             .tradeStation:
            comingSoonLane(selectedLane)
        }
    }

    // MARK: - Robinhood

    private var robinhoodLane: some View {
        brokerCard(
            title: "Robinhood",
            subtitle: "Official Crypto API · Read-only connection",
            systemImage: "link.circle"
        ) {
            Text("Crypto account buying power, holdings, order/execution history, quotes and supported pairs.")
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)
            Text("Execution through Chase: Disabled")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.softGold)
            NavigationLink {
                RobinhoodConnectionView(accessToken: accessToken)
            } label: {
                Label("Connect / Manage Connection", systemImage: "link")
            }
            .buttonStyle(.bordered)
            Text("Open connection status and setup. No account history is required to connect.")
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)
        }
    }

    // MARK: - Aqua Funding

    private var aquaLane: some View {
        brokerCard(title: "Aqua Funding", subtitle: "Official Trader API · Read-only connection", systemImage: "waveform.path.ecg") {
            Text("Use an official Trader API key. Validation verifies the account and supported reads; it does not authorize execution.")
                .font(.caption).foregroundStyle(AppTheme.secondaryText)
            if canUseOfficialAqua {
                AquaConnectionLink(title: "Connect / manage API key", onRosterChanged: onSyncComplete)
                    .buttonStyle(.borderedProminent)
            } else {
                Text("API-key onboarding requires existing Secret/Admin access. Existing account history remains available.")
                    .font(.caption)
            }
            if canUseLegacyAqua {
                DisclosureGroup("Admin · existing legacy connection") {
                    Button("Check legacy password session") {
                        Task { await restoreAquaConnection() }
                    }.disabled(didRestoreAquaConnection)
                    legacyAquaLane
                }
            }
            Text("Execution through Chase: Disabled").font(.caption.bold())
        }
    }

    private var legacyAquaLane: some View {
        brokerCard(
            title: "Aqua Funding",
            subtitle: "Aqua Funding is the broker/company. Match-Trader is the platform provider used by this connection.",
            systemImage: "waveform.path.ecg"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                architectureNotice(
                    title: "Aqua Funding connection",
                    message: "Enter only the same username or email and password used for your Aqua Funding Match-Trader account. Platform URLs, broker IDs, cookies, and trading tokens stay inside the ChaseINGreen backend."
                )

                if aquaConnection == nil || showAquaReconnectForm {
                    credentialTextField(
                    "Aqua Funding / Match-Trader Email",
                    text: $aquaUsername
                )
                .focused(
                    $focusedAquaCredential,
                    equals: .username
                )
                .submitLabel(.next)
                .onSubmit {
                    focusedAquaCredential = .password
                }

                secureCredentialField(
                    "Aqua Funding / Match-Trader Password",
                    text: $aquaPassword
                )
                .focused(
                    $focusedAquaCredential,
                    equals: .password
                )
                .submitLabel(.done)
                .onSubmit {
                    focusedAquaCredential = nil
                }
                .onChange(of: aquaPassword) { oldValue, newValue in
                    let looksLikeAutoFillOrPaste = (
                        oldValue.isEmpty
                        && newValue.count > 1
                        && !aquaUsername.isEmpty
                    )

                    if looksLikeAutoFillOrPaste {
                        focusedAquaCredential = nil
                    }
                }

                input(
                    "Account Label Optional",
                    text: $aquaAccountLabel
                )

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        aquaConnectionButtons
                    }

                    VStack(spacing: 10) {
                        aquaConnectionButtons
                    }
                }

                } else {
                    Label(
                        "Session saved — no password needed",
                        systemImage: "lock.shield.fill"
                    )
                    .font(.caption.bold())
                    .foregroundStyle(.green)

                    Text(
                        "ChaseINGreen refreshes Aqua automatically and keeps private session data in the backend. Reconnect only if Aqua revokes the saved session."
                    )
                    .font(.caption2)
                    .foregroundStyle(AppTheme.secondaryText)

                    Button("Reconnect with Password") {
                        showAquaReconnectForm = true
                        focusedAquaCredential = .username
                    }
                    .buttonStyle(.bordered)
                }

                if let connection = aquaConnection {
                    aquaConnectionCard(connection)
                }
            }
        }
    }

    private func connectAqua() async throws {
        focusedAquaCredential = nil

        let cleanUsername = AquaLoginCredentialPolicy.username(aquaUsername)

        // Passwords are opaque credentials. Do not trim or normalize them;
        // leading/trailing whitespace may be part of the real Aqua password.
        let submittedPassword = AquaLoginCredentialPolicy.password(aquaPassword)

        guard !cleanUsername.isEmpty else {
            throw BrokerManagementError.validation(
                "Enter your Aqua Funding username or email."
            )
        }

        guard let submittedPassword else {
            throw BrokerManagementError.validation(
                "Enter your Aqua Funding password."
            )
        }

        let result = try await APIService.shared.loginMatchTrader(
            MatchTraderLoginRequest(
                login: cleanUsername,
                password: submittedPassword,
                broker: "Aqua Funding",
                accountLabel: normalizedOptional(aquaAccountLabel)
            ),
            accessToken: accessToken
        )

        guard result.success != false else {
            throw BrokerManagementError.connection(
                result.summary
                    ?? result.headline
                    ?? "Aqua Funding connection failed."
            )
        }

        aquaConnection = result.connection
        aquaSyncedAccounts = []
        aquaBalanceHealth = []

        let returnedAccounts = result.connection?.accounts ?? []
        let returnedAccountIds = Set(
            returnedAccounts.compactMap {
                $0.tradingAccountId
                    ?? $0.accountUUID
                    ?? $0.accountName
            }
        )

        if selectedAquaAccountId == nil
            || !returnedAccountIds.contains(selectedAquaAccountId ?? "") {
            selectedAquaAccountId = returnedAccounts.first.flatMap {
                $0.tradingAccountId
                    ?? $0.accountUUID
                    ?? $0.accountName
            }
        }

        aquaPassword = ""
        showAquaReconnectForm = false

        let connectedMessage = result.summary
            ?? result.headline
            ?? "Aqua Funding connected."

        statusMessage = connectedMessage
            + " Open Aqua Trader when you are ready to load live accounts and positions."

        await onSyncComplete()
    }

    @MainActor
    private func restoreAquaConnection() async {
        guard !didRestoreAquaConnection else {
            return
        }

        didRestoreAquaConnection = true

        do {
            let health = try await APIService.shared
                .fetchMatchTraderAuthHealth(
                    accessToken: accessToken
                )

            guard selectedLane == .aqua, canUseLegacyAqua else { return }
            guard health.sessionReady, !AquaAPIIntake.failedStatus(health.message ?? ""),
                  let connection = health.connection else {
                statusMessage = nil
                errorMessage = "Legacy session unavailable. For an official API connection use Connect / manage API key."
                return
            }
            aquaConnection = connection

            let restoredAccounts = connection.accounts
                ?? health.accounts
                ?? []

            selectedAquaAccountId = restoredAccounts.first.flatMap {
                $0.tradingAccountId
                    ?? $0.accountUUID
                    ?? $0.accountName
            }

            statusMessage = health.message
                ?? "Aqua Funding connection restored."
        } catch {
            guard selectedLane == .aqua else { return }
            statusMessage = nil
            errorMessage = "Legacy session check failed. Official API connections use their own verification."
        }
    }

    @ViewBuilder
    private var aquaConnectionButtons: some View {
        brokerButton(
            aquaConnection == nil
                ? "Connect Aqua Funding"
                : "Reconnect Aqua Funding"
        ) {
            try await connectAqua()
        }
    }

    @MainActor
    private func syncAquaAccounts(
        accountId: String?
    ) async throws {
        let result = try await APIService.shared.syncMatchTraderAccounts(
            MatchTraderSyncRequest(
                broker: "Aqua Funding",
                accountId: accountId,
                symbols: [selectedSymbol.uppercased()]
            ),
            accessToken: accessToken
        )

        guard result.success != false else {
            throw BrokerManagementError.connection(
                result.summary
                    ?? result.headline
                    ?? "Aqua Funding account sync failed."
            )
        }

        mergeSyncedAccounts(result.accounts ?? [])
        mergeBalanceHealth(result.balanceHealth ?? [])

        statusMessage = result.summary
            ?? result.headline
            ?? "Aqua Funding account data synchronized."

        await onSyncComplete()
    }

    @MainActor
    private func mergeSyncedAccounts(
        _ updates: [BrokerAccountResponse]
    ) {
        for account in updates {
            if let index = aquaSyncedAccounts.firstIndex(
                where: { $0.accountId == account.accountId }
            ) {
                aquaSyncedAccounts[index] = account
            } else {
                aquaSyncedAccounts.append(account)
            }
        }
    }

    @MainActor
    private func mergeBalanceHealth(
        _ updates: [MatchTraderBalanceHealthFeatures]
    ) {
        for health in updates {
            if let index = aquaBalanceHealth.firstIndex(
                where: { $0.accountId == health.accountId }
            ) {
                aquaBalanceHealth[index] = health
            } else {
                aquaBalanceHealth.append(health)
            }
        }
    }

    @ViewBuilder
    private func aquaConnectionCard(
        _ connection: MatchTraderConnectionFeatures
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()

            HStack {
                TimelineView(.periodic(from: .now, by: 15)) { context in
                    let status = AquaSessionReadinessPolicy.displayStatus(authenticated: connection.authenticated,
                        tokenExpired: connection.tokenExpired, expiresAt: connection.expiresAt, now: context.date)
                    Label(status, systemImage: "shield")
                        .font(.caption.bold())
                        .foregroundStyle(status == "Authenticated session" ? Color.green : AppTheme.softGold)
                }

                Spacer()

                if let accountCount = connection.accountCount {
                    Text("\(accountCount) session-discovered account\(accountCount == 1 ? "" : "s")")
                        .font(.caption.bold())
                        .foregroundStyle(AppTheme.secondaryText)
                }
            }

            if let email = connection.email,
               !email.isEmpty {
                infoRow(
                    title: "Login",
                    value: email
                )
            }

            if let expiresAt = connection.expiresAt,
               !expiresAt.isEmpty {
                infoRow(
                    title: "Session expires",
                    value: formattedConnectionDate(expiresAt)
                )
            }

            if connection.tokenExpired == true {
                Text("The Aqua Funding session needs to be refreshed.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            if (connection.accountCount ?? 0) > 0 {
                architectureNotice(
                    title: "Accounts kept out of this connection card",
                    message: "Open the dedicated Aqua Live Activity trader to see active accounts, browse the full account list, and manage broker-confirmed positions."
                )
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func aquaAccountRow(
        _ account: MatchTraderConnectedAccount
    ) -> some View {
        let accountId = account.tradingAccountId
            ?? account.accountUUID
            ?? account.accountName
            ?? account.id

        let isSelected = selectedAquaAccountId == accountId

        return Button {
            selectedAquaAccountId = accountId
            onAccountSelected(
                "Aqua Funding",
                accountId,
                account.accountName ?? accountId
            )
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(
                    systemName: isSelected
                        ? "checkmark.circle.fill"
                        : "circle"
                )
                .foregroundStyle(
                    isSelected
                        ? AppTheme.softGold
                        : AppTheme.secondaryText
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(
                        account.accountName
                            ?? account.tradingAccountId
                            ?? "Aqua Funding Account"
                    )
                    .font(.caption.bold())
                    .foregroundStyle(AppTheme.primaryText)

                    if let offerName = account.offerName,
                       !offerName.isEmpty {
                        Text(offerName)
                            .font(.caption2)
                            .foregroundStyle(AppTheme.secondaryText)
                    }

                    if let systemName = account.systemName,
                       !systemName.isEmpty {
                        Text("Platform: \(systemName)")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.secondaryText)
                    }

                    if let accountType = account.accountType,
                       !accountType.isEmpty {
                        Text(
                            [
                                accountType.capitalized,
                                account.group,
                                account.leverage.map { "1:\(Int($0))" }
                            ]
                            .compactMap { $0 }
                            .joined(separator: " • ")
                        )
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                    }

                    if let initialDeposit = account.initialDeposit {
                        Text(
                            "Initial balance: "
                            + initialDeposit.formatted(
                                .currency(code: "USD")
                            )
                        )
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryText)
                    }
                }

                Spacer()

                connectionBadge(
                    isReady: account.authenticatedForTrading == true
                )
            }
            .padding()
            .background(
                isSelected
                    ? AppTheme.softGold.opacity(0.10)
                    : Color.secondary.opacity(0.05)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    private var selectedAquaSyncedAccount: BrokerAccountResponse? {
        guard let selectedAquaAccountId else {
            return aquaSyncedAccounts.first
        }

        return aquaSyncedAccounts.first {
            $0.accountId == selectedAquaAccountId
                || $0.accountNumber == selectedAquaAccountId
        }
    }

    private var selectedAquaBalanceHealth: MatchTraderBalanceHealthFeatures? {
        guard let selectedAquaAccountId else {
            return aquaBalanceHealth.first
        }

        return aquaBalanceHealth.first {
            $0.accountId == selectedAquaAccountId
        }
    }

    private func aquaAccountControlCard(
        health: MatchTraderBalanceHealthFeatures,
        account: BrokerAccountResponse?
    ) -> some View {
        let currency = account?.currency ?? "USD"
        let riskColor = aquaRiskColor(health.riskLevel)

        return VStack(alignment: .leading, spacing: 14) {
            Divider()

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    aquaRiskHeading(health: health, color: riskColor)
                    Spacer(minLength: 12)
                    aquaTradingPermission(health, color: riskColor)
                }

                VStack(alignment: .leading, spacing: 10) {
                    aquaRiskHeading(health: health, color: riskColor)
                    aquaTradingPermission(health, color: riskColor)
                }
            }

            LazyVGrid(
                columns: [
                    GridItem(
                        .adaptive(minimum: 125, maximum: 220),
                        spacing: 10
                    )
                ],
                spacing: 10
            ) {
                aquaMetric(
                    "Balance",
                    currencyValue(health.balance, code: currency)
                )
                aquaMetric(
                    "Equity",
                    currencyValue(health.equity, code: currency)
                )
                aquaMetric(
                    "Available Funds",
                    currencyValue(health.freeMargin, code: currency)
                )
                aquaMetric(
                    "Open P/L",
                    signedCurrencyValue(health.openPnl, code: currency),
                    color: pnlColor(health.openPnl)
                )
                aquaMetric(
                    "Today P/L",
                    signedCurrencyValue(health.todayPnl, code: currency),
                    color: pnlColor(health.todayPnl)
                )
                aquaMetric(
                    "Margin Used",
                    currencyValue(health.margin, code: currency)
                )
                aquaMetric(
                    "Equity Buffer",
                    percentValue(health.equityBufferPercent)
                )

                if let riskScore = health.riskScore {
                    aquaMetric(
                        "Risk Score",
                        "\(riskScore) / 100",
                        color: riskColor
                    )
                }

                if let startingBalance = account?.startingBalance {
                    aquaMetric(
                        "Starting Balance",
                        currencyValue(startingBalance, code: currency)
                    )
                }

                if let profitTargetRemaining = account?.profitTargetRemaining {
                    aquaMetric(
                        "Eval Target Left",
                        currencyValue(
                            profitTargetRemaining,
                            code: currency
                        ),
                        color: profitTargetRemaining > 0
                            ? AppTheme.softGold
                            : .green
                    )
                }

                if let payoutTarget = account?.payoutTarget {
                    aquaMetric(
                        "Payout Target",
                        currencyValue(payoutTarget, code: currency),
                        color: AppTheme.softGold
                    )
                }

                if health.dailyDrawdownRemaining != nil {
                    aquaMetric(
                        "Daily DD Room",
                        currencyValue(
                            health.dailyDrawdownRemaining,
                            code: currency
                        ),
                        color: drawdownColor(
                            health.dailyDrawdownRemaining
                        )
                    )
                }

                if health.maxDrawdownRemaining != nil {
                    aquaMetric(
                        "Max DD Room",
                        currencyValue(
                            health.maxDrawdownRemaining,
                            code: currency
                        ),
                        color: drawdownColor(
                            health.maxDrawdownRemaining
                        )
                    )
                }
            }

            if let suggestedRisk = health.suggestedMaxTradeRisk,
               suggestedRisk > 0 {
                Label(
                    "Current risk ceiling: "
                        + currencyValue(suggestedRisk, code: currency)
                        + " per trade"
                        + suggestedRiskPercentText(health),
                    systemImage: "shield.lefthalf.filled"
                )
                .font(.caption.bold())
                .foregroundStyle(AppTheme.softGold)
            }

            Text(
                health.summary
                    ?? "Risk guidance is based on the latest synchronized account snapshot."
            )
            .font(.caption2)
            .foregroundStyle(AppTheme.secondaryText)

            if let account {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        accountIdentityBadges(account)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        accountIdentityBadges(account)
                    }
                }
            }
        }
        .padding()
        .background(riskColor.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(riskColor.opacity(0.22), lineWidth: 1)
        }
    }

    private func aquaRiskHeading(
        health: MatchTraderBalanceHealthFeatures,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Account Control")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.primaryText)

            Text(
                health.headline
                    ?? "Live account health synchronized."
            )
            .font(.caption2)
            .foregroundStyle(color)
        }
    }

    private func aquaTradingPermission(
        _ health: MatchTraderBalanceHealthFeatures,
        color: Color
    ) -> some View {
        Label(
            health.tradingAllowed == true
                ? "Risk gate open"
                : "New trades paused",
            systemImage: health.tradingAllowed == true
                ? "checkmark.shield.fill"
                : "hand.raised.fill"
        )
        .font(.caption2.bold())
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(color.opacity(0.10))
        .clipShape(Capsule())
    }

    private func aquaMetric(
        _ title: String,
        _ value: String,
        color: Color = AppTheme.primaryText
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)

            Text(value)
                .font(.caption.bold())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func accountIdentityBadges(
        _ account: BrokerAccountResponse
    ) -> some View {
        smallBadge(
            account.accountMode?.uppercased() ?? "ACCOUNT",
            color: account.accountMode?.lowercased() == "live"
                ? .orange
                : .blue
        )

        if let model = account.propModel,
           !model.isEmpty {
            smallBadge(model, color: AppTheme.softGold)
        }

        if let status = account.accountStatus,
           !status.isEmpty {
            smallBadge(status.capitalized, color: .green)
        }
    }

    private func smallBadge(
        _ text: String,
        color: Color
    ) -> some View {
        Text(text)
            .font(.caption2.bold())
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(color.opacity(0.10))
            .clipShape(Capsule())
    }

    private func currencyValue(
        _ value: Double?,
        code: String
    ) -> String {
        guard let value else {
            return "—"
        }

        return value.formatted(
            .currency(code: code)
                .precision(.fractionLength(2))
        )
    }

    private func signedCurrencyValue(
        _ value: Double?,
        code: String
    ) -> String {
        guard let value else {
            return "—"
        }

        let formatted = currencyValue(abs(value), code: code)
        return value > 0 ? "+\(formatted)" : value < 0 ? "-\(formatted)" : formatted
    }

    private func percentValue(
        _ value: Double?
    ) -> String {
        guard let value else {
            return "—"
        }

        return value.formatted(
            .number.precision(.fractionLength(1))
        ) + "%"
    }

    private func suggestedRiskPercentText(
        _ health: MatchTraderBalanceHealthFeatures
    ) -> String {
        guard let percent = health.suggestedMaxTradeRiskPercent else {
            return ""
        }

        return " (\(percentValue(percent)) of equity)"
    }

    private func aquaRiskColor(
        _ riskLevel: String?
    ) -> Color {
        switch riskLevel?.lowercased() {
        case "critical", "high":
            return .red
        case "medium":
            return .orange
        default:
            return .green
        }
    }

    private func pnlColor(
        _ value: Double?
    ) -> Color {
        guard let value else {
            return AppTheme.primaryText
        }

        return value > 0 ? .green : value < 0 ? .red : AppTheme.primaryText
    }

    private func drawdownColor(
        _ value: Double?
    ) -> Color {
        guard let value else {
            return AppTheme.primaryText
        }

        return value > 0 ? .green : .red
    }

    // MARK: - Trade The Pool

    private var tradeThePoolLane: some View {
        brokerCard(
            title: "Trade The Pool",
            subtitle: "Trade The Pool keeps its own login and account architecture. Aqua Funding credentials are never reused here.",
            systemImage: "person.2.wave.2.fill"
        ) {
            architectureNotice(
                title: "Separate broker adapter required",
                message: "Trade The Pool may use Google sign-in and a different account provider. Its login will be added only after the official TTP authentication flow is confirmed."
            )

            Text("Trade The Pool connection coming soon")
                .font(.headline.bold())
                .foregroundStyle(AppTheme.softGold)

            Text(
                "The lane is reserved now so TTP accounts, rules, balances, "
                + "positions, calendars, and performance remain separate from Aqua Funding."
            )
            .font(.caption)
            .foregroundStyle(AppTheme.secondaryText)
        }
    }

    // MARK: - IBKR

    private var ibkrEnrollmentControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            if canEnrollIBKR {
                Text("Machine enrollment approval").font(.headline)
                TextField("Request code shown on the bridge machine", text: $ibkrClaimCode)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: ibkrClaimCode) { _, _ in ibkrClaimReview = nil }
                Button("Review machine request") {
                    Task { @MainActor in
                        ibkrEnrollmentBusy = true
                        defer { ibkrEnrollmentBusy = false }
                        do {
                            let code = ibkrClaimCode.trimmingCharacters(in: .whitespacesAndNewlines)
                            async let review = APIService.shared.reviewIBKRMachineClaim(code: code)
                            async let existing = APIService.shared.ibkrOwnerConnectionInventory()
                            ibkrClaimReview = try await review
                            ibkrKnownConnections = try await existing
                            ibkrEnrollmentStatus = nil
                        } catch { ibkrEnrollmentStatus = "Machine request unavailable; no connection was created." }
                    }
                }.disabled(ibkrEnrollmentBusy || ibkrClaimCode.isEmpty)
                if let request = ibkrClaimReview {
                    Text("IBKR · \(request.ownership_type.uppercased()) · \(request.connection_name) · \(request.agent_label)")
                    if let replacement = request.replacement_connection_id {
                        Text("Credential replacement for \(replacement)")
                    } else {
                        Text("New connection")
                    }
                    Text("Existing IBKR connections:")
                    ForEach(ibkrKnownConnections, id: \.connection_id) { item in
                        Text("\(item.label) · \(item.ownership_type ?? "unknown") · \(item.agent_label ?? "unknown") · \(item.native_accounts.joined(separator: ", "))")
                    }
                    Button("Approve this machine request") {
                        Task { @MainActor in
                            ibkrEnrollmentBusy = true
                            defer { ibkrEnrollmentBusy = false }
                            do {
                                let id = try await APIService.shared.approveIBKRMachineClaim(request)
                                ibkrEnrollmentStatus = "Approved connection \(id). The bridge machine must claim its credential before expiry."
                                ibkrClaimReview = nil
                                ibkrClaimCode = ""
                            } catch { ibkrEnrollmentStatus = "Approval unavailable. Check connection inventory before retrying." }
                        }
                    }.disabled(ibkrEnrollmentBusy)
                }
            }
            if APIService.supportsLocalIBKREnrollment && canEnrollIBKR {
                Text("Owner development enrollment").font(.headline)
                SecureField("Local URL from Mac enrollment helper", text: $ibkrReceiverURL)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: ibkrReceiverURL) { _, _ in ibkrEnrollmentReview = nil }
                Button("Review Mac enrollment") {
                    Task { @MainActor in
                        ibkrEnrollmentBusy = true
                        defer { ibkrEnrollmentBusy = false }
                        do {
                            ibkrEnrollmentReview = try await APIService.shared.reviewLocalIBKREnrollment(url: ibkrReceiverURL)
                            ibkrEnrollmentStatus = nil
                        } catch { ibkrEnrollmentStatus = (error as? IBKREnrollmentError)?.localizedDescription ?? "Enrollment review unavailable." }
                    }
                }.disabled(ibkrEnrollmentBusy || ibkrReceiverURL.isEmpty)
                if let review = ibkrEnrollmentReview {
                    Text("\(review.connection_name) · \(review.agent_label) · \(review.ownership_type)")
                    Button("Confirm enrollment / retry delivery") {
                        Task { @MainActor in
                            ibkrEnrollmentBusy = true
                            defer { ibkrEnrollmentBusy = false }
                            do {
                                let id = try await APIService.shared.completeLocalIBKREnrollment(url: ibkrReceiverURL, expected: review)
                                ibkrEnrollmentStatus = "Delivered connection \(id). Check the Mac helper output."
                                ibkrEnrollmentReview = nil
                                ibkrReceiverURL = ""
                            } catch { ibkrEnrollmentStatus = (error as? IBKREnrollmentError)?.localizedDescription ?? "Enrollment unavailable; check the helper before retrying." }
                        }
                    }.disabled(ibkrEnrollmentBusy)
                }
                if let ibkrEnrollmentStatus { Text(ibkrEnrollmentStatus).font(.caption) }
            }
        }
    }

    private var ibkrLane: some View {
        brokerCard(
            title: "Interactive Brokers",
            subtitle: "IBKR uses its official session and gateway architecture. ChaseINGreen does not ask for an IBKR password here.",
            systemImage: "chart.line.uptrend.xyaxis"
        ) {
            architectureNotice(
                title: "Official IBKR session required",
                message: "Personal and OES Gateways run independently. Keep each local agent running; authenticate in the Gateway browser on that machine when required."
            )

            ibkrEnrollmentControls

            HStack(spacing: 10) {
                brokerButton("Check IBKR") {
                    let health = try await AppRefreshCoordinator.shared.ibkrHealth(
                        accessToken: accessToken
                    )

                    statusMessage = health.message
                        ?? "IBKR connection status checked."
                }

                brokerButton("Refresh Snapshot") {
                    let result = try await APIService.shared.fullSyncIBKR(
                        accessToken: accessToken
                    )

                    statusMessage = result.summary
                        ?? result.headline
                        ?? "IBKR sync attempted."

                    await onSyncComplete()
                }
            }
        }
        // Attach authorization to the visible IBKR card, not its initially empty controls.
        .task { canEnrollIBKR = await APIService.shared.canApproveIBKREnrollment() }
    }

    // MARK: - Kraken

    private var krakenLane: some View {
        brokerCard(
            title: "Kraken",
            subtitle: "Personal and Business accounts remain separate encrypted connections. Holdings reconcile into the shared Open Trades and Grouped P/L portfolio.",
            systemImage: "bitcoinsign.circle.fill"
        ) {
            architectureNotice(
                title: "Connection-authoritative security",
                message: "For existing accounts, verify saved links before registering again. ChaseINGreen encrypts it in the backend and uses only the connection ID afterward. Do not enable withdrawals on this key."
            )

            if canInspectKraken && !uniqueKrakenConnections.isEmpty {
                brokerButton("Verify saved Kraken links without deleting") {
                    let generation = AuthSessionCoordinator.shared.sessionGeneration
                    let selection = uniqueKrakenConnections
                    krakenChecks.removeAll()
                    do {
                        let result = try await APIService.shared.checkSavedKrakenLinks(
                            selection, token: accessToken, generation: generation)
                        guard AuthSessionCoordinator.shared.isCurrentSession(generation),
                              selection.map({ $0.id }) == uniqueKrakenConnections.map({ $0.id }) else { return }
                        krakenChecks = result
                    } catch {
                        guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
                        throw BrokerManagementError.validation("Saved-link verification unavailable. Keep the connections intact. No credentials changed.")
                    }
                }
                Text("Sync status describes the last portfolio refresh. A failed sync alone does not mean a bad key.")
                    .font(.caption)
            }
            ForEach(uniqueKrakenConnections) { connection in
                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        onAccountSelected(
                            "Kraken",
                            connection.connectionId,
                            krakenDisplayName(connection)
                        )
                    } label: {
                    HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(krakenDisplayName(connection))
                            .font(.subheadline.bold())
                            .foregroundStyle(AppTheme.primaryText)
                        Text((connection.ownershipType ?? "Type unknown").capitalized)
                            .font(.caption2)
                            .foregroundStyle(AppTheme.secondaryText)
                        Text(connection.status.uppercased())
                            .font(.caption2.bold())
                            .foregroundStyle(krakenConnectionStatusColor(connection))
                        Text("ID …\(connection.connectionId.suffix(8))")
                            .font(.caption2)
                            .foregroundStyle(AppTheme.secondaryText)
                    }
                    Spacer()
                    if focusedAccountID == connection.connectionId {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(AppTheme.softGold)
                    }
                    }
                    .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if canInspectKraken {
                        brokerButton("Check spot permissions and balances") {
                            let generation = AuthSessionCoordinator.shared.sessionGeneration
                            krakenChecks[connection.id] = nil
                            let result = try await APIService.shared.krakenReadiness(connection, token: accessToken, generation: generation)
                            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
                            krakenChecks[connection.id] = result
                        }
                        if let check = krakenChecks[connection.id] {
                            Text(check).font(.caption).privacySensitive().fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    HStack(spacing: 8) {
                    brokerButton("Rename") {
                        krakenRenameText = connection.connectionName
                        krakenConnectionPendingRename = connection
                    }
                    brokerButton("Sync") {
                        krakenChecks[connection.id] = nil
                        let result = try await APIService.shared.syncKrakenConnection(
                            connectionId: connection.connectionId,
                            accessToken: accessToken
                        )
                        statusMessage = result.positionsFound.map { "Kraken synchronized \($0) holding(s)." } ?? "Kraken responded. Holding count unavailable."
                        await loadKrakenConnections()
                        await onSyncComplete()
                    }
                    brokerButton("Delete") {
                        krakenConnectionPendingDelete = connection
                    }
                    }
                }
                .padding(10)
                .background(Color.secondary.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            Text("Add Kraken connection").font(.headline)
            Text("Display name").font(.subheadline.bold())
            TextField("", text: draftBinding(.name), prompt: Text("e.g. Kraken Trading").foregroundColor(.gray))
                .focused($focusedKrakenField, equals: "name")
                .submitLabel(.done)
                .onSubmit { focusedKrakenField = nil }
                .appInputCapitalization(.words).autocorrectionDisabled()
                .padding(12).foregroundStyle(.black).background(.white, in: RoundedRectangle(cornerRadius: 12))
            Text("Classification").font(.subheadline.bold())
            Picker("Classification", selection: draftBinding(.classification)) {
                Text("Personal").tag("personal")
                Text("Business").tag("business")
            }.pickerStyle(.segmented)
            Text("Classification does not change your display name or connection ID. The current Kraken service requires Personal or Business.")
                .font(.caption).foregroundStyle(.secondary)
            Text("API Key").font(.subheadline.bold())
            SecureField("", text: draftBinding(.key), prompt: Text("Paste Kraken API key").foregroundColor(.gray))
                .focused($focusedKrakenField, equals: "key")
                .submitLabel(.done)
                .onSubmit { focusedKrakenField = nil }
                .appInputCapitalization(.never).autocorrectionDisabled().privacySensitive()
                .padding(12).foregroundStyle(.black).background(.white, in: RoundedRectangle(cornerRadius: 12))
            Text("Private Key").font(.subheadline.bold())
            SecureField("", text: draftBinding(.secret), prompt: Text("Paste Kraken private key").foregroundColor(.gray))
                .focused($focusedKrakenField, equals: "secret")
                .submitLabel(.done)
                .onSubmit { focusedKrakenField = nil }
                .appInputCapitalization(.never).autocorrectionDisabled().privacySensitive()
                .padding(12).foregroundStyle(.black).background(.white, in: RoundedRectangle(cornerRadius: 12))
            Text("Draft stays in memory while you copy credentials. It clears after 15 minutes without editing, cancellation, logout or successful registration. Nothing is saved on this device.")
                .font(.caption).foregroundStyle(.secondary)
            if krakenDraft.expired { Text("Draft expired. Paste your credentials again.").foregroundStyle(.orange) }
            brokerButton("Register Kraken Connection") {
                krakenDraft.expireIfNeeded()
                guard krakenDraft.valid else {
                    throw BrokerManagementError.validation("Enter a display name, API key and private key.")
                }
                let revision = krakenDraft.revision
                let generation = AuthSessionCoordinator.shared.sessionGeneration
                do {
                    let response = try await APIService.shared.registerKrakenConnection(
                        KrakenConnectionCreateRequest(
                            connectionName: krakenDraft.name.trimmingCharacters(in: .whitespacesAndNewlines),
                            ownershipType: krakenDraft.classification,
                            apiKey: krakenDraft.key.trimmingCharacters(in: .whitespacesAndNewlines),
                            apiSecret: krakenDraft.secret.trimmingCharacters(in: .whitespacesAndNewlines)
                        ), accessToken: accessToken
                    )
                    guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
                    krakenDraft.registrationSucceeded(revision: revision)
                    statusMessage = "\(response.connection.connectionName) confirmed. Last saved status: \(response.connection.status)."
                    await loadKrakenConnections()
                } catch {
                    let failure = error as NSError
                    if failure.domain == "APIService", failure.code == 409 {
                        throw BrokerManagementError.validation("Kraken connection conflict. Check the existing account and Personal or Business selection before retrying.")
                    }
                    // Never render an arbitrary error body that might echo submitted credentials.
                    throw BrokerManagementError.validation("Registration was not confirmed. Your draft is retained. Check the API key/private key pair, Kraken API permissions and connectivity; check the connection list before retrying if the request timed out.")
                }
            }.disabled(!krakenDraft.valid)
            Button("Cancel and clear draft", role: .cancel) {
                krakenDraft.clear()
                clearMessages()
            }.disabled(isWorking)

        }
    }

    @MainActor
    private func loadKrakenConnections() async {
        krakenChecks.removeAll()
        do {
            krakenConnections = try await APIService.shared
                .fetchKrakenConnections(accessToken: accessToken).connections
        } catch {
            // Aqua and the rest of Broker Management remain usable when the
            // independent Kraken lane is unavailable.
            krakenConnections = []
        }
    }

    private var uniqueKrakenConnections: [KrakenConnectionSummary] {
        var seen = Set<String>()
        return krakenConnections.filter {
            $0.isActive
                && !["disconnected", "disabled"].contains($0.status.lowercased())
                && seen.insert($0.connectionId.lowercased()).inserted
        }
    }

    private func krakenDisplayName(_ connection: KrakenConnectionSummary) -> String {
        connection.displayName ?? "Kraken — \(connection.connectionName)"
    }

    private func krakenConnectionStatusColor(_ connection: KrakenConnectionSummary) -> Color {
        guard connection.isActive else { return .gray }
        switch connection.status.lowercased() {
        case "synced", "active", "ready", "connected": return .green
        case "authentication_error", "reauth_required", "failed": return .red
        default: return .orange
        }
    }

    @MainActor
    private func renameKrakenConnection(_ connection: KrakenConnectionSummary) async {
        do {
            let name = krakenRenameText.trimmingCharacters(in: .whitespacesAndNewlines)
            _ = try await APIService.shared.renameKrakenConnection(
                connectionId: connection.connectionId,
                name: name,
                accessToken: accessToken
            )
            krakenConnectionPendingRename = nil
            await loadKrakenConnections()
            statusMessage = "Kraken connection renamed."
            await onSyncComplete()
        } catch {
            errorMessage = "Could not rename Kraken connection: \(error.localizedDescription)"
        }
    }

    @MainActor
    private func disconnectKrakenConnection(_ connection: KrakenConnectionSummary) async {
        do {
            _ = try await APIService.shared.disconnectKrakenConnection(
                connectionId: connection.connectionId,
                accessToken: accessToken
            )
            krakenConnectionPendingDelete = nil
            await loadKrakenConnections()
            onConnectionDisconnected("kraken", connection.connectionId)
            statusMessage = "Kraken connection and saved credentials deleted. Historical records were preserved."
            await onSyncComplete()
        } catch {
            errorMessage = "Could not delete Kraken connection: \(error.localizedDescription)"
        }
    }

    // MARK: - Coming Soon

    private func comingSoonLane(
        _ lane: BrokerLane
    ) -> some View {
        brokerCard(
            title: lane.fullTitle,
            subtitle: "\(lane.fullTitle) will receive its own official connection and synchronization adapter.",
            systemImage: lane.systemImage
        ) {
            architectureNotice(
                title: "Dedicated architecture",
                message: "This broker will not reuse Aqua Funding, Match-Trader, Trade The Pool, or IBKR authentication."
            )

            Text("Coming soon")
                .font(.headline.bold())
                .foregroundStyle(AppTheme.softGold)

            Text(
                "The future adapter will provide broker-specific authentication, "
                + "account sync, balances, positions, quotes, rules, and execution permissions."
            )
            .font(.caption)
            .foregroundStyle(AppTheme.secondaryText)
        }
    }

    // MARK: - UI Helpers

    private func brokerCard<Content: View>(
        title: String,
        subtitle: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline.bold())
                .foregroundStyle(AppTheme.primaryText)

            Text(subtitle)
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)

            content()
        }
        .padding()
        .background(Color.secondary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func architectureNotice(
        title: String,
        message: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(title, systemImage: "lock.shield.fill")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.softGold)

            Text(message)
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.softGold.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func statusBanner(
        message: String,
        systemImage: String,
        color: Color
    ) -> some View {
        Label(message, systemImage: systemImage)
            .font(.caption)
            .foregroundStyle(color)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func infoRow(
        title: String,
        value: String
    ) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .font(.caption2.bold())
                .foregroundStyle(AppTheme.secondaryText)

            Spacer()

            Text(value)
                .font(.caption2)
                .foregroundStyle(AppTheme.primaryText)
                .multilineTextAlignment(.trailing)
        }
    }

    private func connectionBadge(
        isReady: Bool
    ) -> some View {
        Text(isReady ? "Ready" : "Limited")
            .font(.caption2.bold())
            .foregroundStyle(isReady ? Color.green : Color.orange)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                (isReady ? Color.green : Color.orange)
                    .opacity(0.10)
            )
            .clipShape(Capsule())
    }

    private func input(
        _ title: String,
        text: Binding<String>
    ) -> some View {
        TextField("", text: text, prompt: Text(title).foregroundColor(.gray))
            .autocorrectionDisabled()
            .appTextField()
    }

    private func credentialTextField(
        _ title: String,
        text: Binding<String>
    ) -> some View {
        TextField("", text: text, prompt: Text(title).foregroundColor(.gray))
            .textContentType(.username)
            .autocorrectionDisabled()
            .appTextField()
    }

    private func secureCredentialField(
        _ title: String,
        text: Binding<String>
    ) -> some View {
        SecureField("", text: text, prompt: Text(title).foregroundColor(.gray))
            .textContentType(.password)
            .autocorrectionDisabled()
            .privacySensitive()
            .appTextField()
    }

    private func brokerButton(
        _ title: String,
        action: @escaping () async throws -> Void
    ) -> some View {
        Button {
            Task {
                await run(action)
            }
        } label: {
            Text(isWorking ? "Working..." : title)
                .font(.caption.bold())
                .frame(maxWidth: .infinity)
                .padding()
                .background(AppTheme.softGold.opacity(0.18))
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(isWorking)
    }

    @MainActor
    private func run(
        _ action: () async throws -> Void
    ) async {
        isWorking = true
        clearMessages()

        defer {
            isWorking = false
        }

        do {
            try await action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func clearMessages() {
        statusMessage = nil
        errorMessage = nil
    }

    private func normalizedOptional(
        _ value: String
    ) -> String? {
        let clean = value.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        return clean.isEmpty ? nil : clean
    }

    private func formattedConnectionDate(
        _ rawValue: String
    ) -> String {
        let formatter = ISO8601DateFormatter()

        guard let date = formatter.date(from: rawValue) else {
            return rawValue
        }

        return date.formatted(
            date: .abbreviated,
            time: .shortened
        )
    }

    private func statusColor(
        for lane: BrokerLane
    ) -> Color {
        switch lane {
        case .aqua:
            return aquaConnection?.authenticated == true
                ? .green
                : .yellow

        case .ibkr,
             .tradeThePool:
            return .yellow

        case .kraken:
            return uniqueKrakenConnections.contains(where: { $0.isActive })
                ? .green
                : .gray

        case .webull,
             .fidelity,
             .robinhood,
             .tradeStation:
            return .gray
        }
    }
}

// MARK: - Broker Lanes

private enum BrokerLane: String, CaseIterable, Identifiable {
    case aqua
    case tradeThePool
    case ibkr
    case kraken
    case webull
    case fidelity
    case robinhood
    case tradeStation

    var id: String {
        rawValue
    }

    var providerIdentity: String {
        switch self {
        case .aqua: return "Aqua Funding"
        case .tradeThePool: return "Trade The Pool"
        case .ibkr: return "IBKR"
        case .kraken: return "Kraken"
        case .webull: return "Webull"
        case .fidelity: return "Fidelity"
        case .robinhood: return "Robinhood"
        case .tradeStation: return "TradeStation"
        }
    }

    var title: String {
        switch self {
        case .aqua:
            return "Aqua"

        case .tradeThePool:
            return "TTP"

        case .ibkr:
            return "IBKR"

        case .kraken:
            return "Kraken"

        case .webull:
            return "Webull"

        case .fidelity:
            return "Fidelity"

        case .robinhood:
            return "Robinhood"

        case .tradeStation:
            return "TradeStation"
        }
    }

    var fullTitle: String {
        switch self {
        case .aqua:
            return "Aqua Funding"

        case .tradeThePool:
            return "Trade The Pool"

        case .ibkr:
            return "Interactive Brokers"

        case .kraken:
            return "Kraken"

        case .webull:
            return "Webull"

        case .fidelity:
            return "Fidelity"

        case .robinhood:
            return "Robinhood"

        case .tradeStation:
            return "TradeStation"
        }
    }

    var systemImage: String {
        switch self {
        case .aqua:
            return "waveform.path.ecg"

        case .tradeThePool:
            return "person.2.wave.2.fill"

        case .ibkr:
            return "chart.line.uptrend.xyaxis"

        case .kraken:
            return "bitcoinsign.circle.fill"

        case .webull:
            return "chart.bar.xaxis"

        case .fidelity:
            return "building.columns.fill"

        case .robinhood:
            return "leaf.fill"

        case .tradeStation:
            return "desktopcomputer"
        }
    }
}

// MARK: - Broker Management Errors

private enum BrokerManagementError: LocalizedError {
    case validation(String)
    case connection(String)

    var errorDescription: String? {
        switch self {
        case .validation(let message),
             .connection(let message):
            return message
        }
    }
}
