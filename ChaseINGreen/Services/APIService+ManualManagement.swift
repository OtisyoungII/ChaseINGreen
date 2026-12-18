import Foundation

extension APIService {
    func manualAuthorizationStatus(account: UUID, connection: UUID, accessToken: String) async throws -> ManualAuthorizationStatus {
        let data = try await sendRequest(path: "/match-trader/manual-management/authorization/status?account_id=\(account)&connection_id=\(connection)",
            method: "GET", accessToken: accessToken, label: "manualAuthorizationStatus")
        return try JSONDecoder().decode(ManualAuthorizationStatus.self, from: data)
    }
    func revokeManualAuthorization(account: UUID, connection: UUID, accessToken: String) async throws {
        let body = try JSONEncoder().encode(["account_id": account.uuidString, "connection_id": connection.uuidString])
        _ = try await sendRequest(path: "/match-trader/manual-management/authorization/revoke", method: "POST",
            accessToken: accessToken, body: body, label: "manualAuthorizationRevoke", allowsAuthRefresh: false)
    }
    func previewManualAuthorization(account: UUID, connection: UUID, target: ManualBrokerTarget,
                                    action: ManualManagementAction, accessToken: String) async throws -> ManualAuthorizationPreview {
        struct Payload: Encodable {
            let account_id, connection_id: UUID
            let actions, symbols, target_ids: [String]
            let permission_attestation = "I CONFIRM THE EXISTING TOKEN HAS THE SELECTED TRADING PERMISSIONS"
            let duration_minutes = 15
        }
        let payload = Payload(account_id: account, connection_id: connection, actions: [action.rawValue], symbols: [target.symbol], target_ids: [target.id])
        let data = try await sendRequest(path: "/match-trader/manual-management/authorization/preview", method: "POST",
            accessToken: accessToken, body: try JSONEncoder().encode(payload), label: "manualAuthorizationPreview", allowsAuthRefresh: false)
        return try JSONDecoder().decode(ManualAuthorizationPreview.self, from: data)
    }
    func previewAccountManualAuthorization(account: UUID, connection: UUID, actions: [String], accessToken: String) async throws -> ManualAuthorizationPreview {
        struct Payload: Encodable {
            let account_id, connection_id: UUID
            let actions: [String]
            let symbols: [String] = []
            let target_ids: [String] = []
            let scope_type = "ACCOUNT"
            let permission_attestation = "I CONFIRM THE EXISTING TOKEN HAS THE SELECTED TRADING PERMISSIONS"
        }
        let data = try await sendRequest(path: "/match-trader/manual-management/authorization/preview", method: "POST",
            accessToken: accessToken, body: try JSONEncoder().encode(Payload(account_id: account, connection_id: connection, actions: actions.sorted())),
            label: "accountManualAuthorizationPreview", allowsAuthRefresh: false)
        return try JSONDecoder().decode(ManualAuthorizationPreview.self, from: data)
    }
    func confirmManualAuthorization(_ preview: ManualAuthorizationPreview, account: UUID, connection: UUID,
                                    accessToken: String) async throws -> ManualAuthorizationResult {
        let payload = ["account_id": account.uuidString, "connection_id": connection.uuidString,
                       "evidence_hash": preview.evidence_hash, "confirmation": "AUTHORIZE THIS EXACT MANUAL SCOPE"]
        let data = try await sendRequest(path: "/match-trader/manual-management/authorization/\(preview.id)/confirm", method: "POST",
            accessToken: accessToken, body: try JSONEncoder().encode(payload), label: "manualAuthorizationConfirm", allowsAuthRefresh: false)
        return try JSONDecoder().decode(ManualAuthorizationResult.self, from: data)
    }
}

