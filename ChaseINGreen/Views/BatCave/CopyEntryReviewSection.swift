import SwiftUI

/// Embedded in the existing ticket. Read-only qualification, never an execution sender.
struct CopyEntryReviewSection: View {
    let scope: OfficialManualTicketScope
    let accessToken: String
    let symbol, side, quantity, orderType, stop, target, activation, pendingID: String
    @Binding var selectedFollowers: Set<UUID>
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @Environment(\.scenePhase) private var phase
    @State private var followers: [BrokerAccountResponse] = []
    @State private var drafts: [UUID: CopyAccountTicketDraft] = [:]
    @State private var authorizations: [UUID: ManualAuthorizationStatus] = [:]
    @State private var results: [UUID: OfficialManualTicketPreview] = [:]
    @State private var errors: [UUID: String] = [:]
    @State private var message: String?
    @State private var operation: Task<Void, Never>?
    @State private var generation = UUID()
    @State private var configurationGeneration = UUID()
    @State private var busy = false
    private var signature: String { [symbol,side,quantity,orderType,stop,target,activation,pendingID,drafts.sorted { $0.key.uuidString < $1.key.uuidString }.map { $0.key.uuidString + $0.value.signature }.joined(separator: ";"),selectedFollowers.sorted { $0.uuidString < $1.uuidString }.description].joined(separator: "|") }
    var body: some View {
        Section("Copy this new trade · inactive") {
            Text("Manual entry does not require Copy Trader. Followers below come from your saved inactive configuration, not confirmed server enrollment. Existing positions are excluded.").font(.caption)
            if let message { Text(message).font(.caption) }
            ForEach(followers) { account in
                Toggle("\(account.displayName ?? "Aqua") · \(account.accountId)", isOn: Binding(get: { selectedFollowers.contains(account.id) }, set: { value in
                    if value {
                        if drafts[account.id] == nil { drafts[account.id] = initialDraft }
                        selectedFollowers.insert(account.id)
                    } else { selectedFollowers.remove(account.id) }
                }))
                if selectedFollowers.contains(account.id) {
                    Picker("Direction · \(account.accountId)", selection: draftBinding(account.id, \.side)) {
                        Text("BUY").tag("BUY"); Text("SELL").tag("SELL")
                    }.pickerStyle(.segmented)
                    Picker("Entry type · \(account.accountId)", selection: draftBinding(account.id, \.orderType)) {
                        Text("Market").tag("MARKET"); Text("Limit").tag("LIMIT"); Text("Stop").tag("STOP")
                    }.pickerStyle(.segmented)
                    Toggle("Use follower / master quantity ratio", isOn: draftBinding(account.id, \.proportional))
                    TextField(drafts[account.id]?.proportional == true ? "Quantity ratio" : "Fixed quantity", text: draftBinding(account.id, \.quantity)).keyboardType(.decimalPad)
                    if drafts[account.id]?.orderType != "MARKET" {
                        TextField("Entry price", text: draftBinding(account.id, \.activation)).keyboardType(.decimalPad)
                    }
                    TextField("Stop loss price", text: draftBinding(account.id, \.stop)).keyboardType(.decimalPad)
                    TextField("Take profit price (optional)", text: draftBinding(account.id, \.target)).keyboardType(.decimalPad)
                    Text("Chase currently requires a stop loss for entry risk qualification. This is application policy, not a general Aqua requirement.").font(.caption)
                }
            }
            if !selectedFollowers.isEmpty {
                Button("Review all participating accounts") { review() }.buttonStyle(.bordered)
                    .disabled(busy || !pendingID.isEmpty)
                if busy { ProgressView("Checking each account independently…") }
                if !pendingID.isEmpty { Text("Existing pending orders require their verified follower mappings; this new-entry review cannot amend them.").foregroundStyle(.orange) }
                Text("Copy submission is unavailable until server enrollment, lifecycle reconciliation and recovery policy are qualified and explicitly activated. Selecting followers never submits a master-only order.").font(.caption)
                ForEach([scope.accountID] + selectedFollowers.sorted(by: { $0.uuidString < $1.uuidString }), id: \.self) { id in
                    if let authorization = authorizations[id] {
                        Text("Account \(authorization.native_account_id) · authorization \(authorization.state) · \(authorization.actions.contains("ENTRY") ? "entry permission included" : "entry permission missing")").font(.caption)
                        if authorization.state == "NOT_GRANTED" { Text("Use this account’s existing Manage live positions & pending orders → Review account trading authorization. Other accounts’ grants do not apply.").font(.caption) }
                    }
                    if let p = results[id] {
                        VStack(alignment: .leading) {
                            Text("\(id == scope.accountID ? "Master" : "Follower") · \(p.native_account_id)").font(.headline)
                            Text("\(p.side) \(p.quantity) \(p.symbol) · \(p.order_type) · entry basis \(p.entry_basis)")
                            Text("SL \(reviewDraft(id).stop.isEmpty ? "none" : reviewDraft(id).stop) · TP \(reviewDraft(id).target.isEmpty ? "none" : reviewDraft(id).target)")
                            Text("Risk \(p.account_protection?.modeled_loss ?? "Unavailable") · margin \(p.account_protection?.required_margin ?? "Unavailable") · \(p.account_protection?.currency ?? "currency unavailable")")
                            Text(p.blockers.joined(separator: "; ")).font(.caption).foregroundStyle(.orange)
                            Text("Evidence \(p.observed_at) · PREPARED ONLY, NOT SUBMITTED").font(.caption)
                        }
                    }
                    if let error = errors[id] { Text(error).foregroundStyle(.orange) }
                }
                LabeledContent("Combined modeled risk", value: combinedRisk)
            }
        }
        .task(id: "\(session.sessionGeneration)|\(scope.accountID)|\(scope.connectionID)") { await loadConfiguration() }
        .onReceive(NotificationCenter.default.publisher(for: .ledgerTruthDidChange)) { _ in
            configurationGeneration = UUID()
            invalidate(); selectedFollowers = []; followers = []; drafts = [:]
            Task { await loadConfiguration() }
        }
        .onChange(of: signature) { _, _ in invalidate() }
        .onChange(of: phase) { _, value in
            if value != .active { configurationGeneration = UUID(); invalidate() }
            else { Task { await loadConfiguration() } }
        }
        .onDisappear { invalidate() }
    }
    private var combinedRisk: String {
        let ids = selectedFollowers.union([scope.accountID])
        guard Set(results.keys) == ids, errors.isEmpty else { return "Unavailable until every account passes" }
        let currencies = results.values.compactMap { $0.account_protection?.currency }
        let values = results.values.compactMap { p -> Decimal? in
            guard p.account_protection?.result == "RISK_CHECK_PASSED", let text = p.account_protection?.modeled_loss else { return nil }
            return Decimal(string: text)
        }
        guard values.count == ids.count, currencies.count == ids.count, Set(currencies).count == 1 else { return "Unavailable" }
        return NSDecimalNumber(decimal: values.reduce(0,+)).stringValue + " " + currencies[0]
    }
    private var initialDraft: CopyAccountTicketDraft {
        CopyAccountTicketDraft(side: side, orderType: orderType, quantity: "", stop: stop, target: target, activation: activation)
    }
    private func reviewDraft(_ id: UUID) -> CopyAccountTicketDraft {
        id == scope.accountID ? CopyAccountTicketDraft(side: side, orderType: orderType, quantity: quantity, stop: stop, target: target, activation: activation) : drafts[id] ?? initialDraft
    }
    private func draftBinding<T>(_ id: UUID, _ keyPath: WritableKeyPath<CopyAccountTicketDraft, T>) -> Binding<T> {
        Binding(get: { (drafts[id] ?? initialDraft)[keyPath: keyPath] }, set: { value in
            var draft = drafts[id] ?? initialDraft; draft[keyPath: keyPath] = value; drafts[id] = draft
        })
    }
    private func invalidate() { operation?.cancel(); generation = UUID(); busy = false; results = [:]; errors = [:]; authorizations = [:] }
    @MainActor private func loadConfiguration() async {
        invalidate(); selectedFollowers = []; followers = []; drafts = [:]
        let owner = session.sessionGeneration, loadGeneration = UUID()
        configurationGeneration = loadGeneration
        let key = "chase.copy.inactiveDraft." + APIRefreshKey.ownerScope(accessToken: accessToken)
        guard let data = UserDefaults.standard.data(forKey: key), let draft = try? JSONDecoder().decode(InactiveCopyDraft.self, from: data), draft.master == scope.accountID else {
            message = "No saved follower configuration for this master. Configure accounts in the existing Copy Trader screen; ordinary manual entry remains separate."; return
        }
        do {
            let rows = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: accessToken, force: true, includeInactive: true)
            guard !Task.isCancelled, configurationGeneration == loadGeneration, session.isCurrentSession(owner) else { return }
            let eligible = rows.filter { $0.isEligibleManualOrBrokerAccount && $0.connectionMode == "official_trader_api" && $0.connectionStatus == "connected" }
            let ids = Set([draft.master] + draft.followers)
            let connections = Dictionary(uniqueKeysWithValues: eligible.filter { ids.contains($0.id) }.compactMap { account in
                InactiveCopyDraft.connectionFingerprint(connection: account.brokerConnectionId, revision: account.accountLifecycleRevision).map { (account.id.uuidString, $0) }
            })
            guard draft.isEligible(roster: Set(eligible.map(\.id))), draft.matchesConnections(connections),
                  eligible.first(where: { $0.id == scope.accountID })?.brokerConnectionId.flatMap(UUID.init(uuidString:)) == scope.connectionID else {
                message = "Saved configuration no longer matches eligible account connections. Re-select in Copy Trader; no substitution was made."; return
            }
            followers = eligible.filter { draft.followers.contains($0.id) }
            message = "Saved configuration loaded. Explicitly select participating followers for this new trade. Live copying is OFF."
        } catch {
            guard !Task.isCancelled, configurationGeneration == loadGeneration, session.isCurrentSession(owner) else { return }
            message = "Follower configuration could not be checked. Manual ticket remains independent."
        }
    }
    private func review() {
        invalidate()
        guard !selectedFollowers.isEmpty, pendingID.isEmpty, ManualPositionManagementPolicy.permits(session.capabilityProfile) else { return }
        let id = generation, owner = session.sessionGeneration
        let selected = followers.filter { selectedFollowers.contains($0.id) }
        guard selected.count == selectedFollowers.count else { return }
        let inputs = selected.map { ($0, drafts[$0.id] ?? initialDraft) }
        busy = true
        operation = Task { @MainActor in
            defer { if generation == id { busy = false } }
            do {
                let auth = try await APIService.shared.manualAuthorizationStatus(account: scope.accountID, connection: scope.connectionID, accessToken: accessToken)
                guard !Task.isCancelled, generation == id, session.isCurrentSession(owner), UUID(uuidString: auth.account_id) == scope.accountID, UUID(uuidString: auth.connection_id) == scope.connectionID else { return }
                authorizations[scope.accountID] = auth
                let master = try await APIService.shared.previewOfficialManualTicket(scope: scope, symbol: symbol, side: side, quantity: quantity,
                    orderType: orderType, stop: stop, target: target.isEmpty ? nil : target,
                    activation: orderType == "MARKET" ? nil : activation, pendingID: nil, accessToken: accessToken)
                guard !Task.isCancelled, generation == id, session.isCurrentSession(owner), master.native_account_id == auth.native_account_id,
                      master.symbol == symbol, master.side == side, master.order_type == orderType else { return }
                results[scope.accountID] = master
            } catch { if generation == id { errors[scope.accountID] = "Master: \(error.localizedDescription). No order submitted." } }
            for (account, draft) in inputs {
                guard !Task.isCancelled, generation == id, session.isCurrentSession(owner), let connection = account.brokerConnectionId.flatMap(UUID.init(uuidString:)) else { return }
                guard draft.supportedChoice, let requested = draft.requestedQuantity(master: quantity) else {
                    errors[account.id] = "Account \(account.accountId): enter a positive quantity or ratio."; continue
                }
                do {
                    let auth = try await APIService.shared.manualAuthorizationStatus(account: account.id, connection: connection, accessToken: accessToken)
                    guard !Task.isCancelled, generation == id, session.isCurrentSession(owner), UUID(uuidString: auth.account_id) == account.id, UUID(uuidString: auth.connection_id) == connection else { return }
                    authorizations[account.id] = auth
                    let checked = try await APIService.shared.previewOfficialManualTicket(scope: OfficialManualTicketScope(accountID: account.id, connectionID: connection),
                        symbol: symbol, side: draft.side, quantity: requested, orderType: draft.orderType, stop: draft.stop,
                        target: draft.target.isEmpty ? nil : draft.target, activation: draft.orderType == "MARKET" ? nil : draft.activation,
                        pendingID: nil, accessToken: accessToken)
                    guard !Task.isCancelled, generation == id, session.isCurrentSession(owner), checked.native_account_id == account.accountId,
                          checked.symbol == symbol, checked.side == draft.side, checked.order_type == draft.orderType else { return }
                    results[account.id] = checked
                } catch { if generation == id, session.isCurrentSession(owner) { errors[account.id] = "Account \(account.accountId): \(error.localizedDescription). No order submitted." } }
            }
        }
    }
}
