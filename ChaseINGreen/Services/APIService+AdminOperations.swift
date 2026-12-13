import Foundation

extension APIService {
    func fetchAdminOperations(accessToken: String) async throws -> AdminOperationsSnapshot {
        let data = try await sendRequest(path: "/admin/auto-trader/snapshot", method: "GET",
                                        accessToken: accessToken, label: "adminOperationsSnapshot")
        return try JSONDecoder().decode(AdminOperationsSnapshot.self, from: data)
    }
    func fetchAdminOperationsEvents(accessToken: String, cursor: String) async throws -> OperationsFeed {
        var components = URLComponents()
        components.queryItems = [URLQueryItem(name: "limit", value: "30"), URLQueryItem(name: "cursor", value: cursor)]
        let data = try await sendRequest(path: "/admin/auto-trader/events?" + (components.percentEncodedQuery ?? ""),
                                        method: "GET", accessToken: accessToken, label: "adminOperationsEvents")
        return try JSONDecoder().decode(OperationsFeed.self, from: data)
    }
    func saveAdminWatch(accessToken: String, revision: Int, items: [OperationsWatch]) async throws {
        struct Item: Encodable { let id: String; let enabled: Bool; let priority: Int }
        struct Body: Encodable { let revision: Int; let instruments: [Item] }
        let body = try JSONEncoder().encode(Body(revision: revision, instruments: items.map {
            Item(id: $0.id, enabled: $0.enabled, priority: $0.priority)
        }))
        _ = try await sendRequest(path: "/admin/auto-trader/watch-universe", method: "PUT",
                                  accessToken: accessToken, body: body, label: "adminObservationPreferences")
    }
}

extension APIService {
    func fetchBrokerOperationsEvidence(accessToken: String, cursor: [String]?) async throws -> BrokerOperationsEvidence {
        var components = URLComponents()
        var query = [URLQueryItem(name: "limit", value: "30")]
        if let cursor {
            let data = try JSONEncoder().encode(cursor)
            query.append(URLQueryItem(name: "cursor", value: String(decoding: data, as: UTF8.self)))
        }
        components.queryItems = query
        let data = try await sendRequest(path: "/admin/auto-trader/broker-evidence?" + (components.percentEncodedQuery ?? ""),
                                         method: "GET", accessToken: accessToken, label: "brokerEvidence")
        return try JSONDecoder().decode(BrokerOperationsEvidence.self, from: data)
    }
}

extension APIService {
    func fetchTraderObservations(accessToken: String) async throws -> TraderObservations {
        let data = try await sendRequest(path: "/admin/auto-trader/trade-observations", method: "GET", accessToken: accessToken, label: "tradeObservations")
        return try JSONDecoder().decode(TraderObservations.self, from: data)
    }
    func recordTraderIntent(accessToken: String, observationID: String, intent: String, requestID: UUID) async throws {
        struct Body: Encodable { let observation_id, request_id, intent: String }
        let body = try JSONEncoder().encode(Body(observation_id: observationID, request_id: requestID.uuidString, intent: intent))
        _ = try await sendRequest(path: "/admin/auto-trader/control-intents", method: "POST", accessToken: accessToken, body: body, label: "auditControlIntent")
    }
}

extension APIService {
    func ownerRegistry(accessToken: String, generation: UInt64,
                       selected: OwnerRegistry.Account?) async throws -> OwnerRegistry {
        var path = "/admin/auto-trader/account-registry"
        if let account = selected {
            guard let connection = account.connection_id else { throw OwnerRegistry.Issue.mismatch }
            path += "?account_id=\(account.id)&connection_id=\(connection)"
        }
        let data = try await sendRequest(path: path, method: "GET", accessToken: accessToken,
                                         label: "ownerRegistry", expectedAuthGeneration: generation)
        try Task.checkCancellation()
        guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { throw CancellationError() }
        return try OwnerRegistry.decode(data, selected: selected)
    }
}

extension APIService {
    func validatePersonalOnce(account: OwnerRegistry.Account, generation: UInt64) async throws -> String {
        struct Body: Encodable {
            let account_id, connection_id: UUID
            let validate_only = true
        }
        struct Result: Decodable {
            let execution_authorized, automatic_retry, validate_only: Bool
            let state, pair, side, size, limit: String
            struct Evidence: Decodable {
                let maker_pct, taker_pct, cash_available, book_received_at: String
            }
            let evidence: Evidence
        }
        let session = AuthSessionCoordinator.shared
        guard account.broker == "kraken", let connection = account.connection_id,
              !account.execution_authorized, session.isCurrentSession(generation)
        else { throw OwnerRegistry.Issue.mismatch }
        let token = try await session.validAccessToken()
        let body = try JSONEncoder().encode(Body(account_id: account.id, connection_id: connection))
        let data = try await sendRequest(path: "/admin/auto-trader/kraken/validate-usdt-usd-once",
            method: "POST", accessToken: token, body: body, label: "personalKrakenValidation",
            timeoutInterval: 40, allowsAuthRefresh: false, expectedAuthGeneration: generation)
        let result = try JSONDecoder().decode(Result.self, from: data)
        guard session.isCurrentSession(generation), !result.execution_authorized,
              !result.automatic_retry, result.validate_only, result.pair == "USDTZUSD",
              result.side == "sell", result.size == "5", result.limit == "1.01000"
        else { throw OwnerRegistry.Issue.mismatch }
        let e = result.evidence
        switch result.state {
        case "VALIDATED_ONLY":
            return "Validated only · No order placed\nBook received \(e.book_received_at)\nCash available \(e.cash_available) USDT · Maker \(e.maker_pct)% · Taker \(e.taker_pct)%"
        case "REJECTED": return "Kraken rejected validation. Review the saved response."
        default: return "Result unknown. Do not retry."
        }
    }
}

extension APIService {
    func krakenCapital(_ ids: [String: [UUID]], generation: UInt64) async throws -> KrakenCapitalReview {
        let session = AuthSessionCoordinator.shared
        guard session.isCurrentSession(generation) else { throw CancellationError() }
        let token = try await session.validAccessToken()
        let data = try await sendRequest(path: "/admin/auto-trader/kraken/capital-review",
            method: "POST", accessToken: token, body: try JSONEncoder().encode(ids),
            label: "ownerKrakenRead", timeoutInterval: 32, allowsAuthRefresh: false,
            expectedAuthGeneration: generation)
        guard session.isCurrentSession(generation) else { throw CancellationError() }
        return try KrakenCapitalReview.checked(data, expected: ids)
    }
}