extension APIService {
    func manualManagementIntentStatus(_ intent: String, account: UUID, connection: UUID,
                                      accessToken: String) async throws -> ManualManagementIntentStatus {
        let data = try await sendRequest(path: "/match-trader/manual-management/intents/\(intent)/status?account_id=\(account)&connection_id=\(connection)",
            method: "GET", accessToken: accessToken, label: "manualManagementIntentStatus")
        return try JSONDecoder().decode(ManualManagementIntentStatus.self, from: data)
    }
    func manualManagementContext(account: UUID, connection: UUID, accessToken: String, verifySymbol: String? = nil, interactive: Bool = false) async throws -> ManualManagementContext {
        let symbolQuery = verifySymbol.map { "&verify_symbol=" + ($0.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "") } ?? ""
        let data = try await sendRequest(path: "/match-trader/manual-management/context?account_id=\(account)&connection_id=\(connection)\(symbolQuery)&interactive=\(interactive ? "true" : "false")",
            method: "GET", accessToken: accessToken, label: "manualManagementContext")
        return try JSONDecoder().decode(ManualManagementContext.self, from: data)
    }
    func qualifyManualManagement(account: UUID, connection: UUID, action: ManualManagementAction,
                                 target: String, symbol: String, value: String?, accessToken: String) async throws -> ManualManagementQualification {
        struct Payload: Encodable { let account_id, connection_id: UUID; let action, target_id, symbol: String; let value: String? }
        let body = try JSONEncoder().encode(Payload(account_id: account, connection_id: connection,
            action: action.rawValue, target_id: target, symbol: symbol, value: value))
        let data = try await sendRequest(path: "/match-trader/manual-management/qualify", method: "POST",
            accessToken: accessToken, body: body, label: "manualManagementQualification")
        return try JSONDecoder().decode(ManualManagementQualification.self, from: data)
    }
    func previewManualManagement(account: UUID, connection: UUID, action: ManualManagementAction,
                                 target: String, symbol: String, value: String?, accessToken: String,
                                 waiting: @escaping (Double) async -> Void = { _ in }) async throws -> ManualManagementPreview {
        struct Payload: Encodable { let account_id, connection_id: UUID; let action, target_id, symbol: String; let value: String? }
        let body = try JSONEncoder().encode(Payload(account_id: account, connection_id: connection,
            action: action.rawValue, target_id: target, symbol: symbol, value: value))
        let data = try await ManualReviewAdmissionRecovery.review(operation: {
            try await self.sendRequest(path: "/match-trader/manual-management/preview", method: "POST",
                accessToken: accessToken, body: body, label: "manualManagementPreview", allowsAuthRefresh: false)
        }, waiting: waiting)
        return try JSONDecoder().decode(ManualManagementPreview.self, from: data)
    }
    func confirmManualManagement(_ preview: ManualManagementPreview, account: UUID, connection: UUID,
                                 accessToken: String, reconcileOnly: Bool = false) async throws -> ManualManagementPreview {
        var payload = ["account_id": account.uuidString, "connection_id": connection.uuidString]
        if !reconcileOnly {
            payload["evidence_hash"] = preview.evidence_hash
            payload["confirmation"] = "CONFIRM EXACT LIVE MANAGEMENT ACTION"
        }
        let body = try JSONEncoder().encode(payload)
        let data = try await sendRequest(path: "/match-trader/manual-management/\(preview.intent_id)/\(reconcileOnly ? "reconcile" : "confirm")",
            method: "POST", accessToken: accessToken, body: body, label: reconcileOnly ? "manualManagementReadback" : "manualManagementConfirm", allowsAuthRefresh: reconcileOnly)
        return try JSONDecoder().decode(ManualManagementPreview.self, from: data)
    }
}

