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
                        if busy { ProgressView() }
                        if let message { Text(message).font(.callout).accessibilityIdentifier("manual-management-status") }
                        if let unresolved {
                            Text("Submission or reconciliation unresolved. Do not resubmit.").foregroundStyle(.orange)
                            Button("Check broker result — never resend", systemImage: "checkmark.shield") {
                                start { await submit(unresolved, reconcileOnly: true) }
                            }.buttonStyle(.bordered).disabled(busy)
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
        .sheet(item: $editorTarget, onDismiss: {
            if let reviewed = reviewedEditorAction { reviewedEditorAction = nil; preview = reviewed }
        }) { target in
            AquaOfficialPositionEditor(target: target, account: account, connection: connection, accessToken: accessToken) { target, action, value, individual in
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
        .onChange(of: session.sessionGeneration) { _, _ in invalidate(); context = nil; selectedTarget = nil; editorTarget = nil }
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
                Button(choice.label) { selectedTarget = target; action = choice; value = ""; preview = nil }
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

    private func readable(_ value: String) -> String {
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return (formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value))?.formatted(date: .abbreviated, time: .standard) ?? "Time unavailable"
    }
    private func invalidate() { reviewedEditorAction = nil; generation &+= 1; operation?.cancel(); operation = nil; busy = false; preview = nil }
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
