import SwiftUI
import CryptoKit
#if os(macOS)
import AppKit
#endif

private struct IntakeSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }
    var body: some View {
        #if os(macOS)
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline).foregroundStyle(AppTheme.gold)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
        #else
        Section(title) { content() }
        #endif
    }
}

/// On Mac the presenting window owns the sheet, so dismissal restores its
/// original navigation stack without opening a new app scene.
struct AquaConnectionLink: View {
    let title: String
    var onRosterChanged: () async -> Void = {}
    #if os(macOS)
    @State private var showingConnection = false
    #endif

    var body: some View {
        #if os(macOS)
        Button(title) { showingConnection = true }
            .disabled(showingConnection)
            .sheet(isPresented: $showingConnection) {
                AquaAPIIntakeView(onRosterChanged: onRosterChanged)
                    .frame(width: min(720, (NSScreen.main?.visibleFrame.width ?? 820) - 72),
                           height: min(740, (NSScreen.main?.visibleFrame.height ?? 780) - 130))
                    .preferredColorScheme(.dark)
                    .tint(AppTheme.gold)
            }
        #else
        NavigationLink(title) { AquaAPIIntakeView(onRosterChanged: onRosterChanged) }
        #endif
    }
}

struct AquaAPIIntakeView: View {
    var onRosterChanged: () async -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @State private var presented = false

    private func leaveConnection() {
        guard presented, disconnectTarget == nil else { return }
        presented = false
        enteringKey = false
        dismiss()
    }
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var enteringKey: Bool
    @State private var key = ""
    @State private var showKeyEntry = true
    private struct PendingSubmission {
        let id: UUID
        private let digest: SHA256.Digest

        private static func fingerprint(_ input: String) -> SHA256.Digest {
            let token = input.prefix(7).lowercased() == "bearer "
                ? String(input.dropFirst(7).drop(while: { $0 == " " })) : input
            return SHA256.hash(data: Data(token.utf8))
        }

        init(key: String, previous: PendingSubmission?) {
            let value = Self.fingerprint(key)
            digest = value
            id = previous.flatMap { $0.digest == value ? $0.id : nil } ?? UUID()
        }
    }
    @MainActor private static var pending: [UInt64: PendingSubmission] = [:]
    @State private var requireReadback = false
    @State private var rows: [AquaAPIIntake] = []
    @State private var busy = false
    @State private var accountNames: [UUID: String] = [:]
    @State private var savedNames: [UUID: String] = [:]
    @State private var allowed = false
    @State private var namingAvailable = false
    @State private var message: String?
    @State private var disconnectTarget: AquaAPIIntake?
    @State private var reconnectFrom: UUID?
    @State private var resetExpired = Set<UUID>()

    @MainActor private func freshEntry(_ source: UUID? = nil) {
        Self.pending.removeValue(forKey: AuthSessionCoordinator.shared.sessionGeneration)
        requireReadback = false
        key = ""
        reconnectFrom = source
        showKeyEntry = true
        enteringKey = true
        message = source == nil ? "Ready for a fresh registration." : "Enter the existing key to reconnect this account for reading only."
    }

