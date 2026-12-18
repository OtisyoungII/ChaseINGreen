import SwiftUI

/// Existing Broker Room account surface. No timer, automatic refresh or entry order.
struct ManualPositionManagementView: View {
    let account: BrokerAccountResponse
    let connection: UUID
    let accessToken: String
    var initialPositionID: String? = nil
    var pendingOnly = false
    var initialInstrument: String? = nil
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
    @State private var showRevokeAuthorization = false
    @State private var reviewSelectedAfterDismiss = false
    @State private var protectionTarget: String?
    private var permitted: Bool { ManualPositionManagementPolicy.permits(session.capabilityProfile) }

    var body: some View {
        Group {
            if permitted {
                ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Label("Aqua · Manual trading", systemImage: "exclamationmark.shield").font(.headline)
                        Text(account.displayName ?? account.accountName ?? "Selected account")
                        Text("Account \(account.accountId)").font(.subheadline.monospaced())
                        if session.capabilityProfile?.isAdmin == true {
                            DisclosureGroup("Legacy account controls") {
                                Button("Revoke previous manual grant", role: .destructive) {
                                    showRevokeAuthorization = true
                                }.disabled(busy)
                            }
                        }
                        Button("Verify current broker state", systemImage: "arrow.clockwise") { start { await load() } }
                            .buttonStyle(.bordered).disabled(busy)
                        if busy { ProgressView() }
                        if let message { Text(message).font(.callout).accessibilityIdentifier("manual-management-status") }
                        if let unresolved {
                            Text("Action outcome needs checking. Do not resubmit until its saved status is known.").foregroundStyle(.orange)
                            Button("Check broker result — never resend", systemImage: "checkmark.shield") {
                                start { await submit(unresolved, reconcileOnly: true) }
                            }.buttonStyle(.bordered).disabled(busy)
                        }
                        if let unresolvedBatch {
                            Text("Batch result unresolved. Unsubmitted positions are not closed automatically.").foregroundStyle(.orange)
                            Button("Check batch broker results — never resend") { start { await submitBatch(unresolvedBatch, reconcileOnly: true) } }.buttonStyle(.bordered).disabled(busy)
                        }
                        if let context {
                            TimelineView(.periodic(from: .now, by: 1)) { _ in
                                let age = AquaProtectionDraftPolicy.observationDate(context.observed_at).map { Date().timeIntervalSince($0) }
                                Text("\(scenePhase == .active && age.map { (0..<20).contains($0) } == true ? "Current read" : "Retained evidence — refresh required") · \(readable(context.observed_at))").font(.caption)
                            }
                            if let reason = context.disabled_reason { Text(reason).foregroundStyle(.orange) }
                            if !pendingOnly {
                                if context.positions.isEmpty { Text("Broker confirmed no open positions in this read.") }
                                if let initialPositionID, !context.positions.contains(where: { $0.id == initialPositionID }) {
                                    Text("Selected position is absent from this broker read. No other position was substituted.").foregroundStyle(.orange)
                                }
                                ForEach(context.positions.filter { (initialPositionID == nil || $0.id == initialPositionID) && (initialInstrument == nil || $0.symbol == initialInstrument) }) { position in
                                    targetRow(position, pending: false, context: context)
                                }
                            }
                            Text("Pending orders").font(.headline)
                            if context.pending.isEmpty { Text("Broker confirmed no pending orders in this read.") }
                            ForEach(context.pending.filter { initialInstrument == nil || $0.symbol == initialInstrument }) { order in targetRow(order, pending: true, context: context) }
                        }
                        if let selectedTarget {
                            selectedOperationSection(selectedTarget)
                        }
                    }.padding()
                }
                .onChange(of: selectedTarget?.id) { _, value in if value != nil { withAnimation { reader.scrollTo("selected-operation", anchor: .top) } } }
                .onChange(of: action) { _, _ in if selectedTarget != nil { withAnimation { reader.scrollTo("selected-operation", anchor: .top) } } }
                }
            } else { ContentUnavailableView("Broker Room access required", systemImage: "lock") }
        }
        .navigationTitle("Manage live exposure").appInlineNavigationTitle()
        .sheet(item: $preview) { item in confirmation(item) }
        .confirmationDialog("Revoke manual authorization for Aqua \(account.accountId)?", isPresented: $showRevokeAuthorization, titleVisibility: .visible) {
            Button("Revoke exact account scope", role: .destructive) { start { await revokeLegacyGrant() } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("This blocks future actions under the grant. It does not undo a broker action already sent; unresolved actions still require readback.") }
        .sheet(item: $batchPreview) { item in batchConfirmation(item) }
        .sheet(item: $editorTarget, onDismiss: {
            if reviewSelectedAfterDismiss { reviewSelectedAfterDismiss = false; start { await prepare() } }
            if let reviewed = reviewedEditorAction { reviewedEditorAction = nil; preview = reviewed }
            if let reviewed = reviewedBatch { reviewedBatch = nil; batchPreview = reviewed }
        }) { target in
            AquaOfficialPositionEditor(target: target, account: account, connection: connection, accessToken: accessToken, initialContext: context, reviewBatch: prepareBatch) { target, action, value, individual in
                guard permitted, individual else {
                    throw NSError(domain: "ManualManagement", code: 1, userInfo: [NSLocalizedDescriptionKey: "Select one exact position for permission review. Bulk protection authorization is not qualified."])
                }
                // Draft selection is not execution. The authorization and order endpoints
                // independently refresh and validate this exact account and target.
                selectedTarget = target; self.action = action; self.value = value ?? ""
                preview = nil
                reviewSelectedAfterDismiss = true
                editorTarget = nil
                return "Review the selected transaction. Nothing submitted."
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .task {
            if permitted { await load() }
        }
        .onDisappear { invalidate() }
        .onChange(of: session.sessionGeneration) { _, _ in invalidate(); context = nil; selectedTarget = nil; editorTarget = nil; unresolved = nil; unresolvedBatch = nil; submitted.removeAll() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                invalidate(); message = "Retained broker evidence; refresh before reviewing a live action."
            } else if permitted {
                start { await load() }
            }
        }
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { AppKeyboard.dismiss() } } }
    }

    @ViewBuilder
    private func selectedOperationSection(_ target: ManualBrokerTarget) -> some View {
        Divider()
        Text("\(action.label) · \(target.symbol)")
            .font(.headline)
            .id("selected-operation")
        Text("Review order → Confirm → Broker result").font(.caption)
        Text("Aqua \(account.accountId) · Position \(target.id)").font(.caption)
        Text("Quantity \(target.volume.text) · \(target.side)").font(.subheadline)
        selectedOperationInput
        Button("Review exact action", systemImage: "doc.text.magnifyingglass") {
            start { await prepare() }
        }
        .buttonStyle(.borderedProminent)
        .disabled(reviewDisabled(for: target))
        Button("Cancel selection", role: .cancel) {
            selectedTarget = nil; preview = nil; value = ""
        }.buttonStyle(.bordered)
    }

    @ViewBuilder
    private var selectedOperationInput: some View {
        if action == .protection {
            Text("Stop loss and take profit will be reviewed together at broker precision.")
        } else if action.needsValue {
            TextField(action == .partial ? "Exact quantity to close" : "Protection price", text: $value)
                .textFieldStyle(.roundedBorder).appDecimalKeyboard()
        }
        if action == .breakEven {
            Text("Stop at recorded entry price; fees, gaps and slippage can still produce a loss.").font(.caption)
        }
    }

    private func reviewDisabled(for target: ManualBrokerTarget) -> Bool {
        if busy || context?.actions[action.rawValue] != true { return true }
        if blockedByUnresolved(target: target.id, action: action) { return true }
        let needsNumericValue: Bool = action.needsValue && action != .protection
        let hasNumericValue: Bool = Decimal(string: value) != nil
        return needsNumericValue && !hasNumericValue
    }

    private func blockedByUnresolved(target: String?, action: ManualManagementAction) -> Bool {
        let pending = (context?.unresolved ?? []) + (unresolved.map { [$0] } ?? [])
        guard !pending.isEmpty || unresolvedBatch != nil else { return false }
        guard unresolvedBatch == nil, let target, [.partial, .close, .cancel].contains(action) else { return true }
        return pending.contains { item in
            UUID(uuidString: item.account_id) != account.id || UUID(uuidString: item.connection_id) != connection
                || item.target_id.isEmpty || item.target_id == target
                || ManualManagementAction(rawValue: item.action) == nil
        }
    }

    private func targetRow(_ target: ManualBrokerTarget, pending: Bool, context: ManualManagementContext) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(target.symbol) · \(target.side) · quantity \(target.volume.text)").font(.headline)
            Text("ID \(target.id) · SL \(target.slPrice?.text ?? "not reported") · TP \(target.tpPrice?.text ?? "not reported")").font(.caption)
            if !pending {
                Button("Edit position — Aqua position editor", systemImage: "square.and.pencil") { editorTarget = target }
                    .buttonStyle(.borderedProminent)

            }
            ForEach(pending ? [.cancel] : [.stop, .target, .breakEven, .partial, .close]) { (choice: ManualManagementAction) in
                Button(choice.label) { selectedTarget = target; action = choice; value = ""; preview = nil }
                    .buttonStyle(.bordered).frame(minHeight: 44)
                    .disabled(busy || blockedByUnresolved(target: target.id, action: choice))
                if context.actions[choice.rawValue] != true {
                    DisclosureGroup("\(choice.label) availability") {
                        Text((context.action_blockers?[choice.rawValue] ?? [context.disabled_reason ?? "Action authorization unavailable"]).map(ManualPositionManagementPolicy.blockerDescription).joined(separator: " "))
                            .font(.caption).foregroundStyle(.orange)
                    }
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
                    if item.changes["slPrice"] != nil { Text("Changing a stop can increase or decrease potential loss. Review the old and new prices before confirming.").font(.caption) }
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
            }.navigationTitle("Review action").appInlineNavigationTitle()
        }
    }

    @MainActor private func prepareBatch(_ ids: [String], _ symbol: String, _ action: ManualManagementAction, _ value: String?) async throws -> String {
        let g = generation, sessionID = session.sessionGeneration
        guard permitted else { throw CancellationError() }
        let result = try await APIService.shared.prepareManualBatch(account: account.id, connection: connection, symbol: symbol, targets: ids, accessToken: accessToken, action: action, value: value)
        guard current(g,sessionID), result.matches(account: account.id, connection: connection, targets: Set(ids), expectedAction: action.rawValue) else { throw CancellationError() }
        reviewedBatch = result; editorTarget = nil
        return "Review these exact position actions. Nothing submitted."
    }
    private func batchConfirmation(_ item: ManualBatchClose) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(item.isClosure ? "Confirm LIVE position closures" : "Confirm LIVE position protection").font(.headline)
                    Text("Aqua / MatchTrader · \(item.native_account_id) · \(item.symbol)")
                    ForEach(item.children) { child in
                        Text("\(child.target_id) · \(child.before.side) · \(child.before.volume.text)")
                        if !item.isClosure {
                            LabeledContent("Stop loss", value: child.changes["slPrice"]?.text ?? child.before.slPrice?.text ?? "Not set")
                            LabeledContent("Take profit", value: child.changes["tpPrice"]?.text ?? child.before.tpPrice?.text ?? "Not set")
                        }
                    }
                    Text("Expires \(readable(item.expires_at)). Each position is handled separately. An unverified result stops the batch; completed actions are not automatically undone or retried.").font(.caption)
                    if context?.actions[item.operation] != true { Text("This operation is not activated or authorized. No broker action can be submitted.").foregroundStyle(.orange) }
                    Button(item.isClosure ? "Confirm these exact live closures" : "Confirm these exact protection changes", role: .destructive) { batchPreview = nil; start { await submitBatch(item, reconcileOnly: false) } }
                        .buttonStyle(.borderedProminent).disabled(busy || !permitted || submitted.contains(item.id) || context?.actions[item.operation] != true)
                    Button("Cancel", role: .cancel) { batchPreview = nil }.buttonStyle(.bordered)
                }.padding()
            }.navigationTitle("Review action").appInlineNavigationTitle()
        }
    }
    @MainActor private func submitBatch(_ item: ManualBatchClose, reconcileOnly: Bool) async {
        guard permitted, item.matches(account: account.id, connection: connection), reconcileOnly || !submitted.contains(item.id) else { return }
        let g = generation, sessionID = session.sessionGeneration; busy = true
        if !reconcileOnly { submitted.insert(item.id); unresolvedBatch = item }
        defer { if current(g,sessionID) { busy = false } }
        do {
            let result = try await APIService.shared.confirmManualBatch(item, account: account.id, connection: connection, accessToken: accessToken, reconcileOnly: reconcileOnly)
            guard current(g,sessionID), result.matches(account: account.id, connection: connection, targets: Set(item.children.map(\.target_id)), expectedAction: item.operation) else { return }
            unresolvedBatch = result.verified ? nil : result
            message = result.verified ? "Every selected position action independently reconciled." : "Batch stopped or unresolved. Check broker results; do not resubmit."
            context = nil
        } catch { if current(g,sessionID) { message = "Batch response interrupted or blocked. Check broker results; never resend automatically." } }
    }

    @MainActor private func revokeLegacyGrant() async {
        guard permitted, session.capabilityProfile?.isAdmin == true else { return }
        let g = generation, s = session.sessionGeneration
        busy = true
        defer { if current(g,s) { busy = false } }
        do {
            try await APIService.shared.revokeManualAuthorization(account: account.id, connection: connection, accessToken: accessToken)
            guard current(g,s) else { return }
            preview = nil
            context = nil
            message = "Previous manual grant revoked. Refresh broker state."
        } catch { if current(g,s) { message = failure(error) } }
    }

    private func failure(_ error: Error) -> String {
        (error as NSError).domain == "APIService" ? error.localizedDescription : "Connection interrupted or unavailable; no automatic retry."
    }
    private func readable(_ value: String) -> String {
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return (formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value))?.formatted(date: .abbreviated, time: .standard) ?? "Time unavailable"
    }
    private func invalidate() { reviewedBatch = nil; batchPreview = nil; reviewedEditorAction = nil; generation &+= 1; operation?.cancel(); operation = nil; busy = false; preview = nil }
    private func start(_ work: @escaping @MainActor () async -> Void) { operation?.cancel(); operation = Task { await work() } }
    private func current(_ g: UInt64, _ s: UInt64) -> Bool { !Task.isCancelled && g == generation && session.isCurrentSession(s) && permitted }
    @MainActor private func load() async {
        busy = true; let g = generation, s = session.sessionGeneration; preview = nil
        defer { if current(g,s) { busy = false } }
        do {
            let result = try await APIService.shared.manualManagementContext(account: account.id, connection: connection, accessToken: accessToken, interactive: true)
            guard current(g,s), ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                responseAccount: result.canonical_account, responseConnection: result.connection, generation: s, currentGeneration: session.sessionGeneration) else { return }
            context = result; message = nil
            if let pending = result.unresolved.first {
                unresolved = pending
            } else if let retained = unresolved {
                // Absence from context is not proof that a timed-out confirmation
                // never ran. Consult the durable intent before releasing the UI.
                let status = try await APIService.shared.manualManagementIntentStatus(retained.id, account: account.id, connection: connection, accessToken: accessToken)
                guard current(g,s), status.intent.id == retained.id,
                      UUID(uuidString: status.intent.account_id) == account.id, UUID(uuidString: status.intent.connection_id) == connection else { return }
                if status.safelyUnsubmitted || status.intent.verified { unresolved = nil }
                else { unresolved = status.intent }
            }
            if let chosen = selectedTarget { selectedTarget = result.positions.first { $0.id == chosen.id && $0.symbol == chosen.symbol } ?? result.pending.first { $0.id == chosen.id && $0.symbol == chosen.symbol } }
            if !openedInitialEditor, let initialPositionID,
               let exact = result.positions.first(where: { $0.id == initialPositionID }) {
                openedInitialEditor = true; editorTarget = exact
            }
        } catch { if current(g,s) { message = "Refresh blocked: " + failure(error) + " Retained values are not fresh confirmation." } }
    }
    @MainActor private func prepare() async {
        guard let selectedTarget else { return }; busy = true; let g = generation, s = session.sessionGeneration, requestedAction = action
        defer { if current(g,s) { busy = false } }
        do {
            guard context?.actions[requestedAction.rawValue] == true else {
                message = (context?.action_blockers?[requestedAction.rawValue] ?? ["Refresh broker state before review."])
                    .map(ManualPositionManagementPolicy.blockerDescription).joined(separator: " ")
                return
            }
            let item = try await APIService.shared.previewManualManagement(account: account.id, connection: connection,
                action: action, target: selectedTarget.id, symbol: selectedTarget.symbol, value: action.needsValue ? value : nil, accessToken: accessToken,
                waiting: { seconds in
                    await MainActor.run {
                        guard current(g,s) else { return }
                        message = "Waiting for broker read capacity. Review resumes in \(Int(seconds))s; nothing submitted."
                    }
                })
            guard current(g,s), ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                responseAccount: item.account_id, responseConnection: item.connection_id, generation: s, currentGeneration: session.sessionGeneration) else { return }
            guard self.selectedTarget?.id == selectedTarget.id, action == requestedAction, item.target_id == selectedTarget.id, item.action == requestedAction.rawValue else { return }
            message = nil
            preview = item
        } catch { if current(g,s) { message = "Order review blocked: " + failure(error) + " Nothing submitted." } }
    }
    @MainActor private func submit(_ item: ManualManagementPreview, reconcileOnly: Bool) async {
        guard permitted, reconcileOnly || !submitted.contains(item.id) else { return }
        busy = true; let g = generation, s = session.sessionGeneration
        if !reconcileOnly { submitted.insert(item.id); unresolved = item }
        defer { if current(g,s) { busy = false } }
        do {
            if reconcileOnly {
                let status = try await APIService.shared.manualManagementIntentStatus(item.id, account: account.id, connection: connection, accessToken: accessToken)
                guard current(g,s), status.intent.id == item.id,
                      ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                        responseAccount: status.intent.account_id, responseConnection: status.intent.connection_id,
                        generation: s, currentGeneration: session.sessionGeneration) else { return }
                if status.safelyUnsubmitted {
                    unresolved = nil; context = nil
                    message = "The server confirms this expired review was never submitted. Refresh the position and review a new action. No broker record was cleared."
                    return
                }
                if !status.submission_attempted {
                    message = "No submission is recorded yet. The confirmation may still be in flight; check again after the review expires. Nothing has been resent."
                    return
                }
            }
            let result = try await APIService.shared.confirmManualManagement(item, account: account.id, connection: connection,
                accessToken: accessToken, reconcileOnly: reconcileOnly)
            guard current(g,s), ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                responseAccount: result.account_id, responseConnection: result.connection_id, generation: s, currentGeneration: session.sessionGeneration) else { return }
            message = result.outcomeMessage
            unresolved = result.verified || result.state == "rejected" ? nil : result; context = nil; selectedTarget = nil
            if result.verified {
                let refreshMessage = await APIService.shared.refreshAfterVerifiedAquaAction(account: account.id, accessToken: accessToken)
                guard current(g,s) else { return }
                await load()
                guard current(g,s) else { return }
                message = result.outcomeMessage + (refreshMessage.map { " " + $0 } ?? "")
            }
        } catch { if current(g,s) { message = "Action response: " + failure(error) + " Check saved action status; an error alone does not prove a broker submission. No automatic retry." } }
    }
}
