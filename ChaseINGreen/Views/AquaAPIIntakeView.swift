import SwiftUI

struct AquaAPIIntakeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var enteringKey: Bool
    @State private var key = ""
    @State private var showKeyEntry = true
    @State private var intakeID = UUID()
    @State private var rows: [AquaAPIIntake] = []
    @State private var busy = false
    @State private var accountNames: [UUID: String] = [:]
    @State private var savedNames: [UUID: String] = [:]
    @State private var allowed = false
    @State private var namingAvailable = false
    @State private var message: String?
    @State private var disconnectTarget: UUID?

    var body: some View {
        Form {
            Section("Connect official API key") {
                Text("Secret/Admin access only. Use your official Trader API key, never your Aqua password. Manual trading uses separate account authorization and operation checks.")
                if allowed {
                    DisclosureGroup(rows.contains(where: { $0.state == "BOUND" }) ? "Connect another account" : "Enter official API key", isExpanded: $showKeyEntry) {
                    SecureField("Official API key", text: $key)
                        .textContentType(.password)
                        .focused($enteringKey)
                        .textInputAutocapitalization(.never)
                        .submitLabel(.done)
                        .onSubmit { enteringKey = false }
                        .autocorrectionDisabled()
                    Button("Save encrypted key") { submit() }
                        .disabled(busy || key.isEmpty)
                    Text("A new key creates a separate intake. A replacement is not active until its exact account and read access are verified. No automatic validation or retry.")
                        .font(.caption)
                }
                    }
                if let message { Text(message).foregroundStyle(.secondary) }
                Button("Refresh saved intake status") { Task { await refresh() } }.disabled(busy)
            }
            ForEach(rows.filter { $0.state != "DISCONNECTED" }) { row in
                Section("Aqua Funding") {
                    if let id = row.canonical_account_id, let name = savedNames[id], !name.isEmpty { Text(name).font(.headline) }
                    Text(row.native_account_id.map { "Account …\($0.suffix(4))" } ?? "Awaiting account verification")
                        .font(.headline)
                    Text(row.state == "BOUND" ? "Account bound · required reads verified" : row.state.replacingOccurrences(of: "_", with: " "))
                    Text("Last verified: \(row.capabilities.last_provider_validation.map(readable) ?? "Unavailable")")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(row.observation_active ? "Research observation active" : "Research observation inactive · not required for manual trading")
                        .font(.caption)
                    Text("Execution not authorized by onboarding").font(.caption)
                    if let failure = row.failure { Text(failure).foregroundStyle(.orange) }
                    if row.canValidate && row.state != "BOUND" {
                        Button("Validate saved key — read-only") { enteringKey = false; action(row.id, disconnect: false) }.disabled(busy)
                    }
                    if row.canNameAccount, !namingAvailable {
                        Text("Account display name · unavailable on this server")
                            .font(.subheadline.bold())
                        Text("Your verified account can be used without a nickname. Naming will become available after a compatible backend release; no new token is needed.").font(.caption)
                        Button("Finish setup") { dismiss() }
                    }
                    if namingAvailable, row.canNameAccount, let accountID = row.canonical_account_id {
                        Text("Account display name").font(.subheadline.bold())
                        TextField("Example: Aqua Evaluation", text: Binding(get: { accountNames[accountID] ?? "" }, set: { accountNames[accountID] = $0 }))
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .accessibilityLabel("Account display name")
                        Text("Match-Trader’s Token Name is set on its website when you create the API token. This nickname names your account in ChaseInGreen only; it does not rename that token.")
                            .font(.caption).foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Account preview · not saved yet").font(.caption).foregroundStyle(.secondary)
                            Text(AccountAliasPresentation.preview(accountNames[accountID] ?? "", nativeID: row.native_account_id)).font(.subheadline.bold())
                        }
                        Text("You can edit this name later here or in Accounts, without reconnecting.").font(.caption).foregroundStyle(.secondary)
                        Button("Save name and finish") { saveName(accountID) }
                            .disabled(busy || !AccountAliasPresentation.valid(accountNames[accountID] ?? ""))
                    }
                    DisclosureGroup("Admin / Secret · connection diagnostics") {
                    Text(row.explanation)
                    DisclosureGroup("Verified capabilities") {
                    if let resources = row.capabilities.read_resources, !resources.isEmpty {
                        Text("Verified reads: \(resources.joined(separator: ", "))")
                    }
                    Text("This read-only intake does not verify token write permissions. Manual authorization is checked separately; broker acceptance establishes the result of each confirmed operation.").font(.caption)
                    }
                    if let failure = row.failure { Text(failure).foregroundStyle(.orange) }
                    if row.credential_retained, let deadline = row.pending_until { Text("Pending key retention deadline: \(readable(deadline))").font(.caption) }
                    Text("Updated: \(readable(row.updated_at))").font(.caption)
                    Text("Read-only onboarding status · not the manual execution gate")
                    if row.canValidate {
                        Button("Validate saved key — read-only") { action(row.id, disconnect: false) }.disabled(busy)
                    }
                    if row.state != "DISCONNECTED" {
                        Button("Disconnect / discard this intake", role: .destructive) { disconnectTarget = row.id }.disabled(busy)
                    }
                    }
                }.textSelection(.enabled)
            }
            Section {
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
        .navigationTitle("Aqua API connection")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { enteringKey = false } } }
        .overlay { if scenePhase != .active { Color.black.ignoresSafeArea().overlay { Text("ChaseInGreen").foregroundStyle(.white) } } }
        .task { await refresh() }
        .onDisappear { key = "" }
        .confirmationDialog("Disconnect this intake? Broker positions and history will not be changed.",
            isPresented: Binding(get: { disconnectTarget != nil }, set: { if !$0 { disconnectTarget = nil } })) {
            Button("Disconnect", role: .destructive) {
                if let id = disconnectTarget { action(id, disconnect: true) }; disconnectTarget = nil
            }
        }
    }
    private func readable(_ value: String) -> String {
        let parser = ISO8601DateFormatter(); parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return (parser.date(from: value) ?? ISO8601DateFormatter().date(from: value))?.formatted(date: .abbreviated, time: .standard) ?? "Time unavailable"
    }
    private func saveName(_ accountID: UUID) {
        guard allowed, namingAvailable, !busy else { return }
        let name = (accountNames[accountID] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard AccountAliasPresentation.valid(name), rows.contains(where: { $0.canonical_account_id == accountID && $0.canNameAccount }) else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let token = try await AuthSessionCoordinator.shared.validAccessToken()
                let saved = try await APIService.shared.renameBrokerAccount(accountId: accountID, displayName: name, accessToken: token)
                guard saved.id == accountID, saved.displayName == name else { throw URLError(.cannotParseResponse) }
                savedNames[accountID] = name
                _ = try? await AppRefreshCoordinator.shared.brokerAccounts(accessToken: token, force: true)
                message = "Account name saved. Permissions unchanged."
                dismiss()
            } catch {
                let code = (error as NSError).code
                message = [404, 405, 501].contains(code)
                    ? "Account naming is not available on this server yet, or this account is unavailable. Keep your nickname here and retry after the account-naming release. Do not reconnect or generate another token."
                    : "Account name was not confirmed saved. Your typed nickname is retained; retry when the server is available. Your connection and API key are unchanged."
            }
        }
    }
    private func refresh() async {
        guard !busy else { return }; busy = true; defer { busy = false }
        do { rows = try await APIService.shared.aquaIntakes(); if rows.contains(where: { $0.id == intakeID }) { intakeID = UUID() }; allowed = true; showKeyEntry = !rows.contains(where: { $0.state == "BOUND" }); message = nil
            let token = try await AuthSessionCoordinator.shared.validAccessToken()
            namingAvailable = await APIService.shared.accountNamingAvailable(accessToken: token)
            let accounts = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: token)
            for account in accounts where accountNames[account.id] == nil {
                accountNames[account.id] = AccountAliasPresentation.draft(account.displayName)
                savedNames[account.id] = AccountAliasPresentation.draft(account.displayName)
            }
        }
        catch { allowed = false; message = "Secure intake is unavailable or access was denied. No key was submitted." }
    }
    private func submit() {
        guard !busy, allowed, !key.isEmpty else { return }
        busy = true
        let submitted = key; key = ""
        Task {
            defer { busy = false }
            do {
                let row = try await APIService.shared.saveAquaAPIKey(submitted, intakeID: intakeID)
                rows.removeAll { $0.id == row.id }; rows.insert(row, at: 0)
                intakeID = UUID(); showKeyEntry = false; message = "Encrypted key saved. Validate the account below."
            } catch {
                message = "Submission was not confirmed. Refresh saved status before retrying. Do not generate another key."
            }
        }
    }
    private func action(_ id: UUID, disconnect: Bool) {
        guard !busy else { return }; busy = true
        Task {
            defer { busy = false }
            do {
                let row = try await APIService.shared.aquaIntakeAction(id, disconnect: disconnect)
                rows.removeAll { $0.id == row.id }; rows.insert(row, at: 0); message = nil
            } catch { message = "Operation not confirmed. Refresh saved status; no automatic retry was made." }
        }
    }
}