    @ViewBuilder private var sections: some View {
            IntakeSection("Connect official API key") {
                Text("Use your Trader API key, never your password. Connecting grants no trading authority.")
                if allowed {
                    DisclosureGroup(rows.contains(where: { $0.state == "BOUND" }) ? "Connect another account" : "Enter official API key", isExpanded: $showKeyEntry) {
                    SecureField("Official API key", text: $key)
                        .textContentType(.password)
                        .focused($enteringKey)
                        .appInputCapitalization(.never)
                        .submitLabel(.done)
                        .onSubmit { enteringKey = false }
                        .autocorrectionDisabled()
                    if reconnectFrom != nil {
                        Button("Cancel reconnect") { freshEntry() }
                    }
                    Button(reconnectFrom == nil ? "Connect Aqua" : "Reconnect Aqua") { submit() }
                        .disabled(busy || key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || requireReadback)
                    Text("Match-Trader verifies your key and supplies the account details automatically.")
                        .font(.caption)
                }
                    }
                #if !os(macOS)
                if let message { Text(message).foregroundStyle(.secondary) }
                #endif
                Button("Refresh saved intake status") { Task { await refresh() } }.disabled(busy)
            }
            ForEach(rows.filter { $0.state != "DISCONNECTED" && !resetExpired.contains($0.id) }) { row in
                IntakeSection("Aqua Funding") {
                    if let id = row.canonical_account_id, let name = savedNames[id], !name.isEmpty { Text(name).font(.headline) }
                    Text(row.native_account_id.map { "Account …\($0.suffix(4))" } ?? "Awaiting account verification")
                        .font(.headline)
                    Text(row.verified ? "Last recorded check passed" : row.verificationMessage).foregroundStyle(row.verified ? Color.primary : Color.orange)
                    Text("Last attempt · \(row.lastAttempt.map(readable) ?? "Unavailable")").font(.caption)
                    Text("Last success · \(row.lastSuccess.map(readable) ?? "Unavailable")").font(.caption)
                    if row.canRetry {
                        Button("Retry Connection") { enteringKey = false; action(row.id, disconnect: false) }
                            .disabled(busy || !allowed || row.retryBlocked)
                        if let deadline = row.capabilities.retry_after_at {
                            Text("Retry after · \(readable(deadline))").font(.caption)
                        }
                    }
                    if row.canNameAccount, !namingAvailable {
                        Text("Account display name · unavailable on this server")
                            .font(.subheadline.bold())
                        Text("You can finish without a nickname. Keep your existing key.").font(.caption)

                    }
                    if namingAvailable, row.canNameAccount, let accountID = row.canonical_account_id {
                        Text("Account display name").font(.subheadline.bold())
                        TextField("Example: Aqua Evaluation", text: Binding(get: { accountNames[accountID] ?? "" }, set: { accountNames[accountID] = $0 }))
                            .appInputCapitalization(.words)
                            .autocorrectionDisabled()
                            .accessibilityLabel("Account display name")
                        Text("Match-Trader’s Token Name is set on its website when you create the API token. This nickname names your account in ChaseInGreen only; it does not rename that token.")
                            .font(.caption).foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Account preview · not saved yet").font(.caption).foregroundStyle(.secondary)
                            Text(AccountAliasPresentation.preview(accountNames[accountID] ?? "", nativeID: row.native_account_id)).font(.subheadline.bold())
                        }
                        Text("You can edit this name later here or in Accounts, without reconnecting.").font(.caption).foregroundStyle(.secondary)
                        Button("Save name and finish") { finish(row, saveAlias: true) }
                            .disabled(busy || !AccountAliasPresentation.valid(accountNames[accountID] ?? ""))
                    }
                    if row.canNameAccount {
                        Button("Finish Setup") { finish(row) }
                            .buttonStyle(.borderedProminent)
                            .disabled(!allowed || busy || !row.verified)
                        if !row.verified { Text("Verify the connection before finishing.").foregroundStyle(.orange) }
                    }
                    if row.canResetRegistration || row.state == "BOUND" {
                        Button(row.canResetRegistration ? "Reset registration" : "Disconnect account", role: .destructive) {
                            enteringKey = false
                            disconnectTarget = row
                        }
                        .buttonStyle(.borderless)
                        .disabled(busy || !allowed || row.capabilities.last_validation_state == "VALIDATING")
                    }
                    DisclosureGroup("Connection details") {
                    Text(row.explanation)
                    DisclosureGroup("Verified capabilities") {
                    if let resources = row.capabilities.read_resources, !resources.isEmpty {
                        Text("Verified reads: \(resources.joined(separator: ", "))")
                    }
                    Text("Connecting verifies account access. Manual actions require verified broker permissions and your exact order confirmation.").font(.caption)
                    }
                    if let failure = row.failure { Text(failure).foregroundStyle(.orange) }
                    if row.credential_retained, let deadline = row.pending_until { Text("Pending key retention deadline: \(readable(deadline))").font(.caption) }
                    Text("Updated: \(readable(row.updated_at))").font(.caption)
                    Text("Read-only onboarding status · not the manual execution gate")
                    }
                }.textSelection(.enabled)
            }
            ForEach(rows.filter { row in
                row.canReconnect && rows.first(where: { $0.canonical_account_id == row.canonical_account_id })?.id == row.id
            }) { row in
                IntakeSection("Disconnected Aqua account") {
                    Button("Reconnect account …" + String((row.native_account_id ?? "").suffix(4))) {
                        freshEntry(row.id)
                    }.disabled(busy || !allowed)
                }
            }
            IntakeSection("History") {
                DisclosureGroup("Disconnected intake history") {
                    ForEach(rows.filter { $0.state == "DISCONNECTED" }) { row in
                        VStack(alignment: .leading) {
                            Text(row.native_account_id.map { "Aqua account \($0)" } ?? "Unidentified intake")
                            Text("Disconnected · historical evidence retained")
                            Text(readable(row.updated_at)).font(.caption)
                        }
                    }
                }
            }
    }

    @ViewBuilder private var surface: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            HStack {
                Text("Aqua API connection").font(.title2.bold()).foregroundStyle(AppTheme.gold)
                Spacer()
                if busy { ProgressView().controlSize(.small) }
                Button(action: leaveConnection) { Label("Done", systemImage: "xmark.circle.fill") }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .tint(.yellow).foregroundStyle(.black)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("aqua.connection.back")
                    .help("Return to the previous screen (Esc)")
            }.padding(18)
            if let message {
                Text(message).font(.body).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12).background(.orange.opacity(0.18)).padding(.horizontal, 18)
            }
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 16) { sections }
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.large)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(18)
            }.scrollIndicators(.visible)
        }.background(Color.black)
        #else
        Form { sections }
        #endif
    }

    var body: some View {
        surface
        .navigationTitle("Aqua API connection")
        .appInlineNavigationTitle()
        .scrollDismissesKeyboard(.interactively)
        #if !os(macOS)
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { enteringKey = false } } }
        #endif
        .overlay { if scenePhase != .active { Color.black.ignoresSafeArea().overlay { Text("ChaseInGreen").foregroundStyle(.white) } } }
        .task { await refresh() }
        .onAppear { presented = true }
        .onDisappear { presented = false; key = "" }
        .confirmationDialog(disconnectTarget?.canResetRegistration == true ? "Reset this registration?" : "Disconnect this Aqua account?",
            isPresented: Binding(get: { disconnectTarget != nil }, set: { if !$0 { disconnectTarget = nil } }),
            presenting: disconnectTarget) { row in
            Button(row.canResetRegistration ? "Reset registration" : "Disconnect account", role: .destructive) {
                if row.canResetRegistration && row.state == "EXPIRED" {
                    resetExpired.insert(row.id)
                    freshEntry()
                } else {
                    action(row.id, disconnect: true, resetOnly: row.canResetRegistration)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { row in
            Text(row.canResetRegistration ? "Start again with your existing API key. The previous attempt stays in history." :
                "Remove access to account …\(row.native_account_id?.suffix(4) ?? ""). Broker positions and history stay unchanged.")
        }
    }
    private func readable(_ value: String) -> String {
        let parser = ISO8601DateFormatter(); parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return (parser.date(from: value) ?? ISO8601DateFormatter().date(from: value))?.formatted(date: .abbreviated, time: .standard) ?? "Time unavailable"
    }
    @MainActor private func refreshRoster(_ row: AquaAPIIntake, generation: UInt64) async throws {
        let session = AuthSessionCoordinator.shared
        let token = try await session.validAccessToken()
        guard session.isCurrentSession(generation) else { throw CancellationError() }
        let roster = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: token, force: true)
        guard session.isCurrentSession(generation) else { throw CancellationError() }
        if row.state == "BOUND" {
            guard let account = row.canonical_account_id, let connection = row.connection_id,
                  let native = row.native_account_id, !native.isEmpty,
                  roster.filter({ $0.id == account && $0.accountNumber == native &&
                      $0.brokerConnectionId.flatMap(UUID.init(uuidString:)) == connection }).count == 1
            else { throw URLError(.cannotParseResponse) }
        }
        await onRosterChanged()
    }

    @MainActor private func finish(_ row: AquaAPIIntake, saveAlias: Bool = false) {
        guard !busy, allowed, row.verified, let account = row.canonical_account_id else { return }
        let session = AuthSessionCoordinator.shared
        let generation = session.sessionGeneration
        let name = (accountNames[account] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !saveAlias || (namingAvailable && AccountAliasPresentation.valid(name)) else { return }
        busy = true
        message = "Checking the saved connection and active account…"
        Task {
            defer { busy = false }
            do {
                let latest = try await APIService.shared.aquaIntakes()
                guard session.isCurrentSession(generation), presented else { return }
                rows = latest
                let matches = latest.filter { $0.id == row.id }
                guard matches.count == 1, let current = matches.first, current.verified,
                      current.connection_id == row.connection_id, current.canonical_account_id == account,
                      current.native_account_id == row.native_account_id else {
                    message = "Saved connection changed. Check the account before finishing."
                    return
                }
                if saveAlias {
                    let token = try await session.validAccessToken()
                    guard session.isCurrentSession(generation), presented else { return }
                    let saved = try await APIService.shared.renameBrokerAccount(accountId: account, displayName: name, accessToken: token)
                    guard saved.id == account, saved.displayName == name, session.isCurrentSession(generation) else {
                        throw URLError(.cannotParseResponse)
                    }
                    savedNames[account] = name
                }
                try await refreshRoster(current, generation: generation)
                guard session.isCurrentSession(generation) else { return }
                leaveConnection()
            } catch {
                guard session.isCurrentSession(generation) else { return }
                message = "Setup not confirmed. Refresh saved status and check the active account. Keep your key."
            }
        }
    }
    private func refresh() async {
        guard !busy else { return }; busy = true; defer { busy = false }
        let session = AuthSessionCoordinator.shared
        let generation = session.sessionGeneration
        do {
            let list = try await APIService.shared.aquaIntakes()
            guard session.isCurrentSession(generation) else { return }
            rows = list
            allowed = true
            showKeyEntry = true
            message = nil
            if let id = Self.pending[generation]?.id {
                reconcile(id, list)
            }
        } catch {
            allowed = false
            message = "Could not verify saved status. No retry was sent."
            return
        }
        // Failure of the optional naming roster must not disable authenticated intake.
        namingAvailable = false
        do {
            let token = try await session.validAccessToken()
            let names = await APIService.shared.accountNamingAvailable(accessToken: token)
            let accounts = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: token)
            guard session.isCurrentSession(generation) else { return }
            namingAvailable = names
            for account in accounts where accountNames[account.id] == nil {
                accountNames[account.id] = AccountAliasPresentation.draft(account.displayName)
                savedNames[account.id] = AccountAliasPresentation.draft(account.displayName)
            }
        } catch { namingAvailable = false }
    }

    private func reconcile(_ id: UUID, _ list: [AquaAPIIntake]) {
        switch AquaAPIIntake.receipt(id, rows: list) {
        case .absent:
            message = "No matching receipt yet. Reuse only the same key for this pending request. No automatic retry."
            requireReadback = false
            return
        case .conflict:
            message = "Conflicting account receipt. Do not resubmit."
            requireReadback = true
            return
        case .bound: message = "Existing account binding found. Check verification time below."
        case .inactive: message = "Intake found without an active saved key. Check its status below."
        case .saved: message = "Encrypted key retained. Check the account verification status below."
        }
        Self.pending.removeValue(forKey: AuthSessionCoordinator.shared.sessionGeneration)
        requireReadback = false
        showKeyEntry = false
    }

    private func submit() {
        guard !busy, allowed, !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !requireReadback else { return }
        let session = AuthSessionCoordinator.shared
        let generation = session.sessionGeneration
        let submitted = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let source = reconnectFrom
        let request = PendingSubmission(key: submitted, previous: Self.pending[generation])
        let id = request.id
        Self.pending = [generation: request]
        busy = true
        requireReadback = true
        message = "Connecting to Match-Trader…"
        key = ""
        Task {
            defer { busy = false }
            do {
                guard session.isCurrentSession(generation) else { return }
                var row = try await APIService.shared.saveAquaAPIKey(submitted, intakeID: id, reconnectFrom: source)
                guard session.isCurrentSession(generation) else { return }
                guard row.id == id else { message = "Receipt mismatch. Refresh saved status."; return }
                rows.removeAll { $0.id == id }
                rows.insert(row, at: 0)
                reconnectFrom = nil
                reconcile(id, [row])
                if row.state == "RECEIVED", row.credential_retained {
                    message = "Verifying the key and discovering the Aqua account…"
                    do {
                        row = try await APIService.shared.aquaIntakeAction(id, disconnect: false, initial: true)
                    } catch {
                        guard session.isCurrentSession(generation) else { return }
                        message = "Key saved. Verification unconfirmed. Refresh saved status before retrying."
                        return
                    }
                    guard session.isCurrentSession(generation), row.id == id else { return }
                    rows.removeAll { $0.id == id }
                    rows.insert(row, at: 0)
                }
                message = nil
                if row.verified {
                    do {
                        try await refreshRoster(row, generation: generation)
                        guard session.isCurrentSession(generation) else { return }
                        message = "Aqua account connected and synchronized."
                    }
                    catch { message = "Connection saved. Active account not confirmed. Refresh before finishing." }
                }
            } catch {
                guard session.isCurrentSession(generation) else { return }
                let error = error as NSError
                let status = error.domain == "APIService" ? error.code : 0
                let detail = status == 503 ? "ChaseINGreen enrollment unavailable (503). This does not establish a broker rejection." :
                    status == 429 ? "Request limit reached (429). Wait for the cooldown." : "Submission unconfirmed."
                message = detail + " Refresh saved status before retrying. Keep the original key."
            }
        }
    }
    @MainActor private static var actionsInFlight = Set<UUID>()

    @MainActor private func action(_ id: UUID, disconnect: Bool, resetOnly: Bool = false) {
        guard !busy, allowed else { return }
        let session = AuthSessionCoordinator.shared
        let generation = session.sessionGeneration
        guard Self.actionsInFlight.insert(id).inserted else {
            message = "Connection check already in progress. Refresh saved status when it finishes."
            return
        }
        busy = true
        Task {
            defer { Self.actionsInFlight.remove(id); busy = false }
            do {
                guard session.isCurrentSession(generation) else { return }
                let row = try await APIService.shared.aquaIntakeAction(id, disconnect: disconnect, resetOnly: resetOnly)
                guard session.isCurrentSession(generation), row.id == id else { return }
                rows.removeAll { $0.id == row.id }
                rows.insert(row, at: 0)
                message = nil
                if disconnect {
                    if row.state == "EXPIRED" { resetExpired.insert(row.id) }
                    freshEntry()
                    if row.canonical_account_id == nil { return }
                    enteringKey = false
                    message = "Disconnected. History is preserved."
                }
                guard row.verified || disconnect else { return }
                do {
                    try await refreshRoster(row, generation: generation)
                } catch { message = "Connection updated. Refresh accounts to load the latest roster." }
            } catch {
                guard session.isCurrentSession(generation) else { return }
                if let stage = error as? AquaActionFailure {
                    switch stage {
                    case .sessionCheck(let status):
                        message = "Owner session check failed" + (status.map { " (HTTP \($0))" } ?? "") + ". No connection request sent."
                    case .invalidReceipt:
                        message = "Could not verify the response for this connection. Refresh saved status."
                    }
                    return
                }
                let failure = error as NSError
                let code = failure.domain == "APIService" ? failure.code : 0
                switch code {
                case 503: message = "Connection service unavailable (503). Keep your saved key and retry later."
                case 409: message = "ChaseINGreen declined the operation (409). Refresh saved status. This does not confirm a new provider rejection."
                case 429: message = "Request limit reached (429). Wait for the cooldown, then refresh saved status."
                case 401, 403: message = "Application access denied. Verify the signed-in owner session."
                case 400...599: message = "Connection request returned HTTP \(code). Refresh saved status before retrying."
                default: message = "Operation not confirmed. Refresh saved status before retrying. No automatic retry was made."
                }
            }
        }
    }
}
