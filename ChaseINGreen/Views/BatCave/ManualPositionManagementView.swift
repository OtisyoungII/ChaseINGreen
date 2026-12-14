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
    @State private var authorizationState: ManualAuthorizationStatus?
    @State private var authorizationPreview: ManualAuthorizationPreview?
    @State private var tokenRightsConfirmed = false
    @State private var accountTokenRightsConfirmed = false
    @State private var accountPermissionLevel = "Full manual trading"
    private var accountPermissionActions: [String] {
        switch accountPermissionLevel {
        case "Closures and cancellation": return ["CANCEL_PENDING", "CLOSE_POSITION", "PARTIAL_CLOSE"]
        case "Position management": return ManualManagementAction.allCases.map(\.rawValue).sorted()
        default: return ManualAuthorizationPreview.accountActions
        }
    }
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
                        if authorizationState?.state == "APPROVED", authorizationState?.scope_type == "ACCOUNT" {
                            Label("Account trading authorized", systemImage: "checkmark.shield")
                            Text((authorizationState?.actions ?? []).map { ManualManagementAction(rawValue: $0)?.label ?? $0.replacingOccurrences(of: "_", with: " ") }.joined(separator: ", ")).font(.caption)
                            Text("Every transaction still requires your review and confirmation. Provider permissions and risk checks apply.").font(.caption)
                            Button("Revoke account trading permission", role: .destructive) { showRevokeAuthorization = true }.buttonStyle(.bordered)
                        } else {
                            Picker("Account trading permission", selection: $accountPermissionLevel) {
                                Text("Closures and cancellation").tag("Closures and cancellation")
                                Text("Position management").tag("Position management")
                                Text("Full manual trading").tag("Full manual trading")
                            }
                            Toggle("I confirm this account's token permits the selected operations", isOn: $accountTokenRightsConfirmed)
                            Button("Review account trading authorization", systemImage: "person.badge.shield.checkmark") {
                                start { await prepareAccountAuthorization() }
                            }.buttonStyle(.bordered).disabled(busy || !accountTokenRightsConfirmed)
                            Text("Authorize once for this account, until revoked or credentials expire/change. No order or automation is started.").font(.caption)
                        }
                        DisclosureGroup("Administrative details") {
                            Text("Canonical \(account.id)\nConnection \(connection)").font(.caption).textSelection(.enabled)
                            Button("Check manual authorization") { start { await checkAuthorization() } }.buttonStyle(.bordered).disabled(busy)
                            Button("Revoke account authorization", role: .destructive) { showRevokeAuthorization = true }.buttonStyle(.bordered).disabled(busy)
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
            } else { ContentUnavailableView("Admin access required", systemImage: "lock") }
        }
        .navigationTitle("Manage live exposure").appInlineNavigationTitle()
        .sheet(item: $preview) { item in confirmation(item) }
        .sheet(item: $authorizationPreview) { item in authorizationConfirmation(item) }
        .confirmationDialog("Revoke manual authorization for Aqua \(account.accountId)?", isPresented: $showRevokeAuthorization, titleVisibility: .visible) {
            Button("Revoke exact account scope", role: .destructive) { start { await checkAuthorization(revoke: true) } }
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
                preview = nil; authorizationPreview = nil; tokenRightsConfirmed = false
                reviewSelectedAfterDismiss = true
                editorTarget = nil
                return "Review the selected transaction. Saved account permission is reused; nothing submitted."
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .task {
            if permitted { await checkAuthorization(); await load() }
        }
        .onDisappear { invalidate() }
        .onChange(of: session.sessionGeneration) { _, _ in invalidate(); context = nil; selectedTarget = nil; editorTarget = nil; unresolved = nil; unresolvedBatch = nil; submitted.removeAll() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                invalidate(); message = "Retained broker evidence; refresh before reviewing a live action."
            } else if permitted {
                // Read the saved grant again after backgrounding; never issue a
                // second grant or spend broker capacity just to restore permission.
                start { await checkAuthorization() }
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
        Text("1 · Permission   2 · Review order   3 · Broker result").font(.caption)
        Text("Aqua \(account.accountId) · Position \(target.id)").font(.caption)
        Text("Quantity \(target.volume.text) · \(target.side)").font(.subheadline)
        selectedOperationPermission(target)
        selectedOperationInput
        Button("2 · Review exact action", systemImage: "doc.text.magnifyingglass") {
            start { await prepare() }
        }
        .buttonStyle(.borderedProminent)
        .disabled(reviewDisabled(for: target))
        Button("Cancel selection", role: .cancel) {
            selectedTarget = nil; preview = nil; value = ""
        }.buttonStyle(.bordered)
    }

    @ViewBuilder
    private func selectedOperationPermission(_ target: ManualBrokerTarget) -> some View {
        if hasPermission(for: target) {
            Label("Permission saved — review this transaction", systemImage: "checkmark.shield")
        } else {
            Toggle("I confirm this token permits the selected operation in MatchTrader", isOn: $tokenRightsConfirmed)
            Button("1 · Review permission for this operation", systemImage: "person.badge.shield.checkmark") {
                start { await prepareAuthorization() }
            }.buttonStyle(.bordered).disabled(busy || !tokenRightsConfirmed)
            Text("Authorization is limited to this account, position and operation for 15 minutes. It does not activate the server or submit a trade.").font(.caption)
        }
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

    private func hasPermission(for target: ManualBrokerTarget) -> Bool {
        authorizationState?.permits(account: account.id, connection: connection,
            action: action.rawValue, target: target.id, symbol: target.symbol) == true
    }

    private func reviewDisabled(for target: ManualBrokerTarget) -> Bool {
        if busy { return true }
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
            if !pending {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    if let seconds = AquaRosterPolicy.elapsed(openMS: target.openTime?.text,
                        observed: AquaCapacityDisplay.instant(context.observed_at), now: tick.date) {
                        Text("Held \(seconds)s · \(max(0,120-seconds))s to 2 min").monospacedDigit()
                        if seconds < 120 {
                            Text("Aqua CFD short trade. Funded profit may be removed. Evaluation eligibility may be affected. Exit if needed.")
                                .font(.caption).foregroundStyle(.orange)
                        }
                    } else { Text("Broker opening time unavailable").font(.caption) }
                }
            }
            Text("ID \(target.id) · SL \(target.slPrice?.text ?? "not reported") · TP \(target.tpPrice?.text ?? "not reported")").font(.caption)
            if !pending {
                Button("Edit position — Aqua position editor", systemImage: "square.and.pencil") { editorTarget = target }
                    .buttonStyle(.borderedProminent)

            }
            ForEach(pending ? [.cancel] : [.stop, .target, .breakEven, .partial, .close]) { (choice: ManualManagementAction) in
                Button(choice.label) { selectedTarget = target; action = choice; value = ""; preview = nil; tokenRightsConfirmed = false; authorizationPreview = nil }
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
                    if authorizationState?.management_enabled != true || !ManualPositionManagementPolicy.authorized(action: item.action, grants: authorizationState?.actions) || context?.actions[item.action] != true {
                        Text((context?.action_blockers?[item.action] ?? [context?.disabled_reason ?? "Verify current broker state before confirmation."])
                            .map(ManualPositionManagementPolicy.blockerDescription).joined(separator: " "))
                            .foregroundStyle(.orange)
                    }
                    Button("Confirm this exact live action", role: .destructive) {
                        preview = nil; start { await submit(item, reconcileOnly: false) }
                    }.buttonStyle(.borderedProminent).disabled(busy || submitted.contains(item.id) || !permitted || authorizationState?.management_enabled != true || !ManualPositionManagementPolicy.authorized(action: item.action, grants: authorizationState?.actions) || context?.actions[item.action] != true)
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

    private func authorizationConfirmation(_ item: ManualAuthorizationPreview) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(item.proposal.scope_type == "ACCOUNT" ? "Authorize manual trading on this account" : "Authorize one manual operation type").font(.headline)
                    Text("Aqua account \(item.proposal.native_account_id) · \(item.proposal.symbols.joined(separator: ", "))")
                    Text(item.proposal.scope_type == "ACCOUNT" ? "All eligible instruments, positions and pending orders in this exact account, including future positions. No other account." : "Position/order \(item.proposal.target_ids.joined(separator: ", "))")
                    Text(item.proposal.actions.map { ManualManagementAction(rawValue: $0)?.label ?? $0 }.joined(separator: ", "))
                    Text(item.proposal.scope_type == "ACCOUNT" ? "Permission persists until revoked or credentials expire/change. Every transaction requires separate confirmation and fresh risk/provider checks. Runtime activation remains separate. Copy Trader and Auto Trader receive no authority." : "Scope lasts 15 minutes. Every broker mutation still requires a separate exact-action confirmation. Server activation remains separate. No Copy Trader or Auto Trader authority is granted.")
                    Text("Token rights: owner reported. Broker mutation acceptance: not yet verified.").font(.caption)
                    Text("Review expires \(readable(item.proposal.confirmation_expires_at))").font(.caption)
                    Button("Authorize this exact scope", systemImage: "checkmark.shield") {
                        authorizationPreview = nil; start { await confirmAuthorization(item) }
                    }.buttonStyle(.borderedProminent).disabled(busy || !permitted)
                    Button("Cancel", role: .cancel) { authorizationPreview = nil }.buttonStyle(.bordered)
                }.padding()
            }.navigationTitle("Review authorization").appInlineNavigationTitle()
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
            authorizationState = result
            message = "Authorization: \(result.state). Management gate: \(result.management_enabled ? "ON" : "OFF"). Entry gate: \(result.entry_enabled ? "ON" : "OFF"). Actions: \(result.actions.joined(separator: ", ")). No broker action sent."
            if revoke { preview = nil; context = nil }
        } catch { if current(g,s) { message = "Authorization status could not be checked: " + failure(error) + " Existing permission was not changed." } }
    }
    @MainActor private func prepareAccountAuthorization() async {
        guard permitted, accountTokenRightsConfirmed else { return }
        let g = generation, s = session.sessionGeneration; busy = true
        defer { if current(g,s) { busy = false } }
        do {
            let item = try await APIService.shared.previewAccountManualAuthorization(account: account.id, connection: connection, actions: accountPermissionActions, accessToken: accessToken)
            guard current(g,s), item.matchesAccount(account: account.id, connection: connection, actions: accountPermissionActions) else { return }
            authorizationPreview = item
        } catch { if current(g,s) { message = "Account permission review blocked: " + failure(error) } }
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
        } catch { if current(g,s) { message = "Permission review blocked: " + failure(error) + " Nothing activated or submitted." } }
    }
    @MainActor private func confirmAuthorization(_ item: ManualAuthorizationPreview) async {
        guard permitted else { return }
        let scopeMatches = item.matchesAccount(account: account.id, connection: connection, actions: accountPermissionActions)
            || selectedTarget.map { item.matches(account: account.id, connection: connection, target: $0.id, symbol: $0.symbol, action: action.rawValue) } == true
        guard scopeMatches else { return }
        let g = generation, s = session.sessionGeneration; busy = true
        defer { if current(g,s) { busy = false } }
        do {
            let result = try await APIService.shared.confirmManualAuthorization(item, account: account.id, connection: connection, accessToken: accessToken)
            guard current(g,s), result.matches(item) else { return }
            message = "Exact scope saved until \(readable(result.grant.expires_at)). No broker action submitted. Server activation and a separate exact-action confirmation are still required."
            tokenRightsConfirmed = false; preview = nil
            await checkAuthorization()
            guard current(g,s), authorizationState?.state == "APPROVED" else { return }
            _ = try? await AppRefreshCoordinator.shared.brokerAccounts(accessToken: accessToken, force: true)
            guard current(g,s) else { return }
            await load()
            guard current(g,s) else { return }
            message = "Permission saved until \(readable(result.grant.expires_at)). No broker action submitted. Review the exact action separately; server activation is still required."
        } catch { if current(g,s) { message = "Authorization confirmation could not be verified: " + failure(error) + " Check saved authorization before retrying. No broker action submitted." } }
    }

    private func failure(_ error: Error) -> String {
        (error as NSError).domain == "APIService" ? error.localizedDescription : "Connection interrupted or unavailable; no automatic retry."
    }
    private func readable(_ value: String) -> String {
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return (formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value))?.formatted(date: .abbreviated, time: .standard) ?? "Time unavailable"
    }
    private func invalidate() { accountTokenRightsConfirmed = false; authorizationState = nil; authorizationPreview = nil; tokenRightsConfirmed = false; reviewedBatch = nil; batchPreview = nil; reviewedEditorAction = nil; generation &+= 1; operation?.cancel(); operation = nil; busy = false; preview = nil }
    private func start(_ work: @escaping @MainActor () async -> Void) { operation?.cancel(); operation = Task { await work() } }
    private func current(_ g: UInt64, _ s: UInt64) -> Bool { !Task.isCancelled && g == generation && session.isCurrentSession(s) && permitted }
    @MainActor private func load() async {
        busy = true; let g = generation, s = session.sessionGeneration; preview = nil
        defer { if current(g,s) { busy = false } }
        do {
            let result = try await APIService.shared.manualManagementContext(account: account.id, connection: connection, accessToken: accessToken, interactive: true)
            guard current(g,s), ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                responseAccount: result.canonical_account, responseConnection: result.connection, generation: s, currentGeneration: session.sessionGeneration) else { return }
            guard result.native_account == account.accountNumber else {
                context = nil; message = "Broker account number mismatch. Refresh this connection."; return
            }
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
            // Gate/status reads do not poll the broker. Do not spend broker capacity
            // preparing an order while runtime activation or scope is absent.
            let status = try await APIService.shared.manualAuthorizationStatus(account: account.id, connection: connection, accessToken: accessToken)
            guard current(g,s), ManualPositionManagementPolicy.accepts(account: account.id, connection: connection,
                responseAccount: status.account_id, responseConnection: status.connection_id, generation: s, currentGeneration: session.sessionGeneration) else { return }
            authorizationState = status
            guard status.management_enabled else { message = "Live management is disabled on the server. Permission can be reviewed and saved, but no order can be submitted until scoped activation is approved."; return }
            guard status.permits(account: account.id, connection: connection, action: requestedAction.rawValue, target: selectedTarget.id, symbol: selectedTarget.symbol) else { message = "Review permission for this operation first. No broker request or order submitted."; return }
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