extension APIService {
    func previewOfficialManualTicket(scope: OfficialManualTicketScope, symbol: String, side: String,
                                     quantity: String, orderType: String, stop: String, target: String?,
                                     activation: String?, pendingID: String?, accessToken: String) async throws -> OfficialManualTicketPreview {
        struct Payload: Encodable {
            let account_id, connection_id: UUID
            let symbol, side, quantity, order_type, stop: String
            let execution_policy = "OWNER_MANUAL"
            let take_profit, activation_price, pending_id: String?
        }
        let body = try JSONEncoder().encode(Payload(account_id: scope.accountID, connection_id: scope.connectionID,
            symbol: symbol, side: side, quantity: quantity, order_type: orderType, stop: stop,
            take_profit: target, activation_price: activation, pending_id: pendingID))
        let data = try await sendRequest(path: "/match-trader/manual-management/ticket-preview", method: "POST",
            accessToken: accessToken, body: body, label: "officialManualTicketPreview")
        return try JSONDecoder().decode(OfficialManualTicketPreview.self, from: data)
    }
    func prepareOfficialManualTicket(scope: OfficialManualTicketScope, symbol: String, side: String,
                                     quantity: String, orderType: String, stop: String, target: String?,
                                     activation: String?, pendingID: String?, accessToken: String,
                                     priceMove: String? = nil, maximumLoss: String? = nil,
                                     maximumMargin: String? = nil,
                                     waiting: @escaping (Double) async -> Void = { _ in }) async throws -> OfficialManualOrderIntent {
        struct Payload: Encodable {
            let account_id, connection_id: UUID
            let symbol, side, quantity, order_type, stop: String
            let execution_policy = "OWNER_MANUAL"
            let take_profit, activation_price, pending_id: String?
            let price_move, maximum_loss, maximum_margin: String?
        }
        let body = try JSONEncoder().encode(Payload(account_id: scope.accountID, connection_id: scope.connectionID,
            symbol: symbol, side: side, quantity: quantity, order_type: orderType, stop: stop,
            take_profit: target, activation_price: activation, pending_id: pendingID,
            price_move: priceMove, maximum_loss: maximumLoss, maximum_margin: maximumMargin))
        let data = try await ManualReviewAdmissionRecovery.review(operation: {
            try await self.sendRequest(path: "/match-trader/manual-management/ticket-prepare", method: "POST",
                accessToken: accessToken, body: body, label: "officialManualTicketPreview", allowsAuthRefresh: false)
        }, waiting: waiting)
        return try JSONDecoder().decode(OfficialManualOrderIntent.self, from: data)
    }
}


extension APIService {
    func officialOrderStatus(_ intent: OfficialManualOrderIntent, scope: OfficialManualTicketScope,
                             accessToken: String) async throws -> OfficialManualOrderStatus {
        let data = try await sendRequest(path: "/match-trader/manual-management/tickets/\(intent.id)/status?account_id=\(scope.accountID)&connection_id=\(scope.connectionID)",
            method: "GET", accessToken: accessToken, label: "officialOrderDurableStatus")
        return try JSONDecoder().decode(OfficialManualOrderStatus.self, from: data)
    }
    func unresolvedOfficialOrders(scope: OfficialManualTicketScope, accessToken: String) async throws -> [OfficialManualOrderIntent] {
        let data = try await sendRequest(path: "/match-trader/manual-management/tickets/unresolved?account_id=\(scope.accountID)&connection_id=\(scope.connectionID)",
            method: "GET", accessToken: accessToken, label: "unresolvedOfficialOrders")
        return try JSONDecoder().decode([OfficialManualOrderIntent].self, from: data)
    }
    func confirmOfficialOrder(_ intent: OfficialManualOrderIntent, scope: OfficialManualTicketScope,
                              accessToken: String, reconcileOnly: Bool) async throws -> OfficialManualOrderIntent {
        var payload = ["account_id": scope.accountID.uuidString, "connection_id": scope.connectionID.uuidString]
        if !reconcileOnly {
            payload["evidence_hash"] = intent.evidence_hash
            payload["confirmation"] = "CONFIRM EXACT LIVE ORDER"
        }
        let data = try await sendRequest(path: "/match-trader/manual-management/tickets/\(intent.intent_id)/\(reconcileOnly ? "reconcile" : "confirm")",
            method: "POST", accessToken: accessToken, body: try JSONEncoder().encode(payload), label: "officialOrderReadback", allowsAuthRefresh: reconcileOnly)
        return try JSONDecoder().decode(OfficialManualOrderIntent.self, from: data)
    }
}

extension APIService {
    func calculateOfficialManualSize(scope: OfficialManualTicketScope, symbol: String, side: String,
                                     mode: String, amount: String, orderType: String, stop: String,
                                     target: String?, activation: String?, pendingID: String?,
                                     accessToken: String) async throws -> OfficialManualSizeCalculation {
        struct Payload: Encodable {
            let account_id, connection_id: UUID
            let symbol, side, quantity, order_type, stop, mode, amount: String
            let take_profit, activation_price, pending_id: String?
        }
        let body = try JSONEncoder().encode(Payload(account_id: scope.accountID, connection_id: scope.connectionID,
            symbol: symbol, side: side, quantity: "0", order_type: orderType, stop: stop, mode: mode, amount: amount,
            take_profit: target, activation_price: activation, pending_id: pendingID))
        let data = try await sendRequest(path: "/match-trader/manual-management/ticket-size", method: "POST",
            accessToken: accessToken, body: body, label: "officialManualSize")
        return try JSONDecoder().decode(OfficialManualSizeCalculation.self, from: data)
    }
}

