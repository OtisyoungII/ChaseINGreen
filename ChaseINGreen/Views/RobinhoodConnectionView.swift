import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Official Crypto surface only; product access is enforced independently on the server.
struct RobinhoodConnectionView: View {
    let accessToken: String
    let initialConnectionID: String?
    init(accessToken: String, initialConnectionID: String? = nil) {
        self.accessToken = accessToken
        self.initialConnectionID = initialConnectionID
    }
    @State private var connections: [RHConnection] = []
    @State private var name = "Personal Crypto"
    @State private var apiKey = ""
    @Environment(\.scenePhase) private var scenePhase
    @State private var onboardingOwner: String?
    @State private var publicKey: RobinhoodPublicKey?
    @State private var showingSetup = false
    @State private var step = RobinhoodOnboardingStep.introduction
    @State private var readPermissionsConfirmed = false
    @State private var feeTierPermissionConfirmed = false
    @State private var discardConfirmation = false
    @State private var progress: String?
    private let keys = RobinhoodOnboardingKeys()
    @State private var message: String?
    @State private var busy = false
    @State private var accounts: [RHAccountTruth] = []
    @State private var selectedID: String?
    @State private var serverAvailable = false
    private let root = "/crypto-brokers/robinhood/connections"

    var body: some View {
        Form {
            Section("Robinhood Crypto") {
                Text("Crypto API • Chase Gold / Admin")
                Text("Connecting never places an order. Review the selected account and pair before confirming a manual trade.")
                    .font(.caption).foregroundStyle(.secondary)
                Text("Equities and options are not available through this Crypto credential. Robinhood Trading MCP is a separate integration and is not connected here.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let message { Section { Text(message).foregroundStyle(.secondary) } }
            if let progress { Section { ProgressView(progress) } }
            Section("Connections") {
                if connections.isEmpty { Text("Not connected") }
                ForEach(connections) { connection in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(connection.name).font(.headline)
                        Text(connection.status.hasPrefix("CONNECTED") ? "Saved · check account evidence" : connection.status.replacingOccurrences(of: "_", with: " "))
                        if let sync = connection.lastSuccess { Text("Last successful sync · " + sync.formatted(date: .abbreviated, time: .standard)) }
                        Button("View retained account truth") {
                            Task { await loadTruth(connection.id, refresh: false) }
                        }
                        Button("Refresh — read only") {
                            Task { await loadTruth(connection.id, refresh: true) }
                        }
                    }
                }
            }
            ForEach(accounts, id: \.snapshot.account.identity.native_account_id) { item in
                Section("Crypto • …\(String(item.snapshot.account.identity.native_account_id.suffix(4)))") {
                    if let cid = selectedID, let aid = item.snapshot.account.identity.canonical_account_id {
                        NavigationLink("Review a crypto trade") {
                            RobinhoodConfirmTradeView(connectionID: cid, accountID: aid,
                                accountSuffix: String(item.snapshot.account.identity.native_account_id.suffix(4)), accessToken: accessToken)
                        }
                    }
                    if let connection = connections.first(where: { $0.id == selectedID }) {
                        TimelineView(.periodic(from: .now, by: 1)) { tick in
                            RHAccountSummary(item: item, connection: connection, now: tick.date)
                        }
                    }
                    Text("Protection coverage: Unknown • no execution authority")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if showingSetup {
                onboardingSection
            } else {
                Section {
                    Button(connections.isEmpty ? "Connect Robinhood" : "Connect another Robinhood account") {
                        showingSetup = true
                        step = publicKey == nil ? .introduction : .publicKey
                    }
                    .disabled(!serverAvailable || onboardingOwner == nil)
                }
            }
        }
        .navigationTitle("Robinhood")
        .disabled(busy)
        .task(id: accessToken) { await load() }
        .onDisappear { apiKey = "" }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { apiKey = "" }
        }
        .confirmationDialog("Discard this unfinished connection key?", isPresented: $discardConfirmation, titleVisibility: .visible) {
            Button("Discard unfinished setup", role: .destructive) { discardDraft() }
        } message: {
            Text("This removes only the pending key on this iPhone. Existing Chase connections and Robinhood accounts are unchanged. A public key already registered with Robinhood will no longer match a new setup key.")
        }
    }
    @MainActor private func load() async {
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        busy = true; defer { busy = false }
        do {
            let data = try await APIService.shared.sendRequest(path: root, method: "GET", accessToken: accessToken, label: "Robinhood connections")
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            let result = try JSONDecoder().decode(RHConnections.self, from: data)
            connections = result.connections
            if onboardingOwner != result.onboarding_owner {
                accounts = []; selectedID = nil
                apiKey = ""; publicKey = nil; showingSetup = false; step = .introduction
                readPermissionsConfirmed = false; feeTierPermissionConfirmed = false
            }
            onboardingOwner = result.onboarding_owner
            if let owner = onboardingOwner { publicKey = try keys.pendingPublicKey(owner: owner) }
            serverAvailable = true; message = nil
            if selectedID == nil, let initialConnectionID,
               connections.contains(where: { $0.id == initialConnectionID }) {
                await loadTruth(initialConnectionID, refresh: false)
            } else if initialConnectionID == nil, connections.count == 1, selectedID == nil {
                await loadTruth(connections[0].id, refresh: false)
            }
        } catch {
            accounts = []; selectedID = nil; serverAvailable = false
            message = RHReadFailure.message(error)
        }
    }
    @ViewBuilder private var onboardingSection: some View {
        Section("Step \(step.rawValue + 1) of 4 · \(step.title)") {
            switch step {
            case .introduction:
                Text("Connect your crypto account through Robinhood’s official Crypto API. You’ll create a credential in Robinhood, then return here to verify it.")
                Text("Your iPhone creates the signing key. You never need to send a private key to support.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Continue") { generateKey() }
            case .publicKey:
                if let publicKey {
                    Text("Public key").font(.headline)
                    Text(publicKey.base64).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    Button("Copy Public Key") {
                        #if canImport(UIKit)
                        UIPasteboard.general.setItems([[UIPasteboard.typeAutomatic: publicKey.base64]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(600)])
                        #elseif canImport(AppKit)
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(publicKey.base64, forType: .string)
                        #endif
                        message = "Public key copied. Paste it into Robinhood’s Public key field."
                    }
                    Text("This is safe to provide to Robinhood. Chase keeps the private signing key protected.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("Continue to permissions") { step = .permissions; message = nil }
                }
            case .permissions:
                Text("In Robinhood, open Crypto → API Trading → Add key. Name your key, then paste the public key.")
                Link("Open Robinhood Crypto settings", destination: URL(string: "https://robinhood.com/account/crypto")!)
                Text("Enable these read permissions:").font(.headline)
                ForEach(["Read crypto accounts", "Read crypto holdings", "Read crypto orders", "Read crypto products", "Read crypto quotes"], id: \.self) { Text("• " + $0).font(.subheadline) }
                Toggle("I enabled all five read permissions", isOn: $readPermissionsConfirmed)
                Text("For full future trading capability, also enable “Place crypto orders with fee tiers” in Robinhood.")
                    .font(.subheadline)
                Toggle("I enabled fee-tier order permission", isOn: $feeTierPermissionConfirmed)
                Text("This selection records your preference. Robinhood enforces the actual key permissions.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("I have my Robinhood API key") { step = .apiKey; message = nil }
                    .disabled(!readPermissionsConfirmed)
            case .apiKey:
                TextField("Connection name", text: $name)
                SecureField("Robinhood API key", text: $apiKey)
                    .textContentType(nil).appInputCapitalization(.never).autocorrectionDisabled().privacySensitive()
                Text("Enter the API key Robinhood issued. Chase will securely pair it with the protected key generated on this iPhone.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Connect Robinhood") { Task { await save() } }
                    .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || publicKey == nil || !readPermissionsConfirmed)
            }
            if step != .introduction {
                Button("Back") { step = RobinhoodOnboardingStep(rawValue: step.rawValue - 1) ?? .introduction; apiKey = "" }
            }
            Button("Finish later") { showingSetup = false; apiKey = "" }
            if publicKey != nil {
                Button("Discard unfinished setup", role: .destructive) { discardConfirmation = true }
            }
        }
    }
    private func generateKey() {
        guard let owner = onboardingOwner else { return }
        do {
            publicKey = try keys.generate(owner: owner)
            step = .publicKey; message = nil
        } catch {
            message = "A protected connection key could not be created. Ensure this iPhone is unlocked and has a device passcode, then try again."
        }
    }
    private func discardDraft() {
        guard let owner = onboardingOwner, let publicKey else { return }
        do {
            try keys.discard(owner: owner, expectedPublicKey: publicKey)
            self.publicKey = nil; apiKey = ""; step = .introduction
            readPermissionsConfirmed = false; feeTierPermissionConfirmed = false
        } catch { message = "The pending key could not be removed. Your existing connections are unchanged." }
    }
    @MainActor private func save() async {
        guard let owner = onboardingOwner, let publicKey else { return }
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        busy = true; progress = "Connecting securely…"
        defer { busy = false; progress = nil; apiKey = "" }
        do {
            var body = try keys.intakeBody(owner: owner, publicKey: publicKey, name: name, apiKey: apiKey, feeTierPermission: feeTierPermissionConfirmed)
            defer { body.resetBytes(in: 0..<body.count) }
            let data = try await APIService.shared.saveRobinhoodConnection(body: body)
            let connection = try JSONDecoder().decode(RHConnection.self, from: data)
            apiKey = ""
            do {
                try keys.discard(owner: owner, expectedPublicKey: publicKey)
                self.publicKey = nil
            } catch {
                message = "Connection saved. This iPhone still has a protected setup draft; discard the unfinished draft when available."
            }
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            showingSetup = false
            if !connections.contains(where: { $0.id == connection.id }) { connections.append(connection) }
            progress = "Verifying Robinhood account and holdings…"
            // One bounded synchronization, never retry a provider read automatically.
            await loadTruth(connection.id, refresh: true)
        } catch {
            message = "Connection could not be confirmed. Your protected setup key is retained so you can retry with the same Robinhood API key. Never send credentials to support."
        }
    }
    @MainActor private func loadTruth(_ id: String, refresh: Bool) async {
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        busy = true; defer { busy = false }
        if selectedID != id { accounts = []; selectedID = id }
        do {
            let data = try await APIService.shared.sendRequest(path: root + "/\(id)/" + (refresh ? "refresh" : "truth"), method: refresh ? "POST" : "GET", accessToken: accessToken, label: "Robinhood read-only truth", timeoutInterval: 40, expectedAuthGeneration: generation)
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            let result = try JSONDecoder().decode(RHTruth.self, from: data)
            guard result.connection.id == id, result.accounts.allSatisfy({
                let identity = $0.snapshot.account.identity
                return identity.connection_id == id && identity.provider == "robinhood" && identity.broker == "robinhood" &&
                    APIRefreshKey.ownerScope(accessToken: identity.owner) == APIRefreshKey.ownerScope(accessToken: accessToken)
            }) else { throw RHReadFailure.binding }
            accounts = result.accounts
            if let index = connections.firstIndex(where: { $0.id == id }) { connections[index] = result.connection }
            message = accounts.isEmpty ? "No verified account snapshot yet. This does not mean the account is empty." : nil
        } catch {
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            accounts = [] // never display previously fresh labels after a failed refresh
            message = RHReadFailure.message(error)
        }
    }
}
