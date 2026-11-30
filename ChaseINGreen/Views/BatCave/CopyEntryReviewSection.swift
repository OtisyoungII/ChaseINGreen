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
    @State private var amounts: [UUID: String] = [:]
    @State private var proportional = false
    @State private var results: [UUID: OfficialManualTicketPreview] = [:]
    @State private var errors: [UUID: String] = [:]
    @State private var message: String?
    @State private var operation: Task<Void, Never>?
    @State private var generation = UUID()
    @State private var busy = false
    private var signature: String { [symbol,side,quantity,orderType,stop,target,activation,pendingID,String(proportional),amounts.sorted { $0.key.uuidString < $1.key.uuidString }.description,selectedFollowers.sorted { $0.uuidString < $1.uuidString }.description].joined(separator: "|") }
    var body: some View {
        Section("Copy this new trade · inactive") {
            Text("Manual entry does not require Copy Trader. Followers below come from your saved inactive configuration, not confirmed server enrollment. Existing positions are excluded.").font(.caption)
            if let message { Text(message).font(.caption) }
            Toggle("Proportional quantities", isOn: $proportional)
            ForEach(followers) { account in
                Toggle("\(account.displayName ?? "Aqua") · \(account.accountId)", isOn: Binding(get: { selectedFollowers.contains(account.id) }, set: { value in
                    if value { selectedFollowers.insert(account.id) } else { selectedFollowers.remove(account.id) }
                }))
                if selectedFollowers.contains(account.id) {
                    TextField(proportional ? "Follower / master quantity ratio" : "Fixed follower quantity", text: Binding(get: { amounts[account.id] ?? "" }, set: { amounts[account.id] = $0 })).keyboardType(.decimalPad)
                }
            }
            if !selectedFollowers.isEmpty {
                Button("Review all participating accounts") { review() }.buttonStyle(.bordered)
                    .disabled(busy || !pendingID.isEmpty)
                if busy { ProgressView("Checking each account independently…") }
                if !pendingID.isEmpty { Text("Existing pending orders require their verified follower mappings; this new-entry review cannot amend them.").foregroundStyle(.orange) }
                Text("Copy submission is unavailable until server enrollment, lifecycle reconciliation and recovery policy are qualified and explicitly activated. Selecting followers never submits a master-only order.").font(.caption)
                ForEach([scope.accountID] + selectedFollowers.sorted(by: { $0.uuidString < $1.uuidString }), id: \.self) { id in
                    if let p = results[id] {
                        VStack(alignment: .leading) {
                            Text("\(id == scope.accountID ? "Master" : "Follower") · \(p.native_account_id)").font(.headline)
                            Text("\(p.side) \(p.quantity) \(p.symbol) · \(p.order_type) · entry basis \(p.entry_basis)")
                            Text("SL \(stop.isEmpty ? "none" : stop) · TP \(target.isEmpty ? "none" : target)")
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
        .task(id: session.sessionGeneration) { await loadConfiguration() }
        .onChange(of: signature) { _, _ in invalidate() }
        .onChange(of: phase) { _, value in if value != .active { invalidate() } }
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
    private func invalidate() { operation?.cancel(); generation = UUID(); busy = false; results = [:]; errors = [:] }
    @MainActor private func loadConfiguration() async {
        invalidate(); selectedFollowers = []; followers = []
        let owner = session.sessionGeneration
        let key = "chase.copy.inactiveDraft." + APIRefreshKey.ownerScope(accessToken: accessToken)
        guard let data = UserDefaults.standard.data(forKey: key), let draft = try? JSONDecoder().decode(InactiveCopyDraft.self, from: data), draft.master == scope.accountID else {
            message = "No saved follower configuration for this master. Configure accounts in the existing Copy Trader screen; ordinary manual entry remains separate."; return
        }
        do {
            let rows = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: accessToken, force: false, includeInactive: true)
            guard !Task.isCancelled, session.isCurrentSession(owner) else { return }
            let eligible = rows.filter { $0.isEligibleManualOrBrokerAccount && $0.connectionMode == "official_trader_api" }
            let ids = Set([draft.master] + draft.followers)
            let connections = Dictionary(uniqueKeysWithValues: eligible.filter { ids.contains($0.id) }.compactMap { a in a.brokerConnectionId.map { (a.id.uuidString,$0.lowercased()) } })
            guard draft.isEligible(roster: Set(eligible.map(\.id))), draft.matchesConnections(connections),
                  connections[scope.accountID.uuidString] == scope.connectionID.uuidString.lowercased() else {
                message = "Saved configuration no longer matches eligible account connections. Re-select in Copy Trader; no substitution was made."; return
            }
            followers = eligible.filter { draft.followers.contains($0.id) }
            message = "Saved configuration loaded. Explicitly select participating followers for this new trade. Live copying is OFF."
        } catch { message = "Follower configuration could not be checked. Manual ticket remains independent." }
    }
    private func review() {
        invalidate()
        guard !selectedFollowers.isEmpty, pendingID.isEmpty, ManualPositionManagementPolicy.permits(session.capabilityProfile) else { return }
        let id = generation, owner = session.sessionGeneration
        let selected = followers.filter { selectedFollowers.contains($0.id) }
        guard selected.count == selectedFollowers.count else { return }
        let inputs = selected.map { ($0, amounts[$0.id] ?? "") }
        busy = true
        operation = Task { @MainActor in
            defer { if generation == id { busy = false } }
            do {
                let master = try await APIService.shared.previewOfficialManualTicket(scope: scope, symbol: symbol, side: side, quantity: quantity,
                    orderType: orderType, stop: stop, target: target.isEmpty ? nil : target,
                    activation: orderType == "MARKET" ? nil : activation, pendingID: nil, accessToken: accessToken)
                guard !Task.isCancelled, generation == id, session.isCurrentSession(owner) else { return }
                results[scope.accountID] = master
            } catch { if generation == id { errors[scope.accountID] = "Master review unavailable; no order submitted." } }
            for (account, amount) in inputs {
                guard !Task.isCancelled, generation == id, session.isCurrentSession(owner), let connection = account.brokerConnectionId.flatMap(UUID.init(uuidString:)) else { return }
                guard let requested = CopyTicketQuantity.requested(master: quantity, value: amount, proportional: proportional) else {
                    errors[account.id] = "Account \(account.accountId): enter a positive quantity or ratio."; continue
                }
                do {
                    let sized = try await APIService.shared.calculateOfficialManualSize(scope: OfficialManualTicketScope(accountID: account.id, connectionID: connection),
                        symbol: symbol, side: side, mode: "FIXED", amount: requested, orderType: orderType, stop: stop, target: target.isEmpty ? nil : target,
                        activation: orderType == "MARKET" ? nil : activation, pendingID: nil, accessToken: accessToken)
                    guard !Task.isCancelled, generation == id, session.isCurrentSession(owner), sized.account_id == account.id,
                          sized.connection_id == connection, sized.ticket.native_account_id == account.accountId else { return }
                    results[account.id] = sized.ticket
                } catch { if generation == id { errors[account.id] = "Account \(account.accountId): independent sizing/risk qualification unavailable. No order submitted." } }
            }
        }
    }
}
