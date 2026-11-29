import SwiftUI

/// Existing Broker Room account surface. No timer, automatic refresh or entry order.
struct ManualPositionManagementView: View {
    let account: BrokerAccountResponse
    let connection: UUID
    let accessToken: String
    var initialPositionID: String? = nil
    var pendingOnly = false
    @ObservedObject private var session = AuthSessionCoordinator.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var context: ManualManagementContext?
    @State private var openedInitialEditor = false
    @State private var reviewedEditorAction: ManualManagementPreview?
    @State private var reviewedBatch: ManualBatchClose?
    @State private var batchPreview: ManualBatchClose?
    @State private var unresolvedBatch: ManualBatchClose?
    @State private var editorTarget: ManualBrokerTarget?
    @State private var selectedTarget: ManualBrokerTarget?
    @State private var action: ManualManagementAction = .stop
    @State private var value = ""
    @State private var preview: ManualManagementPreview?
    @State private var unresolved: ManualManagementPreview?
    @State private var busy = false
    @State private var message: String?
    @State private var generation: UInt64 = 0
    @State private var operation: Task<Void, Never>?
    @State private var submitted = Set<String>()
    @State private var authorizationPreview: ManualAuthorizationPreview?
    @State private var tokenRightsConfirmed = false
    @State private var showRevokeAuthorization = false
    @State private var protectionTarget: String?
    private var permitted: Bool { ManualPositionManagementPolicy.permits(session.capabilityProfile) }

