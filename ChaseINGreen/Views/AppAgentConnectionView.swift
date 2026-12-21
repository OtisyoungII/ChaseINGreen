import SwiftUI

@MainActor
final class AppAgentSession: ObservableObject {
    static let shared = AppAgentSession()
    private init() {}
    @Published private(set) var snapshot: AgentSnapshot?
    private(set) var label = ""
    private(set) var saved: AppAgentStorage.Saved?
    private var owner: String?
    private var generation: UInt64?
    private(set) var revision = UUID()

    func matches(_ scope: String) -> Bool {
        guard let generation, owner == scope, saved != nil, snapshot != nil else { return false }
        return AuthSessionCoordinator.shared.isCurrentSession(generation)
    }

    func connect(_ value: AppAgentStorage.Saved, _ result: AgentSnapshot,
                 owner: String, label: String, generation: UInt64) {
        revision = UUID()
        self.owner = owner
        self.label = label
        self.generation = generation
        saved = value
        snapshot = result
    }

    func disconnect() {
        revision = UUID()
        owner = nil
        label = ""
        generation = nil
        saved = nil
        snapshot = nil
    }
}

struct AppAgentPanel: View {
    let owner: String
    @ObservedObject private var session = AppAgentSession.shared
    @State private var showing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            let connected = session.matches(owner)
            Label(connected ? "Connected · " + session.label : "Not connected",
                  systemImage: connected ? "checkmark.circle.fill" : "circle.dashed")
                .font(.headline)
                .accessibilityIdentifier("crypto-app-status")
            if connected, let snapshot = session.snapshot {
                LabeledContent("Cash", value: "$" + snapshot.cash)
                LabeledContent("Portfolio", value: "$" + snapshot.portfolio)
                Text("USD · Last read · \(snapshot.holdings.count) holdings")
                    .font(.caption)
            } else {
                Text("Use your Crypto.com App Agent Key to view cash, holdings and transaction history. Exchange accounts stay separate.")
                    .font(.callout)
            }
            Button { showing = true } label: {
                Label(connected ? "View portfolio" : "Connect Crypto.com App",
                      systemImage: connected ? "chart.pie" : "link")
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.gold)
            .foregroundStyle(.black)
            .accessibilityIdentifier("crypto-app-open")
            if connected {
                Button("Disconnect") { session.disconnect() }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("crypto-app-disconnect")
            }
            Text("No orders, transfers or withdrawals.").font(.caption).foregroundStyle(.white.opacity(0.7))
        }
        .privacySensitive()
        .sheet(isPresented: $showing) {
            AppAgentConnectionView(owner: owner)
                .foregroundStyle(.primary)
                .tint(.accentColor)
        }
    }
}