extension APIService {
    func prepareManualBatch(account: UUID, connection: UUID, symbol: String, targets: [String], accessToken: String,
                            action: ManualManagementAction = .close, value: String? = nil) async throws -> ManualBatchClose {
        struct Payload: Encodable { let account_id, connection_id: UUID; let symbol: String; let position_ids: [String]; let action, value: String? }
        let body = try JSONEncoder().encode(Payload(account_id: account, connection_id: connection, symbol: symbol, position_ids: targets,
            action: action == .close ? nil : action.rawValue, value: value))
        let data = try await sendRequest(path: "/match-trader/manual-management/batches/\(action == .close ? "close" : "protection")-preview", method: "POST", accessToken: accessToken, body: body, label: "manualBatchPreview")
        return try JSONDecoder().decode(ManualBatchClose.self, from: data)
    }
    func confirmManualBatch(_ batch: ManualBatchClose, account: UUID, connection: UUID, accessToken: String, reconcileOnly: Bool) async throws -> ManualBatchClose {
        var payload = ["account_id": account.uuidString, "connection_id": connection.uuidString]
        if !reconcileOnly {
            payload["evidence_hash"] = batch.evidence_hash
            payload["confirmation"] = batch.isClosure ? "CONFIRM EXACT LIVE POSITION CLOSURES" : "CONFIRM EXACT LIVE POSITION PROTECTION"
        }
        let data = try await sendRequest(path: "/match-trader/manual-management/batches/\(batch.id)/\(reconcileOnly ? "reconcile" : "confirm")", method: "POST", accessToken: accessToken, body: try JSONEncoder().encode(payload), label: "manualBatchResult", allowsAuthRefresh: reconcileOnly)
        return try JSONDecoder().decode(ManualBatchClose.self, from: data)
    }
}


extension APIService {
    /// One coalesced read-only history/position synchronization after verified owner execution.
    /// A display refresh failure never changes the already received broker result or resends a mutation.
    func refreshAfterVerifiedAquaAction(account: UUID, accessToken: String) async -> String? {
        do {
            let result = try await fullSyncMatchTrader(
                MatchTraderSyncRequest(broker: "Aqua Funding", accountId: account.uuidString, symbols: []), accessToken: accessToken)
            guard result.success == true else { return "Broker result verified; account/history refresh is pending." }
            await MainActor.run {
                LedgerTruthRevision.advance()
                AppRefreshCoordinator.shared.invalidateLedgerTruth()
                TradingCalendarViewModel.invalidateLedgerTruth()
                NotificationCenter.default.post(name: .ledgerTruthDidChange, object: nil)
            }
            return nil
        } catch { return "Broker result verified; account/history refresh is pending. No transaction was retried." }
    }
}

extension APIService {
    func supervisedMinimumReview(scope: OfficialManualTicketScope, symbol: String, side: String,
                                 stop: String, target: String, accessToken: String) async throws -> OfficialManualTicketPreview {
        struct Input: Encodable {
            let account_id, connection_id: UUID
            let symbol, side, stop, target: String
        }
        struct Review: Decodable {
            let account_id, connection_id: UUID
            let stopped, can_submit, execution_authorized: Bool
            let ticket: OfficialManualTicketPreview
        }
        let body = try JSONEncoder().encode(Input(account_id: scope.accountID, connection_id: scope.connectionID,
            symbol: symbol, side: side, stop: stop, target: target))
        let data = try await sendRequest(path: "/match-trader/manual-management/supervised-minimum",
            method: "POST", accessToken: accessToken, body: body, label: "supervisedMinimumReview", allowsAuthRefresh: false)
        let r = try JSONDecoder().decode(Review.self, from: data)
        guard r.account_id == scope.accountID, r.connection_id == scope.connectionID,
              r.stopped, !r.can_submit, !r.execution_authorized, !r.ticket.can_submit,
              r.ticket.execution_policy == "QUALIFIED_RISK", r.ticket.state == "PREVIEW_ONLY",
              r.ticket.order_type == "MARKET", r.ticket.symbol == symbol, r.ticket.side == side
        else { throw URLError(.badServerResponse) }
        return r.ticket
    }
}
