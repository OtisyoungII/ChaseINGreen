import SwiftUI

/// Inactive owner-scoped draft and bounded authenticated verification; no copy activation.
struct CopyTraderQualificationView: View {
    let accounts: [BrokerAccountResponse]
    let accessToken: String
    @State private var roster: [BrokerAccountResponse] = []
    @State private var rosterLoading = true
    @State private var rosterError: String?
    @State private var rosterGeneration = UUID()
    @State private var quantity = "0.01"
    @State private var side = "BUY"
    @State private var stop = ""
    @State private var target = ""
    @State private var results: [UUID: String] = [:]
    @State private var previews: [UUID: OfficialManualTicketPreview] = [:]
    @State private var busy = false
    @State private var verifiedAccounts = Set<UUID>()
    @State private var excludedMasterPositions: [String] = []
    @State private var verifiedAt: Date?
    @State private var savedAt: Date?
    @State private var verificationFailed = false
    @State private var progress = ""
    @State private var restoredDraft = false
    private var draftKey: String { "chase.copy.inactiveDraft." + APIRefreshKey.ownerScope(accessToken: accessToken) }
    private func connections(for ids: Set<UUID>) -> [String: String] {
        Dictionary(uniqueKeysWithValues: available.filter { ids.contains($0.id) }.compactMap { account in
            InactiveCopyDraft.connectionFingerprint(connection: account.brokerConnectionId, revision: account.accountLifecycleRevision).map { (account.id.uuidString, $0) }
        })
    }
    private var matchingSavedDraft: InactiveCopyDraft? {
        guard let data = UserDefaults.standard.data(forKey: draftKey),
              let draft = try? JSONDecoder().decode(InactiveCopyDraft.self, from: data),
              draft.master == master, Set(draft.followers) == followers, draft.mode == mode,
              draft.quantity == quantity, draft.isEligible(roster: Set(available.map(\.id))),
              draft.matchesConnections(connections(for: Set([draft.master] + draft.followers))) else { return nil }
        return draft
    }
    private var lifecycle: String {
        if busy { return "Verifying" }
        if verificationFailed { return "Failed · see account results" }
        if let savedAt = savedAt ?? matchingSavedDraft?.savedAt { return "Saved on this device · inactive · " + savedAt.formatted(date: .omitted, time: .standard) }
        if let verifiedAt { return "Verified reads · " + verifiedAt.formatted(date: .omitted, time: .standard) }
        return "Selected · unsaved configuration"
    }
    @State private var requestGeneration = UUID()
    @State private var operation: Task<Void, Never>?
    @Environment(\.scenePhase) private var phase
    @State private var resumedFromBackground = false
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @State private var master: UUID?
    @State private var followers = Set<UUID>()
    @State private var mode = "DIRECT"
    private var available: [BrokerAccountResponse] {
        roster.filter {
            ["aqua", "aqua_funded", "match_trader"].contains($0.broker.lowercased())
                && $0.isActive && $0.accountStatus?.lowercased() == "active"
                && ($0.participationState ?? "active") == "active"
                && $0.connectionMode == "official_trader_api" && $0.connectionStatus == "connected"
                && $0.brokerConnectionId.flatMap(UUID.init(uuidString:)) != nil
        }
    }
    var body: some View {
        Group {
            if ManualPositionManagementPolicy.permits(session.capabilityProfile) {
                Form {
                    Section("Copy Trader · local qualification") {
                        LabeledContent("Configuration", value: lifecycle)
                        Text("Server copying: OFF. No running service or activation is confirmed. Saving an inactive device draft does not enroll accounts or authorize trading.")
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
                            .buttonStyle(.borderedProminent).disabled(busy || rosterLoading || master == nil || followers.isEmpty)
                        if rosterLoading { ProgressView("Refreshing account eligibility…") }
                        if let rosterError { Text(rosterError) }
                        if master == nil { Text("Select an eligible master account to verify.").font(.caption) }
                        else if followers.isEmpty { Text("Select at least one eligible follower to verify.").font(.caption) }
                        Button("Refresh account eligibility", systemImage: "arrow.clockwise") { Task { await refreshRoster() } }
                            .buttonStyle(.bordered).disabled(rosterLoading || busy)
                        Text("Reads account state and instrument minimum/step only. No order preview, enrollment or position changes.").font(.caption)
                        if busy { ProgressView(progress) }
                        ForEach(available.filter { $0.id == master || followers.contains($0.id) }) { account in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(label(account)).font(.headline)
                                Text(results[account.id] ?? "Selected · awaiting verification")
                            }
                        }
                        Button("Save inactive configuration", systemImage: "square.and.arrow.down") { saveDraft() }
                            .buttonStyle(.bordered)
                            .disabled(busy || verifiedAt == nil || verifiedAccounts.count != followers.count + 1)
                        if savedAt != nil || matchingSavedDraft != nil { Text("Saved only on this device. Fresh verification is required after reopening or changing accounts; live copying is unavailable.").font(.caption) }

                    }
                    Section("Master account manual entry") {
                        if let master {
                            NewTradeButton(accessToken: accessToken, accountID: master)
                            Text("Uses the same manual ticket. Choose an instrument there; copying remains OFF.").font(.caption)
                        } else { Text("Select a master account to open its existing order ticket.") }
                    }
                    Section("Protection & controls") {
                        LabeledContent("Copying", value: "OFF · not activated")
                        LabeledContent("Account protection", value: "Live verification unavailable")
                        Button("Start Copying", systemImage: "play.circle") {}.buttonStyle(.borderedProminent).disabled(true)
                        Button("Pause Copying", systemImage: "pause.circle") {}.buttonStyle(.bordered).disabled(true)
                        Button("Stop Copying", systemImage: "stop.circle") {}.buttonStyle(.bordered).disabled(true)
                        Text("Start unavailable: live entry, event subscription and follower reconciliation are not qualified. Pause/Stop unavailable: no copy process is running.").font(.caption)
                        Text("Already inactive; there is no running copy process to pause. A future pause must not prevent safe position reduction or closure.").font(.caption)
                        Button("Clear saved draft and selection", role: .destructive) { UserDefaults.standard.removeObject(forKey: draftKey); savedAt = nil; master = nil; followers = [] }.buttonStyle(.bordered)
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
            .task { await refreshRoster(); restoreDraft() }
            .onReceive(NotificationCenter.default.publisher(for: .ledgerTruthDidChange)) { _ in
                invalidate(); Task { await refreshRoster() }
            }
            .onChange(of: session.sessionGeneration) { _, _ in invalidate(); master = nil; followers = [] }
            .onChange(of: master) { _, _ in invalidate() }
            .onChange(of: followers) { _, _ in invalidate() }
            .onChange(of: quantity + side + stop + target + mode) { _, _ in invalidate() }
            .onChange(of: phase) { _, value in
                if value == .background {
                    resumedFromBackground = true; invalidate(); rosterGeneration = UUID()
                } else if value == .active, resumedFromBackground {
                    resumedFromBackground = false
                    Task { await refreshRoster() }
                }
            }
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
    @MainActor private func refreshRoster() async {
        let generation = UUID(), ownerSession = session.sessionGeneration
        rosterGeneration = generation; rosterLoading = true; rosterError = nil
        invalidate()
        defer { if rosterGeneration == generation { rosterLoading = false } }
        do {
            let fresh = try await AppRefreshCoordinator.shared.brokerAccounts(accessToken: accessToken, force: true)
            guard rosterGeneration == generation, session.isCurrentSession(ownerSession) else { return }
            let previous = Dictionary(uniqueKeysWithValues: roster.map { ($0.id, $0) })
            let changed = Set(fresh.compactMap { account -> UUID? in
                guard let old = previous[account.id] else { return nil }
                return old.accountLifecycleRevision != account.accountLifecycleRevision || old.brokerConnectionId != account.brokerConnectionId ? account.id : nil
            })
            roster = fresh
            let eligible = Set(available.map(\.id)).subtracting(changed)
            if let id = master, !eligible.contains(id) { master = nil }
            followers.formIntersection(eligible)
            if !changed.isEmpty { UserDefaults.standard.removeObject(forKey: draftKey) }
        } catch {
            guard rosterGeneration == generation, session.isCurrentSession(ownerSession) else { return }
            // A failed informational refresh is not evidence of disconnection.
            // Preserve the mounted manual ticket; execution still verifies live identity.
            rosterError = "Account eligibility unavailable. Refresh before verifying; no permission or trade was changed."
        }
    }
    private func invalidate() { operation?.cancel(); requestGeneration = UUID(); busy = false; results = [:]; previews = [:]; verifiedAt = nil; verifiedAccounts = []; verificationFailed = false; savedAt = nil }
    private func saveDraft() {
        guard let master, let verifiedAt, Date().timeIntervalSince(verifiedAt) < 120,
              verifiedAccounts == followers.union([master]), !busy else { return }
        let now = Date()
        let draft = InactiveCopyDraft(master: master, followers: Array(followers), mode: mode, quantity: quantity, savedAt: now,
            connections: connections(for: followers.union([master])), excludedMasterPositions: excludedMasterPositions)
        guard draft.connections.count == followers.count + 1 else { return }
        guard let data = try? JSONEncoder().encode(draft) else { return }
        UserDefaults.standard.set(data, forKey: draftKey); savedAt = now
    }
    private func restoreDraft() {
        guard !restoredDraft else { return }; restoredDraft = true
        guard let data = UserDefaults.standard.data(forKey: draftKey),
              let draft = try? JSONDecoder().decode(InactiveCopyDraft.self, from: data),
              draft.isEligible(roster: Set(available.map(\.id))),
              draft.matchesConnections(connections(for: Set([draft.master] + draft.followers))) else { return }
        master = draft.master; followers = Set(draft.followers); mode = draft.mode; quantity = draft.quantity
        // Restored selections are deliberately unverified; never restore Active or an old verification receipt.
    }
    private func beginPreview(includeTicket: Bool) {
        invalidate()
        guard rosterError == nil, ManualPositionManagementPolicy.permits(session.capabilityProfile), let master,
              !followers.contains(master) else { return }
        let selected = available.filter { $0.id == master || followers.contains($0.id) }
        guard selected.count == followers.count + 1 else { return }
        let generation = requestGeneration, ownerSession = session.sessionGeneration
        let fixedQuantity = quantity, direction = side, sl = stop, tp = target
        busy = true
        operation = Task { @MainActor in
            defer {
                if generation == requestGeneration {
                    busy = false
                    if verifiedAccounts.count == selected.count { verifiedAt = Date() }
                    else { verificationFailed = true }
                }
            }
            for (index, account) in selected.enumerated() {
                progress = "Verifying \(index + 1) of \(selected.count) · \(label(account))"
                results[account.id] = "Verifying authenticated account and BTCUSD limits…"
                guard !Task.isCancelled, generation == requestGeneration, session.isCurrentSession(ownerSession),
                      let raw = account.brokerConnectionId, let connection = UUID(uuidString: raw) else { return }
                do {
                    let context = try await APIService.shared.manualManagementContext(account: account.id, connection: connection, accessToken: accessToken, verifySymbol: "BTCUSD")
                    guard !Task.isCancelled, generation == requestGeneration, session.isCurrentSession(ownerSession),
                        ManualPositionManagementPolicy.accepts(account: account.id, connection: connection, responseAccount: context.canonical_account,
                            responseConnection: context.connection, generation: ownerSession, currentGeneration: session.sessionGeneration),
                        context.native_account == account.accountId else { return }
                    guard CopyReadVerificationPolicy.isFresh(context.observed_at), context.summary?.balance != nil,
                          context.summary?.equity != nil, context.summary?.freeFunds != nil else {
                        results[account.id] = "Failed · fresh complete account balances unavailable"; continue
                    }
                    if account.id == master { excludedMasterPositions = context.positions.map(\.id) }
                    results[account.id] = "Read authenticated · \(context.observed_at)\nBalance \(context.summary?.balance?.text ?? "unavailable") · Equity \(context.summary?.equity?.text ?? "unavailable") · Free funds \(context.summary?.freeFunds?.text ?? "unavailable")\nExisting positions: \(context.positions.count) — excluded from copying."
                    guard let instrument = context.economics, instrument.symbol == "BTCUSD",
                          let minimumText = instrument.volumeMin?.text, let stepText = instrument.volumeStep?.text,
                          let minimum = Decimal(string: minimumText), let step = Decimal(string: stepText), minimum > 0, step > 0 else {
                        results[account.id, default: ""] += "\nBTCUSD minimum/step unavailable; preview blocked."; continue
                    }
                    results[account.id, default: ""] += "\nBroker minimum \(minimum), step \(step). Verified at \(Date().formatted(date: .omitted, time: .standard)). Read verification only; token trading grants and prop risk are not established."
                    verifiedAccounts.insert(account.id)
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
        account.displayName ?? ((account.accountName == account.accountId || account.accountName == nil) ? "Aqua · \(account.accountId)" : "\(account.accountName!) · \(account.accountId)")
    }
}
