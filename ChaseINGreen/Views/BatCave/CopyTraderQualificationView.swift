import SwiftUI

/// Local configuration inspection only. No enrollment, background work or broker calls.
struct CopyTraderQualificationView: View {
    let accounts: [BrokerAccountResponse]
    let accessToken: String
    @State private var quantity = "0.01"
    @State private var side = "BUY"
    @State private var stop = ""
    @State private var target = ""
    @State private var results: [UUID: String] = [:]
    @State private var previews: [UUID: OfficialManualTicketPreview] = [:]
    @State private var busy = false
    @State private var requestGeneration = UUID()
    @State private var operation: Task<Void, Never>?
    @Environment(\.scenePhase) private var phase
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @State private var master: UUID?
    @State private var followers = Set<UUID>()
    @State private var mode = "DIRECT"
    private var available: [BrokerAccountResponse] {
        accounts.filter { $0.isActive && $0.brokerConnectionId.flatMap(UUID.init(uuidString:)) != nil }
    }
    var body: some View {
        Group {
            if ManualPositionManagementPolicy.permits(session.capabilityProfile) {
                Form {
                    Section("Copy Trader · local qualification") {
                        Text("Not enrolled. Live copying is disabled. Selections below do not authorize trading or change any account.")
                        Picker("Operating mode", selection: $mode) {
                            Text("Direct Copy").tag("DIRECT")
                            Text("Intelligent Copy").tag("INTELLIGENT")
                        }
                        Text(mode == "DIRECT" ? "Direct Copy does not require Razer or inference." : "Intelligent Copy pauses new decisions when required inference is unavailable. Safe risk reduction does not require ML approval.")
                    }
                    Section("Master · your eligible Aqua accounts") {
                        ForEach(available) { account in
                            Button {
                                master = account.id; followers.remove(account.id)
                            } label: {
                                Label(label(account), systemImage: master == account.id ? "checkmark.circle.fill" : "circle")
                            }.buttonStyle(.bordered)
                        }
                        if available.isEmpty { Text("No eligible account records available. Account eligibility and provider permission still require independent verification.") }
                    }
                    Section("Followers · validate independently") {
                        ForEach(available.filter { $0.id != master }) { account in
                            Button {
                                if followers.contains(account.id) { followers.remove(account.id) } else { followers.insert(account.id) }
                            } label: {
                                Label(label(account), systemImage: followers.contains(account.id) ? "checkmark.square.fill" : "square")
                            }.buttonStyle(.bordered).disabled(master == nil)
                        }
                        Text("Margin, position size, daily loss, static/trailing drawdown and prop rules must pass separately for every follower. No automatic account substitution.")
                    }
                    Section("Read-only broker qualification") {
                        Button("Verify selected accounts and BTCUSD limits", systemImage: "checkmark.shield") { beginPreview(includeTicket: false) }
                            .buttonStyle(.borderedProminent).disabled(busy || master == nil || followers.isEmpty)
                        Text("Reads account state and instrument minimum/step only. No order preview, enrollment or position changes.").font(.caption)
                    }
                    Section("New entry preview · owner request withdrawn") {
                        Text("Existing master positions are excluded. This is a proposed new market entry, not a copy of retained exposure.")
                        Picker("Direction", selection: $side) { Text("BUY").tag("BUY"); Text("SELL").tag("SELL") }
                        TextField("Fixed quantity per account", text: $quantity).keyboardType(.decimalPad)
                        Text("0.01 is an editable draft, not a verified broker minimum.").font(.caption)
                        TextField("Stop-loss price (required)", text: $stop).keyboardType(.decimalPad)
                        TextField("Take-profit price (optional)", text: $target).keyboardType(.decimalPad)
                        Button("Verify accounts and preview new orders", systemImage: "doc.text.magnifyingglass") { beginPreview(includeTicket: true) }
                            .buttonStyle(.borderedProminent)
                            .disabled(true)
                        if busy { ProgressView("Reading each selected account independently…") }
                        ForEach(available.filter { $0.id == master || followers.contains($0.id) }) { account in
                            VStack(alignment: .leading) {
                                Text(label(account)).font(.headline)
                                Text(results[account.id] ?? "Not freshly verified")
                            }
                        }
                        combinedPreview
                        Text("Funds are not shared across accounts. Combined risk remains unavailable if any account lacks qualified evidence. No inferred prices, fills or copied positions.").font(.caption)
                    }
                    Section("Protection & controls") {
                        LabeledContent("Copying", value: "OFF · not activated")
                        LabeledContent("Account protection", value: "Live verification unavailable")
                        Button("Start Copying", systemImage: "play.circle") {}.buttonStyle(.borderedProminent).disabled(true)
                        Button("Pause Copying", systemImage: "pause.circle") {}.buttonStyle(.bordered).disabled(true)
                        Button("Stop Copying", systemImage: "stop.circle") {}.buttonStyle(.bordered).disabled(true)
                        Text("Start unavailable: live entry, event subscription and follower reconciliation are not qualified. Pause/Stop unavailable: no copy process is running.").font(.caption)
                        Text("Already inactive; there is no running copy process to pause. A future pause must not prevent safe position reduction or closure.").font(.caption)
                        Button("Clear local proposal", role: .destructive) { master = nil; followers = [] }.buttonStyle(.bordered)
                    }
                    Section("Decision history") {
                        Text("No Copy Trader execution history is connected. Manual or simulated history is not presented as copied execution.")
                    }
                }
            } else { ContentUnavailableView("Admin qualification access required", systemImage: "lock") }
        }.navigationTitle("Copy Trader").navigationBarTitleDisplayMode(.inline)
            .onChange(of: available.map(\.id)) { _, ids in
                if let selected = master, !ids.contains(selected) { master = nil; followers = [] }
                followers = followers.intersection(Set(ids))
            }
            .onChange(of: session.sessionGeneration) { _, _ in invalidate(); master = nil; followers = [] }
            .onChange(of: master) { _, _ in invalidate() }
            .onChange(of: followers) { _, _ in invalidate() }
            .onChange(of: quantity + side + stop + target + mode) { _, _ in invalidate() }
            .onChange(of: phase) { _, value in if value != .active { invalidate() } }
            .onDisappear { invalidate() }
            .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } } }
    }
    private var combinedRisk: String {
        let values: [Decimal] = previews.values.compactMap { preview in
            guard let text = preview.account_protection?.modeled_loss else { return nil }
            return Decimal(string: text)
        }
        let currencies = previews.values.compactMap { $0.account_protection?.currency }
        guard !previews.isEmpty, values.count == previews.count, currencies.count == previews.count, Set(currencies).count == 1 else { return "Unavailable" }
        return NSDecimalNumber(decimal: values.reduce(Decimal.zero, +)).stringValue + " " + currencies[0]
    }
    @ViewBuilder private var combinedPreview: some View {
        if previews.count == followers.count + 1, !previews.isEmpty {
            LabeledContent("Combined modeled loss", value: combinedRisk)
        }
    }
    private func invalidate() { operation?.cancel(); requestGeneration = UUID(); busy = false; results = [:]; previews = [:] }
    private func beginPreview(includeTicket: Bool) {
        invalidate()
        guard ManualPositionManagementPolicy.permits(session.capabilityProfile), let master,
              !followers.contains(master) else { return }
        let selected = available.filter { $0.id == master || followers.contains($0.id) }
        guard selected.count == followers.count + 1 else { return }
        let generation = requestGeneration, ownerSession = session.sessionGeneration
        let fixedQuantity = quantity, direction = side, sl = stop, tp = target
        busy = true
        operation = Task { @MainActor in
            defer { if generation == requestGeneration { busy = false } }
            for account in selected {
                guard !Task.isCancelled, generation == requestGeneration, session.isCurrentSession(ownerSession),
                      let raw = account.brokerConnectionId, let connection = UUID(uuidString: raw) else { return }
                do {
                    let context = try await APIService.shared.manualManagementContext(account: account.id, connection: connection, accessToken: accessToken)
                    guard !Task.isCancelled, generation == requestGeneration, session.isCurrentSession(ownerSession),
                        ManualPositionManagementPolicy.accepts(account: account.id, connection: connection, responseAccount: context.canonical_account,
                            responseConnection: context.connection, generation: ownerSession, currentGeneration: session.sessionGeneration),
                        context.native_account == account.accountId else { return }
                    results[account.id] = "Read authenticated · \(context.observed_at)\nBalance \(context.summary?.balance?.text ?? "unavailable") · Equity \(context.summary?.equity?.text ?? "unavailable") · Free funds \(context.summary?.freeFunds?.text ?? "unavailable")\nExisting positions: \(context.positions.count) — excluded from copying."
                    let catalog = try await APIService.shared.fetchMatchTraderInstruments(accountId: account.accountId, accessToken: accessToken,
                        forceRefresh: true, canonicalAccountID: account.id, connectionID: raw)
                    guard !Task.isCancelled, generation == requestGeneration, session.isCurrentSession(ownerSession) else { return }
                    guard let instrument = catalog.instruments?.first(where: { $0.symbol == "BTCUSD" }),
                          let minimum = instrument.minimumVolume, let step = instrument.volumeStep else {
                        results[account.id, default: ""] += "\nBTCUSD minimum/step unavailable; preview blocked."; continue
                    }
                    results[account.id, default: ""] += "\nBroker minimum \(minimum), step \(step)."
                    guard includeTicket else { continue }
                    let preview = try await APIService.shared.previewOfficialManualTicket(scope: OfficialManualTicketScope(accountID: account.id, connectionID: connection),
                        symbol: "BTCUSD", side: direction, quantity: fixedQuantity, orderType: "MARKET", stop: sl,
                        target: tp.isEmpty ? nil : tp, activation: nil, pendingID: nil, accessToken: accessToken)
                    guard !Task.isCancelled, generation == requestGeneration, session.isCurrentSession(ownerSession), preview.native_account_id == account.accountId else { return }
                    previews[account.id] = preview
                    results[account.id, default: ""] += "\n\(preview.side) \(preview.quantity) · proposed entry basis \(preview.entry_basis)\nSL \(sl) · TP \(tp.isEmpty ? "none" : tp)\nRisk \(preview.account_protection?.modeled_loss ?? "unavailable") · required margin \(preview.account_protection?.required_margin ?? "unavailable")\nFree margin \(preview.account_protection?.free_margin ?? "unavailable")\n\(preview.blockers.joined(separator: "; "))\nNOT SUBMITTED"
                } catch {
                    guard !Task.isCancelled, generation == requestGeneration, session.isCurrentSession(ownerSession) else { return }
                    results[account.id, default: ""] += "\nFresh preview unavailable: \(error.localizedDescription). No order submitted."
                }
            }
        }
    }
    private func label(_ account: BrokerAccountResponse) -> String {
        "\(account.displayName ?? account.accountName ?? "Aqua") · \(account.accountId)"
    }
}