    var body: some View {
        Group {
            if permitted {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Label("LIVE · Aqua / MatchTrader", systemImage: "exclamationmark.shield").font(.headline)
                        Text(account.displayName ?? account.accountName ?? "Selected account")
                        Text("Account \(account.accountId)").font(.subheadline.monospaced())
                        Text("Canonical \(account.id)\nConnection \(connection)").font(.caption).textSelection(.enabled)
                        Text("Manage existing exposure only. No new orders here. Native trailing stops are unavailable until provider support is verified.").font(.callout)
                        Button("Verify current broker state", systemImage: "arrow.clockwise") { start { await load() } }
                            .buttonStyle(.bordered).disabled(busy)
                        Button("Check manual authorization", systemImage: "person.badge.shield.checkmark") { start { await checkAuthorization() } }
                            .buttonStyle(.bordered).disabled(busy)
                        Button("Revoke this account's manual authorization", role: .destructive) { showRevokeAuthorization = true }
                            .buttonStyle(.bordered).disabled(busy)
                        if busy { ProgressView() }
                        if let message { Text(message).font(.callout).accessibilityIdentifier("manual-management-status") }
                        if let unresolved {
                            Text("Submission or reconciliation unresolved. Do not resubmit.").foregroundStyle(.orange)
                            Button("Check broker result — never resend", systemImage: "checkmark.shield") {
                                start { await submit(unresolved, reconcileOnly: true) }
                            }.buttonStyle(.bordered).disabled(busy)
                        }
                        if let unresolvedBatch {
                            Text("Batch result unresolved. Unsubmitted positions are not closed automatically.").foregroundStyle(.orange)
                            Button("Check batch broker results — never resend") { start { await submitBatch(unresolvedBatch, reconcileOnly: true) } }.buttonStyle(.bordered).disabled(busy)
                        }
                        if let context {
                            Text("Broker evidence \(readable(context.observed_at))").font(.caption)
                            if let reason = context.disabled_reason { Text(reason).foregroundStyle(.orange) }
                            if !pendingOnly {
                                if context.positions.isEmpty { Text("Broker confirmed no open positions in this read.") }
                                if let initialPositionID, !context.positions.contains(where: { $0.id == initialPositionID }) {
                                    Text("Selected position is absent from this broker read. No other position was substituted.").foregroundStyle(.orange)
                                }
                                ForEach(context.positions.filter { initialPositionID == nil || $0.id == initialPositionID }) { position in
                                    targetRow(position, pending: false, context: context)
                                }
                            }
                            Text("Pending orders").font(.headline)
                            if context.pending.isEmpty { Text("Broker confirmed no pending orders in this read.") }
                            ForEach(context.pending) { order in targetRow(order, pending: true, context: context) }
                        }
                        if let selectedTarget {
                            Divider()
                            Text("\(action.label) · \(selectedTarget.symbol) · \(selectedTarget.id)").font(.headline)
                            Toggle("I confirm this token permits the selected operation in MatchTrader", isOn: $tokenRightsConfirmed)
                            Button("Review authorization for this position", systemImage: "person.badge.shield.checkmark") {
                                start { await prepareAuthorization() }
                            }.buttonStyle(.bordered).disabled(busy || !tokenRightsConfirmed)
                            Text("Authorization is limited to this account, position and operation for 15 minutes. It does not activate the server or submit a trade.").font(.caption)
                            if action.needsValue {
                                TextField(action == .partial ? "Exact quantity to close" : "Protection price", text: $value)
                                    .textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                            }
                            if action == .breakEven { Text("Stop at recorded entry price; fees, gaps and slippage can still produce a loss.").font(.caption) }
                            Button("Review exact action", systemImage: "doc.text.magnifyingglass") { start { await prepare() } }
                                .buttonStyle(.borderedProminent).disabled(busy || unresolved != nil || (action.needsValue && Decimal(string: value) == nil))
                            Button("Cancel selection", role: .cancel) { self.selectedTarget = nil; preview = nil; value = "" }.buttonStyle(.bordered)
                        }
                    }.padding()
                }
            } else { ContentUnavailableView("Admin access required", systemImage: "lock") }
        }
        .navigationTitle("Manage live exposure").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $preview) { item in confirmation(item) }
        .sheet(item: $authorizationPreview) { item in authorizationConfirmation(item) }
        .confirmationDialog("Revoke manual authorization for Aqua \(account.accountId)?", isPresented: $showRevokeAuthorization, titleVisibility: .visible) {
            Button("Revoke exact account scope", role: .destructive) { start { await checkAuthorization(revoke: true) } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("This blocks future actions under the grant. It does not undo a broker action already sent; unresolved actions still require readback.") }
        .sheet(item: $batchPreview) { item in batchConfirmation(item) }
        .sheet(item: $editorTarget, onDismiss: {
            if let reviewed = reviewedEditorAction { reviewedEditorAction = nil; preview = reviewed }
            if let reviewed = reviewedBatch { reviewedBatch = nil; batchPreview = reviewed }
        }) { target in
            AquaOfficialPositionEditor(target: target, account: account, connection: connection, accessToken: accessToken, reviewBatch: prepareBatch) { target, action, value, individual in
                let sessionID = session.sessionGeneration
                guard permitted else { throw CancellationError() }
                let result = try await APIService.shared.qualifyManualManagement(account: account.id, connection: connection,
                    action: action, target: target.id, symbol: target.symbol, value: value, accessToken: accessToken)
                guard permitted, session.isCurrentSession(sessionID),
                      ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                        responseAccount: result.account_id, responseConnection: result.connection_id,
                        generation: sessionID, currentGeneration: session.sessionGeneration),
                      result.target_id == target.id, result.action == action.rawValue else { throw CancellationError() }
                if individual, result.qualified, result.blockers.isEmpty, context?.actions[action.rawValue] == true {
                    let reviewed = try await APIService.shared.previewManualManagement(account: account.id, connection: connection,
                        action: action, target: target.id, symbol: target.symbol, value: value, accessToken: accessToken)
                    guard permitted, session.isCurrentSession(sessionID),
                          reviewed.target_id == target.id, reviewed.action == action.rawValue,
                          ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                            responseAccount: reviewed.account_id, responseConnection: reviewed.connection_id,
                            generation: sessionID, currentGeneration: session.sessionGeneration) else { throw CancellationError() }
                    reviewedEditorAction = reviewed; editorTarget = nil
                    return "Review the exact action confirmation. Nothing has been submitted."
                }
                return "\(action.label): \(result.qualified ? "fresh identity/input checks passed; live compatibility not certified" : "not qualified"). No broker action sent. "
                    + result.blockers.map(ManualPositionManagementPolicy.blockerDescription).joined(separator: " ")
            }
        }
        .task {
            if permitted && (initialPositionID != nil || pendingOnly) { await load() }
        }
        .onDisappear { invalidate() }
        .onChange(of: session.sessionGeneration) { _, _ in invalidate(); context = nil; selectedTarget = nil; editorTarget = nil; unresolved = nil; unresolvedBatch = nil; submitted.removeAll() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { invalidate(); context = nil } }
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } } }
    }

    private func targetRow(_ target: ManualBrokerTarget, pending: Bool, context: ManualManagementContext) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(target.symbol) · \(target.side) · quantity \(target.volume.text)").font(.headline)
            Text("ID \(target.id) · SL \(target.slPrice?.text ?? "not reported") · TP \(target.tpPrice?.text ?? "not reported")").font(.caption)
            if !pending {
                Button("Edit position — Aqua position editor", systemImage: "square.and.pencil") { editorTarget = target }
                    .buttonStyle(.borderedProminent)
                Button("Manage Protection", systemImage: "shield") {
                    protectionTarget = protectionTarget == target.id ? nil : target.id
                }.buttonStyle(.bordered).frame(minHeight: 44)
            }
            ForEach(pending ? [.cancel] : (protectionTarget == target.id ? [.stop, .target, .breakEven, .partial, .close] : [.partial, .close])) { (choice: ManualManagementAction) in
                Button(choice.label) { selectedTarget = target; action = choice; value = ""; preview = nil; tokenRightsConfirmed = false; authorizationPreview = nil }
                    .buttonStyle(.bordered).frame(minHeight: 44)
                    .disabled(busy || unresolved != nil)
                if context.actions[choice.rawValue] != true {
                    Text((context.action_blockers?[choice.rawValue] ?? [context.disabled_reason ?? "Action authorization unavailable"]).map(ManualPositionManagementPolicy.blockerDescription).joined(separator: " "))
                        .font(.caption).foregroundStyle(.orange)
                }
            }
        }.padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func confirmation(_ item: ManualManagementPreview) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Confirm LIVE management action").font(.headline)
                    Text("Aqua / MatchTrader · \(item.native_account_id)\n\(item.before.symbol) · \(item.before.side) · \(item.before.volume.text)\nTarget \(item.target_id)")
                    Text(ManualManagementAction(rawValue: item.action)?.label ?? item.action)
                    Text("Current SL \(item.before.slPrice?.text ?? "not reported") · TP \(item.before.tpPrice?.text ?? "not reported")")
                    ForEach(item.changes.keys.sorted(), id: \.self) { key in Text("\(key): \(item.changes[key]!.text)") }
                    Text("Expires \(readable(item.expires_at)). Broker state is reverified before sending. An acknowledgment is not confirmed success.").font(.caption)
                    Text("Partial/full closes realize exposure at broker execution prices; final P/L and costs are unknown until reconciliation.").font(.caption)
                    if context?.actions[item.action] != true {
                        Text((context?.action_blockers?[item.action] ?? [context?.disabled_reason ?? "Verify current broker state before confirmation."])
                            .map(ManualPositionManagementPolicy.blockerDescription).joined(separator: " "))
                            .foregroundStyle(.orange)
                    }
                    Button("Confirm this exact live action", role: .destructive) {
                        preview = nil; start { await submit(item, reconcileOnly: false) }
                    }.buttonStyle(.borderedProminent).disabled(busy || submitted.contains(item.id) || !permitted || context?.actions[item.action] != true)
                    Button("Cancel", role: .cancel) { preview = nil }.buttonStyle(.bordered)
                }.padding()
            }.navigationTitle("Review action").navigationBarTitleDisplayMode(.inline)
        }
    }

    @MainActor private func prepareBatch(_ ids: [String], _ symbol: String) async throws -> String {
        let g = generation, sessionID = session.sessionGeneration
        guard permitted else { throw CancellationError() }
        let result = try await APIService.shared.prepareManualBatch(account: account.id, connection: connection, symbol: symbol, targets: ids, accessToken: accessToken)
        guard current(g,sessionID), result.matches(account: account.id, connection: connection, targets: Set(ids)) else { throw CancellationError() }
        reviewedBatch = result; editorTarget = nil
        return "Review these exact position closures. Nothing submitted."
    }
    private func batchConfirmation(_ item: ManualBatchClose) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Confirm LIVE position closures").font(.headline)
                    Text("Aqua / MatchTrader · \(item.native_account_id) · \(item.symbol)")
                    ForEach(item.children) { child in
                        Text("\(child.target_id) · \(child.before.side) · \(child.before.volume.text)")
                    }
                    Text("Expires \(readable(item.expires_at)). Each position closes separately at broker execution prices. An unverified result stops the batch; it is never blindly retried.").font(.caption)
                    if context?.actions["CLOSE_POSITION"] != true { Text("Manual close authorization is unavailable. No broker action can be submitted.").foregroundStyle(.orange) }
                    Button("Confirm these exact live closures", role: .destructive) { batchPreview = nil; start { await submitBatch(item, reconcileOnly: false) } }
                        .buttonStyle(.borderedProminent).disabled(busy || !permitted || submitted.contains(item.id) || context?.actions["CLOSE_POSITION"] != true)
                    Button("Cancel", role: .cancel) { batchPreview = nil }.buttonStyle(.bordered)
                }.padding()
            }.navigationTitle("Review action").navigationBarTitleDisplayMode(.inline)
        }
    }
    @MainActor private func submitBatch(_ item: ManualBatchClose, reconcileOnly: Bool) async {
        guard permitted, item.matches(account: account.id, connection: connection), reconcileOnly || !submitted.contains(item.id) else { return }
        let g = generation, sessionID = session.sessionGeneration; busy = true
        if !reconcileOnly { submitted.insert(item.id); unresolvedBatch = item }
        defer { if current(g,sessionID) { busy = false } }
        do {
            let result = try await APIService.shared.confirmManualBatch(item, account: account.id, connection: connection, accessToken: accessToken, reconcileOnly: reconcileOnly)
            guard current(g,sessionID), result.matches(account: account.id, connection: connection, targets: Set(item.children.map(\.target_id))) else { return }
            unresolvedBatch = result.verified ? nil : result
            message = result.verified ? "Every selected closure independently reconciled." : "Batch stopped or unresolved. Check broker results; do not resubmit."
            context = nil
        } catch { if current(g,sessionID) { message = "Batch response interrupted or blocked. Check broker results; never resend automatically." } }
    }

    private func authorizationConfirmation(_ item: ManualAuthorizationPreview) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Authorize one manual operation type").font(.headline)
                    Text("Aqua account \(item.proposal.native_account_id) · \(item.proposal.symbols.joined(separator: ", "))")
                    Text("Position/order \(item.proposal.target_ids.joined(separator: ", "))")
                    Text(item.proposal.actions.map { ManualManagementAction(rawValue: $0)?.label ?? $0 }.joined(separator: ", "))
                    Text("Scope lasts 15 minutes. Every broker mutation still requires a separate exact-action confirmation. Server activation remains separate. No Copy Trader or Auto Trader authority is granted.")
                    Text("Token rights: owner reported. Broker mutation acceptance: not yet verified.").font(.caption)
                    Text("Review expires \(readable(item.proposal.confirmation_expires_at))").font(.caption)
                    Button("Authorize this exact scope", systemImage: "checkmark.shield") {
                        authorizationPreview = nil; start { await confirmAuthorization(item) }
                    }.buttonStyle(.borderedProminent).disabled(busy || !permitted)
                    Button("Cancel", role: .cancel) { authorizationPreview = nil }.buttonStyle(.bordered)
                }.padding()
            }.navigationTitle("Review authorization").navigationBarTitleDisplayMode(.inline)
        }
    }
    @MainActor private func checkAuthorization(revoke: Bool = false) async {
        guard permitted else { return }
        let g = generation, s = session.sessionGeneration; busy = true
        defer { if current(g,s) { busy = false } }
        do {
            if revoke { try await APIService.shared.revokeManualAuthorization(account: account.id, connection: connection, accessToken: accessToken) }
            guard current(g,s) else { return }
            let result = try await APIService.shared.manualAuthorizationStatus(account: account.id, connection: connection, accessToken: accessToken)
            guard current(g,s), ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                responseAccount: result.account_id, responseConnection: result.connection_id, generation: s, currentGeneration: session.sessionGeneration) else { return }
            message = "Authorization: \(result.state). Management gate: \(result.management_enabled ? "ON" : "OFF"). Entry gate: \(result.entry_enabled ? "ON" : "OFF"). Actions: \(result.actions.joined(separator: ", ")). No broker action sent."
            if revoke { preview = nil; context = nil }
        } catch { if current(g,s) { message = "Authorization status unavailable. Do not assume the grant changed. Check again; no broker action sent." } }
    }
    @MainActor private func prepareAuthorization() async {
        guard permitted, tokenRightsConfirmed, let target = selectedTarget else { return }
        let g = generation, s = session.sessionGeneration, requestedAction = action; busy = true
        defer { if current(g,s) { busy = false } }
        do {
            let item = try await APIService.shared.previewManualAuthorization(account: account.id, connection: connection,
                target: target, action: requestedAction, accessToken: accessToken)
            guard current(g,s), selectedTarget?.id == target.id, action == requestedAction,
                  item.matches(account: account.id, connection: connection, target: target.id, symbol: target.symbol, action: requestedAction.rawValue) else { return }
            authorizationPreview = item
        } catch { if current(g,s) { message = "Authorization review unavailable. The server must support scoped grants and verify this exact active account and target. Nothing activated or submitted." } }
    }
    @MainActor private func confirmAuthorization(_ item: ManualAuthorizationPreview) async {
        guard permitted, let target = selectedTarget,
              item.matches(account: account.id, connection: connection, target: target.id, symbol: target.symbol, action: action.rawValue) else { return }
        let g = generation, s = session.sessionGeneration; busy = true
        defer { if current(g,s) { busy = false } }
        do {
            let result = try await APIService.shared.confirmManualAuthorization(item, account: account.id, connection: connection, accessToken: accessToken)
            guard current(g,s), result.matches(item) else { return }
            message = "Exact scope saved until \(readable(result.grant.expires_at)). No broker action submitted. Server activation and a separate exact-action confirmation are still required."
            tokenRightsConfirmed = false; preview = nil
        } catch { if current(g,s) { message = "Authorization response unavailable. Do not assume authorization succeeded. No automatic retry and no broker action submitted." } }
    }

    private func readable(_ value: String) -> String {
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return (formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value))?.formatted(date: .abbreviated, time: .standard) ?? "Time unavailable"
    }
    private func invalidate() { authorizationPreview = nil; tokenRightsConfirmed = false; reviewedBatch = nil; batchPreview = nil; reviewedEditorAction = nil; generation &+= 1; operation?.cancel(); operation = nil; busy = false; preview = nil }
    private func start(_ work: @escaping @MainActor () async -> Void) { operation?.cancel(); operation = Task { await work() } }
    private func current(_ g: UInt64, _ s: UInt64) -> Bool { !Task.isCancelled && g == generation && session.isCurrentSession(s) && permitted }
    @MainActor private func load() async {
        busy = true; let g = generation, s = session.sessionGeneration; context = nil; selectedTarget = nil; preview = nil
        defer { if current(g,s) { busy = false } }
        do {
            let result = try await APIService.shared.manualManagementContext(account: account.id, connection: connection, accessToken: accessToken)
            guard current(g,s), ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                responseAccount: result.canonical_account, responseConnection: result.connection, generation: s, currentGeneration: session.sessionGeneration) else { return }
            context = result; unresolved = result.unresolved.first; message = nil
            if !openedInitialEditor, let initialPositionID,
               let exact = result.positions.first(where: { $0.id == initialPositionID }) {
                openedInitialEditor = true; editorTarget = exact
            }
        } catch { if current(g,s) { message = "Current broker state unavailable. No position or protection state is inferred, and management is disabled." } }
    }
    @MainActor private func prepare() async {
        guard let selectedTarget else { return }; busy = true; let g = generation, s = session.sessionGeneration
        defer { if current(g,s) { busy = false } }
        do {
            let item = try await APIService.shared.previewManualManagement(account: account.id, connection: connection,
                action: action, target: selectedTarget.id, symbol: selectedTarget.symbol, value: action.needsValue ? value : nil, accessToken: accessToken)
            guard current(g,s), ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                responseAccount: item.account_id, responseConnection: item.connection_id, generation: s, currentGeneration: session.sessionGeneration) else { return }
            preview = item
        } catch { if current(g,s) { message = "Action cannot be prepared. Verify fresh broker state and provider restrictions. Nothing submitted." } }
    }
    @MainActor private func submit(_ item: ManualManagementPreview, reconcileOnly: Bool) async {
        guard permitted, reconcileOnly || !submitted.contains(item.id) else { return }
        busy = true; let g = generation, s = session.sessionGeneration
        if !reconcileOnly { submitted.insert(item.id); unresolved = item }
        defer { if current(g,s) { busy = false } }
        do {
            let result = try await APIService.shared.confirmManualManagement(item, account: account.id, connection: connection,
                accessToken: accessToken, reconcileOnly: reconcileOnly)
            guard current(g,s), ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                responseAccount: result.account_id, responseConnection: result.connection_id, generation: s, currentGeneration: session.sessionGeneration) else { return }
            message = result.verified ? "Broker state independently reconciled." : "Unresolved broker result. Do not resubmit."
            unresolved = result.verified ? nil : item; context = nil; selectedTarget = nil
        } catch { if current(g,s) { message = "Response interrupted or action blocked. No automatic retry. Check the broker result before any further action." } }
    }
}
