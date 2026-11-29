import Foundation

extension APIService {
    func manualManagementContext(account: UUID, connection: UUID, accessToken: String) async throws -> ManualManagementContext {
        let data = try await sendRequest(path: "/match-trader/manual-management/context?account_id=\(account)&connection_id=\(connection)",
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
                                 target: String, symbol: String, value: String?, accessToken: String) async throws -> ManualManagementPreview {
        struct Payload: Encodable { let account_id, connection_id: UUID; let action, target_id, symbol: String; let value: String? }
        let body = try JSONEncoder().encode(Payload(account_id: account, connection_id: connection,
            action: action.rawValue, target_id: target, symbol: symbol, value: value))
        let data = try await sendRequest(path: "/match-trader/manual-management/preview", method: "POST",
            accessToken: accessToken, body: body, label: "manualManagementPreview")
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
                                     activation: String?, pendingID: String?, accessToken: String) async throws -> OfficialManualOrderIntent {
        struct Payload: Encodable {
            let account_id, connection_id: UUID
            let symbol, side, quantity, order_type, stop: String
            let take_profit, activation_price, pending_id: String?
        }
        let body = try JSONEncoder().encode(Payload(account_id: scope.accountID, connection_id: scope.connectionID,
            symbol: symbol, side: side, quantity: quantity, order_type: orderType, stop: stop,
            take_profit: target, activation_price: activation, pending_id: pendingID))
        let data = try await sendRequest(path: "/match-trader/manual-management/ticket-prepare", method: "POST",
            accessToken: accessToken, body: body, label: "officialManualTicketPreview")
        return try JSONDecoder().decode(OfficialManualOrderIntent.self, from: data)
    }
}


extension APIService {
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