struct AppAgentConnectionView: View {
    @ObservedObject private var session = AppAgentSession.shared
    let owner: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var alias = "Personal"
    @State private var key = ""
    @State private var secret = ""
    @State private var remember = false
    @State private var current: AppAgentStorage.Saved?
    @State private var task: Task<Void,Never>?
    @State private var revision = UUID()
    @State private var result: AgentSnapshot?
    @State private var message = ""
    private var storage: AppAgentStorage? {
        try? AppAgentStorage(owner:owner,alias:alias.trimmingCharacters(in:.whitespacesAndNewlines))
    }
    private var draft: AppAgentPair { AppAgentPair(key:key,secret:secret) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("Crypto.com App",systemImage:"lock.shield.fill").font(.title2.bold())
                    Text("Read-only · Agent Key").foregroundStyle(.secondary)
                    Text("View balances and check history. Trading, transfers and withdrawals are blocked.")
                }
                if current == nil && task == nil {
                    Section("Connection") {
                        TextField("Account label",text:$alias)
                            .onChange(of:alias) { _,_ in key = ""; secret = ""; remember = false; message = "" }
                        if storage?.exists == true {
                            Button("Connect saved account") { start(saved:true) }
                            Text("Use another label for a different account.").font(.caption)
                        } else {
                            SecureField("API key",text:$key).privacySensitive().accessibilityIdentifier("crypto-app-key")
                            SecureField("API secret",text:$secret).privacySensitive().accessibilityIdentifier("crypto-app-secret")
                            Toggle("Remember on this device",isOn:$remember)
                                .disabled(!AppAgentStorage.available).accessibilityIdentifier("crypto-app-remember")
                            Text(!AppAgentStorage.available ? "Only session access is available on this device." :
                                 remember ? "Encrypted on this device after a successful read. No cloud backup." :
                                 "Session only. Disconnect or sign out to clear this connection.").font(.caption)
                            Button("Connect read-only") { start(saved:false) }
                                .buttonStyle(.borderedProminent).disabled(!draft.valid || storage == nil).accessibilityIdentifier("crypto-app-connect")
                        }
                    }
                }
                if task != nil {
                    Section {
                        ProgressView("Checking the account and transaction pages…")
                        Button("Cancel") { reset() }
                    }
                }
                if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
                if let r = result {
                    Section("Snapshot · "+alias) {
                        LabeledContent("USD cash", value:r.cash)
                        LabeledContent("Crypto account · USD",value:r.total)
                        LabeledContent("Crypto available · USD",value:r.available)
                        LabeledContent("Portfolio · USD",value:r.portfolio)
                        Text("Crypto valuations overlap. Do not add them together.").font(.caption)
                    }
                    Section("\(r.count) wallets checked") {
                        ForEach(r.holdings.indices,id:\.self) { i in
                            LabeledContent(r.holdings[i].0,value:r.holdings[i].1)
                        }
                    }
                    Section("Read checks") {
                        LabeledContent("History",value:r.history.map { "\($0) verified records" } ?? "Incomplete")
                        LabeledContent("Stale or invalid prices",value:"\(r.stale) of \(r.sampled)")
                        Text("App prices are indicative. Scanner publishing is off.").font(.caption)
                    }
                }
                if current != nil && task == nil {
                    Button("Refresh read-only") { start(saved:false) }
                    Button("Disconnect and switch account") { session.disconnect(); reset() }
                }
            }
            .formStyle(.grouped)
            .privacySensitive()
            .opacity(phase == .active ? 1 : 0)
            .navigationTitle("Crypto.com App")
            .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Close") { reset(); dismiss() } } }
        }
        #if os(macOS)
        .frame(minWidth:480,minHeight:545)
        #endif
        .onAppear {
            if session.matches(owner) {
                alias = session.label
                current = session.saved
                result = session.snapshot
            }
        }
        .onChange(of:session.snapshot == nil) { _, cleared in
            if cleared { reset() }
        }
        .onDisappear { reset() }
        .onChange(of:owner) { _,_ in reset(); dismiss() }
    }

    private func reset() {
        revision = UUID()
        task?.cancel()
        task = nil
        current = nil
        result = nil
        key = ""
        secret = ""
        remember = false
        message = ""
    }

    private func start(saved:Bool) {
        guard task == nil, let store = storage else { return }
        let auth = AuthSessionCoordinator.shared
        let epoch = auth.sessionGeneration
        let priorRevision = session.revision
        guard auth.isCurrentSession(epoch), let token = auth.currentAccessToken,
              APIRefreshKey.ownerScope(accessToken: token) == owner else { reset(); return }
        let generation = UUID()
        revision = generation
        let persist = remember && current == nil && !saved
        let entry = draft
        key = ""; secret = ""; result = nil; message = ""
        task = Task { @MainActor in
            defer { if generation == revision { task = nil } }
            do {
                var prior = current
                if saved {
                    do { prior = try store.load() } catch { throw AgentFailure.persistence }
                }
                let pair = prior?.pair ?? entry
                let snapshot = try await AppAgentReader(pair).snapshot(expected:prior?.binding)
                guard generation == revision, !Task.isCancelled, auth.isCurrentSession(epoch),
                      session.revision == priorRevision else { return }
                let record = AppAgentStorage.Saved(pair:pair,binding:snapshot.binding)
                session.connect(record,snapshot,owner:owner,label:alias,generation:epoch)
                current = record
                result = snapshot
                if persist {
                    do { try store.save(record); message = "Saved on this device." }
                    catch { message = "Encrypted storage unavailable. Connected for this session only." }
                }
            } catch {
                guard generation == revision, session.revision == priorRevision else { return }
                switch error {
                case AgentFailure.limit: message = "Request limit reached. Wait before reconnecting."
                case AgentFailure.persistence: message = "This saved connection cannot be opened on this device."
                case AgentFailure.mismatch, AgentFailure.changed: session.disconnect(); current = nil; message = "Account or data changed. Read stopped."
                case AgentFailure.denied: session.disconnect(); current = nil; message = "Crypto.com declined the read. Check access in the App."
                default: message = "Could not verify a complete response. No balances have been published."
                }
            }
        }
    }
}
