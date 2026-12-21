//
//  APIService+BrokerSync.swift
//  ChaseINGreen
//
//  By: Otis Young II
// --------------------------------------------------------------
// PURPOSE
// --------------------------------------------------------------
// ✅ Broker login and synchronization API calls
// ✅ Broker connection health for Bat Cave status lights
// ✅ Aqua Funding login through its Match-Trader backend adapter
// ✅ Match-Trader account, position, and full synchronization
// ✅ IBKR health, account, position, and full synchronization
//
// IMPORTANT RULES
// --------------------------------------------------------------
// ✅ Swift never sends a Match-Trader server URL
// ✅ Swift never sends a Match-Trader broker ID
// ✅ Swift never sends co-auth cookies
// ✅ Swift never sends refresh cookies
// ✅ Swift never sends tradingApiToken values
// ✅ Match-Trader sessions remain backend-side
// ✅ Each broker keeps its own authentication architecture
// ✅ No live orders are placed here
// --------------------------------------------------------------

import Foundation

private let matchTraderHealthRequestCoalescer =
    AquaHealthRequestCoalescer<MatchTraderAuthHealthResponse>()

private final class MatchTraderAPICache: @unchecked Sendable {
    static let shared = MatchTraderAPICache()

    private struct Timed<Value> {
        let value: Value
        let savedAt: Date
    }

    private struct PersistedInstruments: Codable {
        let response: MatchTraderInstrumentsResponse
        let savedAt: Date
    }

    private let lock = NSLock()
    private var health: [String: Timed<MatchTraderAuthHealthResponse>] = [:]
    private var positions: [String: Timed<MatchTraderPositionsResponse>] = [:]
    private var instruments: [String: Timed<MatchTraderInstrumentsResponse>] = [:]
    private var quotes: [String: Timed<MatchTraderLiveQuoteResponse>] = [:]
    private let maximumEntriesPerStore = 128
    private let instrumentLifetime: TimeInterval = 86_400
    private let staleInstrumentLifetime: TimeInterval = 30 * 86_400
    private let instrumentDefaultsPrefix = "aqua.instrument-cache."

    private func fresh<Value>(
        _ item: Timed<Value>?,
        lifetime: TimeInterval
    ) -> Value? {
        guard let item,
              Date().timeIntervalSince(item.savedAt) < lifetime else {
            return nil
        }
        return item.value
    }

    private func ownerKey(accessToken: String) -> String {
        APIRefreshKey.ownerScope(accessToken: accessToken)
    }

    private func scopedKey(
        accessToken: String,
        value: String
    ) -> String {
        "\(ownerKey(accessToken: accessToken)):\(value)"
    }

    private func trim<Value>(_ store: inout [String: Timed<Value>]) {
        let overflow = store.count - maximumEntriesPerStore
        guard overflow > 0 else { return }

        let oldestKeys = store
            .sorted { $0.value.savedAt < $1.value.savedAt }
            .prefix(overflow)
            .map(\.key)

        for key in oldestKeys {
            store.removeValue(forKey: key)
        }
    }

    func cachedHealth(
        accessToken: String
    ) -> MatchTraderAuthHealthResponse? {
        let key = ownerKey(accessToken: accessToken)
        lock.lock()
        defer { lock.unlock() }
        return fresh(health[key], lifetime: 120)
    }

    func saveHealth(
        _ value: MatchTraderAuthHealthResponse,
        accessToken: String
    ) {
        let key = ownerKey(accessToken: accessToken)
        lock.lock()
        health[key] = Timed(value: value, savedAt: Date())
        trim(&health)
        lock.unlock()
    }

    func cachedPositions(
        accountId: String?,
        accessToken: String
    ) -> MatchTraderPositionsResponse? {
        let accountKey = accountId?.lowercased() ?? "all"
        let key = scopedKey(
            accessToken: accessToken,
            value: accountKey
        )
        lock.lock()
        defer { lock.unlock() }
        return fresh(positions[key], lifetime: 90)
    }

    func savePositions(
        _ value: MatchTraderPositionsResponse,
        accountId: String?,
        accessToken: String
    ) {
        let accountKey = accountId?.lowercased() ?? "all"
        let key = scopedKey(
            accessToken: accessToken,
            value: accountKey
        )
        lock.lock()
        positions[key] = Timed(value: value, savedAt: Date())
        trim(&positions)
        lock.unlock()
    }

    func cachedInstruments(
        accountId: String,
        accessToken: String
    ) -> MatchTraderInstrumentsResponse? {
        let key = scopedKey(
            accessToken: accessToken,
            value: accountId.lowercased()
        )
        lock.lock()
        if let memory = fresh(instruments[key], lifetime: instrumentLifetime) {
            lock.unlock()
            return memory
        }
        lock.unlock()

        guard let data = UserDefaults.standard.data(
            forKey: instrumentDefaultsPrefix + key
        ),
        let persisted = try? JSONDecoder().decode(
            PersistedInstruments.self,
            from: data
        ),
        Date().timeIntervalSince(persisted.savedAt) < instrumentLifetime else {
            return nil
        }

        lock.lock()
        instruments[key] = Timed(
            value: persisted.response,
            savedAt: persisted.savedAt
        )
        trim(&instruments)
        lock.unlock()
        return persisted.response
    }

    func saveInstruments(
        _ value: MatchTraderInstrumentsResponse,
        accountId: String,
        accessToken: String
    ) {
        let key = scopedKey(
            accessToken: accessToken,
            value: accountId.lowercased()
        )
        lock.lock()
        instruments[key] =
            Timed(value: value, savedAt: Date())
        trim(&instruments)
        lock.unlock()
        let persisted = PersistedInstruments(
            response: value,
            savedAt: Date()
        )
        if let data = try? JSONEncoder().encode(persisted) {
            UserDefaults.standard.set(
                data,
                forKey: instrumentDefaultsPrefix + key
            )
        }
    }

    func staleInstruments(
        accountId: String,
        accessToken: String
    ) -> MatchTraderInstrumentsResponse? {
        let key = scopedKey(
            accessToken: accessToken,
            value: accountId.lowercased()
        )
        lock.lock()
        if let memory = instruments[key],
           Date().timeIntervalSince(memory.savedAt) < staleInstrumentLifetime {
            lock.unlock()
            return memory.value
        }
        lock.unlock()

        guard let data = UserDefaults.standard.data(
            forKey: instrumentDefaultsPrefix + key
        ),
        let persisted = try? JSONDecoder().decode(
            PersistedInstruments.self,
            from: data
        ),
        Date().timeIntervalSince(persisted.savedAt) < staleInstrumentLifetime else {
            return nil
        }
        return persisted.response
    }

    func cachedSessionOpen(
        accountId: String,
        symbol: String,
        accessToken: String
    ) -> Bool? {
        guard let response = cachedInstruments(
            accountId: accountId,
            accessToken: accessToken
        ) else {
            return nil
        }

        return response.instruments?.first(where: {
            $0.symbol.caseInsensitiveCompare(symbol) == .orderedSame
        })?.sessionOpen
    }

    func cachedQuote(
        accountId: String,
        symbol: String,
        accessToken: String
    ) -> MatchTraderLiveQuoteResponse? {
        let key = scopedKey(
            accessToken: accessToken,
            value: "\(accountId.lowercased()):\(symbol.uppercased())"
        )
        lock.lock()
        defer { lock.unlock() }
        return fresh(quotes[key], lifetime: 12)
    }

    func saveQuote(
        _ value: MatchTraderLiveQuoteResponse,
        accountId: String,
        symbol: String,
        accessToken: String
    ) {
        let key = scopedKey(
            accessToken: accessToken,
            value: "\(accountId.lowercased()):\(symbol.uppercased())"
        )
        lock.lock()
        quotes[key] = Timed(value: value, savedAt: Date())
        trim(&quotes)
        lock.unlock()
    }

    func invalidate(
        accessToken: String,
        accountId: String? = nil
    ) {
        let owner = ownerKey(accessToken: accessToken)
        lock.lock()
        defer { lock.unlock() }

        if let accountId {
            let clean = accountId.lowercased()
            positions.removeValue(forKey: "\(owner):\(clean)")
            positions.removeValue(forKey: "\(owner):all")
            quotes = quotes.filter {
                !$0.key.hasPrefix("\(owner):\(clean):")
            }
        } else {
            health.removeValue(forKey: owner)
            positions = positions.filter {
                !$0.key.hasPrefix("\(owner):")
            }
            instruments = instruments.filter {
                !$0.key.hasPrefix("\(owner):")
            }
            quotes = quotes.filter {
                !$0.key.hasPrefix("\(owner):")
            }
            for key in UserDefaults.standard.dictionaryRepresentation().keys
            where key.hasPrefix(instrumentDefaultsPrefix + owner + ":") {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
    }

    func invalidatePositionState(
        accessToken: String,
        accountId: String? = nil
    ) {
        let owner = ownerKey(accessToken: accessToken)
        lock.lock()
        defer { lock.unlock() }

        if let accountId {
            let clean = accountId.lowercased()
            positions.removeValue(forKey: "\(owner):\(clean)")
            positions.removeValue(forKey: "\(owner):all")
            quotes = quotes.filter {
                !$0.key.hasPrefix("\(owner):\(clean):")
            }
        } else {
            positions = positions.filter {
                !$0.key.hasPrefix("\(owner):")
            }
            quotes = quotes.filter {
                !$0.key.hasPrefix("\(owner):")
            }
        }
    }
}

extension APIService {

    func registerKrakenConnection(
        _ payload: KrakenConnectionCreateRequest,
        accessToken: String
    ) async throws -> KrakenConnectionResponse {
        let body = try encode(payload, label: "registerKrakenConnection")
        let data = try await sendRequest(
            path: "/crypto-brokers/kraken/connections",
            method: "POST", accessToken: accessToken, body: body,
            label: "registerKrakenConnection", allowsAuthRefresh: false
        )
        return try decode(KrakenConnectionResponse.self, from: data,
                          label: "registerKrakenConnection")
    }

    func fetchKrakenConnections(
        accessToken: String
    ) async throws -> KrakenConnectionsResponse {
        let data = try await sendRequest(
            path: "/crypto-brokers/kraken/connections",
            method: "GET", accessToken: accessToken,
            label: "fetchKrakenConnections"
        )
        return try decode(KrakenConnectionsResponse.self, from: data,
                          label: "fetchKrakenConnections")
    }

    func renameKrakenConnection(
        connectionId: String,
        name: String,
        accessToken: String
    ) async throws -> KrakenConnectionResponse {
        let body = try encode(
            KrakenConnectionRenameRequest(connectionName: name),
            label: "renameKrakenConnection"
        )
        let data = try await sendRequest(
            path: "/crypto-brokers/kraken/connections/\(connectionId)",
            method: "PATCH", accessToken: accessToken, body: body,
            label: "renameKrakenConnection"
        )
        return try decode(KrakenConnectionResponse.self, from: data,
                          label: "renameKrakenConnection")
    }

    func disconnectKrakenConnection(
        connectionId: String,
        accessToken: String
    ) async throws -> KrakenDeletionResponse {
        let data = try await sendRequest(
            path: "/crypto-brokers/kraken/connections/\(connectionId)",
            method: "DELETE", accessToken: accessToken,
            label: "disconnectKrakenConnection"
        )
        let mutation = try decode(
            KrakenDeletionResponse.self,
            from: data,
            label: "disconnectKrakenConnection"
        )
        guard mutation.success,
              mutation.connectionId == connectionId,
              mutation.connectionDeleted,
              mutation.accountDeleted,
              mutation.credentialsDeleted,
              mutation.historyPreserved,
              mutation.lifecycleStatus.lowercased() == "deleted" else {
            throw KrakenDeletionVerificationError.mutationNotConfirmed
        }

        // These direct reads intentionally bypass coordinator cache/fallback.
        async let connectionRead = fetchKrakenConnections(accessToken: accessToken)
        async let accountRead = fetchBrokerAccounts(
            accessToken: accessToken,
            includeInactive: true
        )
        let (connections, accounts) = try await (connectionRead, accountRead)
        guard !connections.connections.contains(where: { $0.connectionId == connectionId }),
              !accounts.contains(where: {
                  $0.broker.lowercased() == "kraken"
                      && ($0.brokerConnectionId == connectionId || $0.accountId == connectionId)
              }) else {
            throw KrakenDeletionVerificationError.canonicalStateStillActive
        }
        return mutation
    }

    private enum KrakenDeletionVerificationError: LocalizedError {
        case mutationNotConfirmed
        case canonicalStateStillActive

        var errorDescription: String? {
            switch self {
            case .mutationNotConfirmed:
                return "Kraken deletion could not be confirmed by the server."
            case .canonicalStateStillActive:
                return "Kraken deletion verification is pending because the account remains active."
            }
        }
    }

    func fetchKrakenInstruments(
        accessToken: String
    ) async throws -> KrakenInstrumentUniverseResponse {
        let data = try await sendRequest(
            path: "/crypto-brokers/kraken/instruments",
            method: "GET",
            accessToken: accessToken,
            label: "fetchKrakenInstruments"
        )
        return try decode(
            KrakenInstrumentUniverseResponse.self,
            from: data,
            label: "fetchKrakenInstruments"
        )
    }

    func previewKrakenExecution(
        _ request: KrakenExecutionPreviewRequest,
        accessToken: String
    ) async throws -> KrakenExecutionPreviewResponse {
        let body = try encode(request, label: "previewKrakenExecution")
        let data = try await sendRequest(
            path: request.protectiveStop == nil ? "/crypto-brokers/kraken/execution/preview" : "/crypto-brokers/kraken/execution/conditional-preview",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "previewKrakenExecution", allowsAuthRefresh: false
        )
        return try decode(
            KrakenExecutionPreviewResponse.self,
            from: data,
            label: "previewKrakenExecution"
        )
    }

    func syncKrakenConnection(
        connectionId: String,
        accessToken: String
    ) async throws -> KrakenSyncResponse {
        let body = try encode(KrakenConnectionActionRequest(
            connectionId: connectionId), label: "syncKrakenConnection")
        let data = try await sendRequest(
            path: "/crypto-brokers/kraken/sync", method: "POST",
            accessToken: accessToken, body: body, label: "syncKrakenConnection",
            expectedAuthGeneration: AuthSessionCoordinator.shared.sessionGeneration
        )
        return try decode(KrakenSyncResponse.self, from: data,
                          label: "syncKrakenConnection")
    }

    func clearMatchTraderLocalCache(
        accessToken: String
    ) {
        MatchTraderAPICache.shared.invalidate(
            accessToken: accessToken
        )
    }

    // MARK: - Broker Connection Health

    func fetchBrokerConnectionHealth(
        accessToken: String
    ) async throws -> BrokerConnectionHealthResponse {
        let data = try await sendRequest(
            path: "/broker-connections/health",
            method: "GET",
            accessToken: accessToken,
            label: "fetchBrokerConnectionHealth"
        )

        return try decode(
            BrokerConnectionHealthResponse.self,
            from: data,
            label: "fetchBrokerConnectionHealth"
        )
    }

    // MARK: - Aqua Funding / Match-Trader Login

    func loginMatchTrader(
        _ payload: MatchTraderLoginRequest,
        accessToken: String
    ) async throws -> MatchTraderLoginResponse {
        let body = try encode(
            payload,
            label: "loginMatchTrader"
        )

        let data = try await sendRequest(
            path: "/match-trader/auth/login",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "loginMatchTrader"
        )

        let response = try decode(
            MatchTraderLoginResponse.self,
            from: data,
            label: "loginMatchTrader"
        )
        MatchTraderAPICache.shared.invalidate(
            accessToken: accessToken
        )
        return response
    }

    func fetchMatchTraderAuthHealth(
        accessToken: String,
        forceRefresh: Bool = false
    ) async throws -> MatchTraderAuthHealthResponse {
        if !forceRefresh,
           let cached = MatchTraderAPICache.shared.cachedHealth(
                accessToken: accessToken
           ) {
            print("[AquaHealth] action=cache-hit")
            return cached
        }

        let ownerKey = APIRefreshKey.ownerScope(accessToken: accessToken)
        let result = try await matchTraderHealthRequestCoalescer.value(
            for: ownerKey
        ) { [self] in
            print("[AquaHealth] action=start-network")
            let data = try await sendRequest(
                path: "/match-trader/auth/health",
                method: "GET",
                accessToken: accessToken,
                label: "fetchMatchTraderAuthHealth"
            )

            let response = try decode(
                MatchTraderAuthHealthResponse.self,
                from: data,
                label: "fetchMatchTraderAuthHealth"
            )
            MatchTraderAPICache.shared.saveHealth(
                response,
                accessToken: accessToken
            )
            return response
        }
        if result.source == .joinedInflight {
            print("[AquaHealth] action=join-inflight")
        }
        return result.value
    }

    func discoverMatchTraderAccounts(
        connectionId: String?,
        accessToken: String
    ) async throws -> MatchTraderLoginResponse {
        let body = try encode(
            MatchTraderRefreshRequest(
                connectionId: connectionId,
                discoverAccounts: true
            ),
            label: "discoverMatchTraderAccounts"
        )

        let data = try await sendRequest(
            path: "/match-trader/auth/refresh",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "discoverMatchTraderAccounts"
        )

        let response = try decode(
            MatchTraderLoginResponse.self,
            from: data,
            label: "discoverMatchTraderAccounts"
        )
        MatchTraderAPICache.shared.invalidate(
            accessToken: accessToken
        )
        return response
    }

    // MARK: - Match-Trader Backend Session Sync

    func syncMatchTraderAccounts(
        _ payload: MatchTraderSyncRequest,
        accessToken: String
    ) async throws -> BrokerSyncResponse {
        let body = try encode(
            payload,
            label: "syncMatchTraderAccounts"
        )

        let data = try await sendRequest(
            path: "/match-trader/accounts/sync",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "syncMatchTraderAccounts"
        )

        return try decode(
            BrokerSyncResponse.self,
            from: data,
            label: "syncMatchTraderAccounts"
        )
    }

    func syncMatchTraderPositions(
        _ payload: MatchTraderSyncRequest,
        accessToken: String
    ) async throws -> BrokerSyncResponse {
        let body = try encode(
            payload,
            label: "syncMatchTraderPositions"
        )

        let data = try await sendRequest(
            path: "/match-trader/positions/sync",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "syncMatchTraderPositions"
        )

        let response = try decode(
            BrokerSyncResponse.self,
            from: data,
            label: "syncMatchTraderPositions"
        )
        MatchTraderAPICache.shared.invalidatePositionState(
            accessToken: accessToken,
            accountId: payload.accountId
        )
        return response
    }

    func fetchMatchTraderPositions(
        _ payload: MatchTraderSyncRequest,
        accessToken: String,
        forceRefresh: Bool = false
    ) async throws -> MatchTraderPositionsResponse {
        if !forceRefresh,
           let cached = MatchTraderAPICache.shared.cachedPositions(
                accountId: payload.accountId,
                accessToken: accessToken
           ) {
            return cached
        }

        let body = try encode(
            payload,
            label: "fetchMatchTraderPositions"
        )

        let data = try await sendRequest(
            path: "/match-trader/positions",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "fetchMatchTraderPositions",
            // The roster path is persisted-state only. Live broker probing is
            // reserved for selected-account and explicit sync operations.
            timeoutInterval: 45
        )

        let response = try decode(
            MatchTraderPositionsResponse.self,
            from: data,
            label: "fetchMatchTraderPositions"
        )
        MatchTraderAPICache.shared.savePositions(
            response,
            accountId: payload.accountId,
            accessToken: accessToken
        )
        return response
    }

    func fetchMatchTraderInstruments(
        accountId: String,
        accessToken: String,
        forceRefresh: Bool = false,
        canonicalAccountID: UUID? = nil,
        connectionID: String? = nil
    ) async throws -> MatchTraderInstrumentsResponse {
        let cacheAccountID = canonicalAccountID == nil && connectionID == nil
            ? accountId
            : [accountId, canonicalAccountID?.uuidString ?? "", connectionID ?? ""].joined(separator: "|")
        func matchesScope(_ result: MatchTraderInstrumentsResponse) -> Bool {
            if canonicalAccountID == nil && connectionID == nil { return true }
            guard let account = canonicalAccountID, let connection = connectionID.flatMap(UUID.init(uuidString:)) else { return false }
            return TicketCatalogPolicy.matches(native: accountId, account: account, connection: connection,
                receivedNative: result.accountId, receivedAccount: result.canonicalAccountID,
                receivedConnection: result.connectionID, success: result.success)
        }
        if !forceRefresh,
           let cached = MatchTraderAPICache.shared.cachedInstruments(
                accountId: cacheAccountID,
                accessToken: accessToken
           ), matchesScope(cached) {
            print(
                "[AquaInstrumentCatalog] source=cache "
                + "account=\(accountId) count=\(cached.instruments?.count ?? 0)"
            )
            return cached
        }

        let stale = MatchTraderAPICache.shared.staleInstruments(
            accountId: cacheAccountID,
            accessToken: accessToken
        )
        print(
            "[AquaInstrumentCatalog] source=network "
            + "reason=\(forceRefresh ? "manual-refresh" : "cache-miss") "
            + "account=\(accountId)"
        )

        struct OfficialInstrumentRequest: Encodable {
            let broker = "Aqua Funding"
            let account_id: String
            let canonical_account_id: String?
            let connection_id: String?
            let symbols: [String] = []
        }
        let body = try encode(OfficialInstrumentRequest(account_id: accountId,
            canonical_account_id: canonicalAccountID?.uuidString.lowercased(), connection_id: connectionID),
            label: "fetchMatchTraderInstruments")

        let catalogPath: String
        if let canonicalAccountID, let connection = connectionID.flatMap(UUID.init(uuidString:)) {
            catalogPath = "/match-trader/readonly/connections/\(connection.uuidString)/accounts/\(canonicalAccountID.uuidString)/instruments"
        } else if canonicalAccountID == nil && connectionID == nil {
            catalogPath = "/match-trader/instruments"
        } else {
            throw URLError(.badURL)
        }
        let data: Data
        do {
            data = try await sendRequest(
                path: catalogPath,
                method: "POST",
                accessToken: accessToken,
                body: body,
                label: "fetchMatchTraderInstruments"
            )
        } catch {
            if canonicalAccountID == nil, connectionID == nil, let stale { return stale }
            throw error
        }

        let response = try decode(
            MatchTraderInstrumentsResponse.self,
            from: data,
            label: "fetchMatchTraderInstruments"
        )
        guard matchesScope(response) else {
            if response.success != true { throw AquaCatalogIssue.unsuccessful }
            if response.accountId != accountId { throw AquaCatalogIssue.native }
            if response.canonicalAccountID == nil { throw AquaCatalogIssue.noAccount }
            if response.canonicalAccountID != canonicalAccountID { throw AquaCatalogIssue.account }
            if response.connectionID == nil { throw AquaCatalogIssue.noConnection }
            throw AquaCatalogIssue.connection
        }
        MatchTraderAPICache.shared.saveInstruments(
            response,
            accountId: cacheAccountID,
            accessToken: accessToken
        )
        print(
            "[AquaInstrumentCatalog] source=network account=\(accountId) "
            + "count=\(response.instruments?.count ?? 0)"
        )
        return response
    }

    func cachedMatchTraderSessionOpen(
        accountId: String,
        symbol: String,
        accessToken: String
    ) -> Bool? {
        MatchTraderAPICache.shared.cachedSessionOpen(
            accountId: accountId,
            symbol: symbol,
            accessToken: accessToken
        )
    }

    func fetchMatchTraderQuote(
        accountId: String,
        symbol: String,
        accessToken: String,
        forceRefresh: Bool = false,
        canonicalAccountID: UUID? = nil,
        connectionID: UUID? = nil
    ) async throws -> MatchTraderLiveQuoteResponse {
        let cacheAccount = [accountId, canonicalAccountID?.uuidString ?? "", connectionID?.uuidString ?? ""].joined(separator: "|")
        if !forceRefresh,
           let cached = MatchTraderAPICache.shared.cachedQuote(
                accountId: cacheAccount,
                symbol: symbol,
                accessToken: accessToken
           ) {
            return cached
        }

        let body = try encode(
            MatchTraderLiveQuoteRequest(
                broker: "Aqua Funding",
                accountId: accountId,
                symbol: symbol,
                canonicalAccountID: canonicalAccountID,
                connectionID: connectionID
            ),
            label: "fetchMatchTraderQuote"
        )

        let data = try await sendRequest(
            path: "/match-trader/quote",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "fetchMatchTraderQuote"
        )

        let response = try decode(
            MatchTraderLiveQuoteResponse.self,
            from: data,
            label: "fetchMatchTraderQuote"
        )
        MatchTraderAPICache.shared.saveQuote(
            response,
            accountId: cacheAccount,
            symbol: symbol,
            accessToken: accessToken
        )
        return response
    }

    func manageMatchTraderPosition(
        _ payload: MatchTraderPositionManagementRequest,
        accessToken: String
    ) async throws -> MatchTraderPositionManagementResponse {
        let body = try encode(
            payload,
            label: "manageMatchTraderPosition"
        )

        let data = try await sendRequest(
            path: "/match-trader/positions/manage",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "manageMatchTraderPosition"
        )

        let response = try decode(
            MatchTraderPositionManagementResponse.self,
            from: data,
            label: "manageMatchTraderPosition"
        )
        MatchTraderAPICache.shared.invalidate(
            accessToken: accessToken,
            accountId: payload.accountId
        )
        return response
    }

    func openMatchTraderMarketPosition(
        _ payload: MatchTraderMarketEntryRequest,
        accessToken: String
    ) async throws -> MatchTraderMarketEntryResponse {
        let body = try encode(
            payload,
            label: "openMatchTraderMarketPosition"
        )

        let data = try await sendRequest(
            path: "/match-trader/positions/open",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "openMatchTraderMarketPosition"
        )

        let response = try decode(
            MatchTraderMarketEntryResponse.self,
            from: data,
            label: "openMatchTraderMarketPosition"
        )
        MatchTraderAPICache.shared.invalidate(
            accessToken: accessToken,
            accountId: payload.accountId
        )
        return response
    }

    func clearAllBackendTrades(
        accessToken: String
    ) async throws -> BackendTradeClearResponse {
        let body = try encode(
            BackendTradeClearRequest(
                confirmation: "CLEAR ALL BACKEND TRADES"
            ),
            label: "clearAllBackendTrades"
        )

        let data = try await sendRequest(
            path: "/trades/clear-backend-trades",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "clearAllBackendTrades"
        )

        return try decode(
            BackendTradeClearResponse.self,
            from: data,
            label: "clearAllBackendTrades"
        )
    }

    func fullSyncMatchTrader(
        _ payload: MatchTraderSyncRequest,
        accessToken: String
    ) async throws -> BrokerSyncResponse {
        try await AppRefreshCoordinator.shared.syncAquaAccount(payload, accessToken: accessToken)
    }

    func performFullSyncMatchTrader(
        _ payload: MatchTraderSyncRequest,
        accessToken: String
    ) async throws -> BrokerSyncResponse {
        let body = try encode(
            payload,
            label: "fullSyncMatchTrader"
        )

        let data = try await sendRequest(
            path: "/match-trader/sync",
            method: "POST",
            accessToken: accessToken,
            body: body,
            label: "fullSyncMatchTrader"
        )

        return try decode(
            BrokerSyncResponse.self,
            from: data,
            label: "fullSyncMatchTrader"
        )
    }

    // MARK: - IBKR Sync

    func fetchIBKRHealth(
        accessToken: String
    ) async throws -> IBKRHealthResponse {
        let data = try await sendRequest(
            path: "/ibkr/health",
            method: "GET",
            accessToken: accessToken,
            label: "fetchIBKRHealth"
        )

        return try decode(
            IBKRHealthResponse.self,
            from: data,
            label: "fetchIBKRHealth"
        )
    }

    func syncIBKRAccounts(
        accessToken: String
    ) async throws -> BrokerSyncResponse {
        let data = try await sendRequest(
            path: "/ibkr/accounts/sync",
            method: "POST",
            accessToken: accessToken,
            label: "syncIBKRAccounts"
        )

        return try decode(
            BrokerSyncResponse.self,
            from: data,
            label: "syncIBKRAccounts"
        )
    }

    func syncIBKRPositions(
        accessToken: String
    ) async throws -> BrokerSyncResponse {
        let data = try await sendRequest(
            path: "/ibkr/positions/sync",
            method: "POST",
            accessToken: accessToken,
            label: "syncIBKRPositions"
        )

        return try decode(
            BrokerSyncResponse.self,
            from: data,
            label: "syncIBKRPositions"
        )
    }

    func fullSyncIBKR(
        accessToken: String
    ) async throws -> BrokerSyncResponse {
        let data = try await sendRequest(
            path: "/ibkr/sync",
            method: "POST",
            accessToken: accessToken,
            label: "fullSyncIBKR"
        )

        return try decode(
            BrokerSyncResponse.self,
            from: data,
            label: "fullSyncIBKR"
        )
    }

    // MARK: - Local Encoding

    private func encode<T: Encodable>(
        _ value: T,
        label: String
    ) throws -> Data {
        do {
            return try JSONEncoder().encode(value)
        } catch {
            throw BrokerSyncAPIError.encodingFailed(
                label: label,
                underlying: error
            )
        }
    }

    // MARK: - Local Decoding

    private func decode<T: Decodable>(
        _ type: T.Type,
        from data: Data,
        label: String
    ) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            let responseBody = String(
                data: data,
                encoding: .utf8
            ) ?? "Unreadable response body"

            throw BrokerSyncAPIError.decodingFailed(
                label: label,
                responseBody: responseBody,
                underlying: error
            )
        }
    }
}

// MARK: - Broker Sync API Errors

private enum BrokerSyncAPIError: LocalizedError {
    case encodingFailed(
        label: String,
        underlying: Error
    )

    case decodingFailed(
        label: String,
        responseBody: String,
        underlying: Error
    )

    var errorDescription: String? {
        switch self {
        case .encodingFailed(
            let label,
            let underlying
        ):
            return "\(label) could not encode the request: \(underlying.localizedDescription)"

        case .decodingFailed(
            let label,
            let responseBody,
            let underlying
        ):
            return """
            \(label) could not decode the backend response.
            Decoder error: \(underlying.localizedDescription)
            Response body: \(responseBody)
            """
        }
    }
}

extension APIService {
    func readAquaRoom(_ account: BrokerAccountResponse, accessToken: String, generation: UInt64, explicitSync: Bool) async throws -> AquaRoomRead {
        guard APIRefreshKey.ownerScope(accessToken: accessToken) == APIRefreshKey.ownerScope(accessToken: account.userId),
              account.isActive, account.accountStatus == "active", account.connectionStatus == "connected",
              account.sourceMode == "broker_confirmed", account.connectionMode == "official_trader_api",
              (account.participationState ?? "active") == "active",
              account.canonicalAccountId.flatMap(UUID.init(uuidString:)) == account.id,
              let connection = account.brokerConnectionId.flatMap(UUID.init(uuidString:)),
              let number = account.accountNumber, !number.isEmpty else { throw URLError(.userAuthenticationRequired) }
        var request = MatchTraderSyncRequest(broker: "Aqua Funding", accountId: number, symbols: [])
        request.canonicalAccountId = account.id
        request.connectionId = connection
        let data = try await sendRequest(path: BrokerReadback.aquaPath(connection: connection, account: account.id, explicitSync: explicitSync), method: "POST",
            accessToken: accessToken, body: JSONEncoder().encode(request), label: "Aqua account read",
            expectedAuthGeneration: generation)
        let read = try JSONDecoder().decode(AquaRoomRead.self, from: data)
        guard read.matches(account.id, connection: connection, native: number, code: account.currency, now: Date())
        else { throw URLError(.badServerResponse) }
        return read
    }
}

enum AquaCatalogIssue: String, Error {
    case unsuccessful = "Catalog did not confirm success."
    case native = "Provider account number missing or mismatched."
    case noAccount = "Catalog omitted canonical account."
    case account = "Catalog canonical account mismatch."
    case noConnection = "Catalog omitted connection."
    case connection = "Catalog connection mismatch."
    static func reason(_ error: Error) -> String {
        if let issue = error as? Self { return issue.rawValue }
        if error is BrokerSyncAPIError { return "Catalog format unavailable." }
        let code = (error as NSError).code
        if (400...599).contains(code) { return "Catalog HTTP \(code)." }
        return "Catalog request unavailable."
    }
}

extension APIService {
    func krakenReadiness(_ selection: KrakenConnectionSummary, token: String, generation: UInt64) async throws -> String {
        struct Permission: Decodable {
            let balances_readable, open_orders_readable, closed_history_readable, ledger_readable: Bool
            let trading_modification_permitted, close_permitted, execution_feature_enabled: Bool
            let cancel_permitted, amend_permitted: Bool?
        }
        struct LiveBalance: Decodable {
            struct Row: Decodable {
                let asset, total, reserved, available: String
            }
            let observed_at: String
            let assets: [Row]
        }
        struct Check: Decodable {
            let live_balance: LiveBalance?
            let success: Bool
            let connection: KrakenConnectionSummary
            let capabilities: Permission
        }
        struct Account: Decodable {
            struct Asset: Decodable {
                let asset: String
                let available, reserved: Decimal?
            }
            let snapshot_received_at: String?
            let spot_balances: [Asset]?
        }
        struct Snapshot: Decodable {
            let success: Bool
            let connection: KrakenConnectionSummary
            let account_summary: Account
        }
        guard let id = UUID(uuidString: selection.connectionId),
              let kind = selection.ownershipType, ["personal", "business"].contains(kind) else {
            throw URLError(.badServerResponse)
        }
        func matches(_ value: KrakenConnectionSummary) -> Bool {
            value.isActive && value.ownershipType == kind && UUID(uuidString: value.connectionId) == id
        }
        let raw = try await sendRequest(path: "/crypto-brokers/kraken/connections/\(id)/execution-capabilities",
            method: "POST", accessToken: token, label: "Kraken permissions", expectedAuthGeneration: generation)
        let check = try JSONDecoder().decode(Check.self, from: raw)
        guard matches(check.connection) else { throw URLError(.badServerResponse) }
        let c = check.capabilities
        func flag(_ value: Bool?) -> String { value.map { $0 ? "yes" : "no" } ?? "unknown" }
        var report = ["Checked \(Date().formatted()) · Spot only"]
        if check.success {
            report += ["Balances \(flag(c.balances_readable)) · Open orders \(flag(c.open_orders_readable))",
                       "History \(flag(c.closed_history_readable)) · Ledger \(flag(c.ledger_readable))",
                       "Place \(flag(c.trading_modification_permitted)) · Amend \(flag(c.amend_permitted)) · Cancel \(flag(c.cancel_permitted))",
                       c.execution_feature_enabled ? "Protection and approval still required" : "Manual dispatch disabled by server configuration"]
        } else { report.append("Permissions unavailable · Trading blocked") }
        if check.success, c.balances_readable, let live = check.live_balance {
            report.append("Kraken spot balance · \(live.observed_at)")
            if live.assets.isEmpty { report.append("No assets returned") }
            for row in live.assets {
                report.append("\(row.asset) · total \(row.total) · available \(row.available) · held \(row.reserved)")
            }
            return report.joined(separator: "\n")
        }
        report.append("Current balance unavailable")
        do {
            let data = try await sendRequest(path: "/crypto-brokers/kraken/portfolio/\(id)", method: "GET",
                accessToken: token, label: "Kraken snapshot", expectedAuthGeneration: generation)
            let snapshot = try JSONDecoder().decode(Snapshot.self, from: data)
            guard snapshot.success, matches(snapshot.connection) else { throw URLError(.badServerResponse) }
            let account = snapshot.account_summary
            if let time = account.snapshot_received_at, let balances = account.spot_balances, !balances.isEmpty {
                report.append("Saved snapshot · \(time)")
                for row in balances {
                    report.append("\(row.asset) · available \(row.available?.description ?? "unknown") · reserved \(row.reserved?.description ?? "unknown")")
                }
            } else { report.append("Saved balances unavailable") }
        } catch { report.append("Balances unverified · Trading blocked") }
        return report.joined(separator: "\n")
    }
}

struct KrakenOrderReadback: Decodable {
    struct Performance: Decodable {
        let baseline, currency, realized_net: String
        let stopped: Bool
        let protection: String?
    }
    let performance: Performance?
    let reconciliation_error: String?
    struct Record: Decodable {
        let section, reference, symbol, side, order_type, status: String
        let management_blocker: String?
        let intent_id: UUID?
        let version: Int?
        let quantity, filled, price, cost, fee, time: String?
    }
    let connection: KrakenConnectionSummary
    let received_at: String
    let sections: [String:String]
    let records: [Record]
}

extension APIService {
    func readKrakenOrders(_ account: KrakenConnectionSummary, generation: UInt64) async throws -> KrakenOrderReadback {
        guard let id = UUID(uuidString: account.connectionId), account.isActive,
              let kind = account.ownershipType, ["personal","business"].contains(kind) else {
            throw URLError(.badServerResponse)
        }
        let token = try await AuthSessionCoordinator.shared.validAccessToken()
        let data = try await sendRequest(path: "/crypto-brokers/kraken/connections/\(id)/order-results",
            method: "POST", accessToken: token, label: "Kraken order results", allowsAuthRefresh: false,
            expectedAuthGeneration: generation)
        let result = try JSONDecoder().decode(KrakenOrderReadback.self, from: data)
        guard result.connection.isActive, UUID(uuidString: result.connection.connectionId) == id,
              result.connection.ownershipType == kind,
              AuthSessionCoordinator.shared.isCurrentSession(generation) else { throw CancellationError() }
        return result
    }
}

extension APIService {
    func manageKrakenEntry(_ account: KrakenConnectionSummary, row: KrakenOrderReadback.Record,
                           newTotal: String?, generation: UInt64) async throws -> Bool {
        struct Change: Encodable {
            let connection_id, intent_id: UUID
            let transaction_id: String
            let version: Int
            let volume: String?
            let confirm_live_execution: Bool
        }
        struct Receipt: Decodable { let acknowledged: Bool }
        guard let id = UUID(uuidString: account.connectionId), let intent = row.intent_id,
              let version = row.version, row.management_blocker == nil, row.section == "working",
              row.side == "buy", row.order_type == "limit", account.isActive else { throw URLError(.badURL) }
        if let newTotal {
            guard let amount = Decimal(string: newTotal), let old = Decimal(string: row.quantity ?? ""),
                  let filled = Decimal(string: row.filled ?? ""), amount > filled, amount < old else {
                throw URLError(.badURL)
            }
        }
        let operation = newTotal == nil ? "cancel" : "amend"
        let token = try await AuthSessionCoordinator.shared.validAccessToken()
        let body = Change(connection_id: id, intent_id: intent, transaction_id: row.reference,
                          version: version, volume: newTotal, confirm_live_execution: true)
        let data = try await sendRequest(path: "/crypto-brokers/kraken/managed-orders/\(operation)", method: "POST",
            accessToken: token, body: try JSONEncoder().encode(body), label: "Kraken manual change",
            allowsAuthRefresh: false, expectedAuthGeneration: generation)
        return try JSONDecoder().decode(Receipt.self, from: data).acknowledged
    }
}

struct KrakenMinimumTicket: Decodable {
    struct Terms: Decodable {
        let connection: UUID
        let scope, pair, alternate, base, side, price, quantity, quote, bid, ask, fee, available, baseline, net, received: String
        let stop, planned_loss, required, exit_fee: String?
    }
    let intent: UUID
    let digest, expires: String
    let manual_enabled: Bool
    let ticket: Terms
}

extension APIService {
    func krakenMinimum(_ account: KrakenConnectionSummary, pair: String, side: String,
                       stop: String?, quantity: String, limit: String, generation: UInt64) async throws -> KrakenMinimumTicket {
        struct Request: Encodable {
            let connection_id, provider_pair, side: String
            let quantity, limit_price: String?
            let stop: String?
        }
        let token = try await AuthSessionCoordinator.shared.validAccessToken()
        let body = Request(connection_id: account.connectionId, provider_pair: pair, side: side, quantity: quantity.isEmpty ? nil : quantity, limit_price: limit.isEmpty ? nil : limit, stop: stop)
        let data = try await sendRequest(path: "/crypto-brokers/kraken/manual/minimum", method: "POST",
            accessToken: token, body: try JSONEncoder().encode(body), label: "Kraken minimum ticket",
            allowsAuthRefresh: false, expectedAuthGeneration: generation)
        let result = try JSONDecoder().decode(KrakenMinimumTicket.self, from: data)
        let t = result.ticket
        func matches(_ input: String, _ result: String) -> Bool {
            let locale = Locale(identifier: "en_US_POSIX")
            guard input.range(of: #"^[0-9]+(?:\.[0-9]+)?$"#, options: .regularExpression) != nil,
                  let value = Decimal(string: input, locale: locale), value > 0 else { return false }
            return value == Decimal(string: result, locale: locale)
        }
        guard matches(quantity.isEmpty ? t.quantity : quantity, t.quantity),
              matches(limit.isEmpty ? (side == "buy" ? t.ask : t.bid) : limit, t.price),
              side != "buy" || matches(stop ?? "", t.stop ?? ""),
              t.connection == UUID(uuidString: account.connectionId), t.scope == account.ownershipType,
              [t.pair,t.alternate].contains(pair), t.side == side, account.isActive,
              (side == "buy" ? t.stop != nil && t.planned_loss != nil && t.required != nil : t.stop == nil)
        else { throw URLError(.badServerResponse) }
        return result
    }

    func confirmKrakenMinimum(_ order: KrakenMinimumTicket, generation: UInt64) async throws -> String {
        struct Confirmation: Encodable {
            let connection_id, intent, approval: UUID
            let digest: String
            let confirm_live_execution: Bool
        }
        struct Receipt: Decodable { let state: String }
        guard order.manual_enabled else { throw URLError(.userAuthenticationRequired) }
        let body = Confirmation(connection_id: order.ticket.connection, intent: order.intent, approval: UUID(),
                                digest: order.digest, confirm_live_execution: true)
        let token = try await AuthSessionCoordinator.shared.validAccessToken()
        let data = try await sendRequest(path: "/crypto-brokers/kraken/manual/confirm", method: "POST",
            accessToken: token, body: try JSONEncoder().encode(body), label: "Confirm Kraken manual ticket",
            allowsAuthRefresh: false, expectedAuthGeneration: generation)
        return try JSONDecoder().decode(Receipt.self, from: data).state
    }
}

extension APIService {
    func checkSavedKrakenLinks(_ accounts: [KrakenConnectionSummary], token: String,
                               generation: UInt64) async throws -> [String:String] {
        struct Result: Decodable {
            struct Link: Decodable {
                struct Rights: Decodable {
                    let trading_modification_permitted, cancel_permitted, balances_readable: Bool
                }
                struct Funds: Decodable {
                    struct Asset: Decodable { let asset, available, reserved: String }
                    let observed_at: String
                    let assets: [Asset]
                }
                let connection_id: UUID
                let scope, state: String
                let same_key, same_account: [UUID]
                let independent: Bool
                let permissions: Rights?
                let live_balance: Funds?
            }
            let connections: [Link]
        }
        let data = try await sendRequest(path: "/crypto-brokers/kraken/connections/recheck",
            method: "POST", accessToken: token, label: "Check saved Kraken connections",
            allowsAuthRefresh: false, expectedAuthGeneration: generation)
        let links = try JSONDecoder().decode(Result.self, from: data).connections
        let ids = Set(accounts.compactMap { UUID(uuidString: $0.connectionId) })
        guard links.count == accounts.count, Set(links.map(\.connection_id)) == ids else {
            throw URLError(.badServerResponse)
        }
        var output = [String:String]()
        for row in links {
            guard let link = accounts.first(where: { UUID(uuidString: $0.connectionId) == row.connection_id }),
                  link.ownershipType == row.scope, link.isActive else { throw URLError(.badServerResponse) }
            var lines = [row.state.replacingOccurrences(of: "_", with: " ").capitalized]
            for peer in row.same_key { lines.append("Same API key as …\(peer.uuidString.suffix(8))") }
            for peer in row.same_account { lines.append("Same Kraken account as …\(peer.uuidString.suffix(8))") }
            if let rights = row.permissions {
                lines.append("Key permissions · balances \(rights.balances_readable ? "yes" : "no") · place \(rights.trading_modification_permitted ? "yes" : "no") · cancel \(rights.cancel_permitted ? "yes" : "no")")
            }
            if row.independent, row.same_key.isEmpty, row.same_account.isEmpty, let live = row.live_balance {
                lines.append("Distinct account · Kraken read \(live.observed_at)")
                for asset in live.assets {
                    lines.append("\(asset.asset) · available \(asset.available) · reserved \(asset.reserved)")
                }
            } else {
                lines.append("Separate capital unverified. Do not count this balance.")
            }
            output[link.id] = lines.joined(separator: "\n")
        }
        return output
    }
}

extension BrokerAccountResponse {
    var isRobinhoodCrypto: Bool {
        broker.lowercased() == "robinhood" && sourceMode?.lowercased() != "manual" &&
            !(sourceMode == nil && lastManualUpdateAt != nil)
    }
    func robinhoodItem(_ truth: RHTruth) -> RHAccountTruth? {
        guard isRobinhoodCrypto, let connection = UUID(uuidString: brokerConnectionId ?? ""),
              canonicalAccountId.map({ UUID(uuidString: $0) == id }) ?? true else { return nil }
        return truth.selected(owner: userId, connectionID: connection, accountID: id, native: accountId)
    }
}

extension APIService {
    @MainActor func robinhoodTruth(_ account: BrokerAccountResponse, token: String,
                                   generation: UInt64, refresh: Bool) async throws -> RHTruth {
        guard account.isRobinhoodCrypto, account.isActive,
              APIRefreshKey.ownerScope(accessToken: account.userId) == APIRefreshKey.ownerScope(accessToken: token),
              let cid = UUID(uuidString: account.brokerConnectionId ?? "") else { throw RHReadFailure.binding }
        let route = "/crypto-brokers/robinhood/connections/\(cid.uuidString.lowercased())/"
        let data = try await sendRequest(path: route + (refresh ? "refresh" : "truth"),
            method: refresh ? "POST" : "GET", accessToken: token, label: "Robinhood Crypto account",
            timeoutInterval: 40, expectedAuthGeneration: generation)
        try Task.checkCancellation()
        guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { throw CancellationError() }
        let truth = try JSONDecoder().decode(RHTruth.self, from: data)
        guard let item = account.robinhoodItem(truth) else { throw RHReadFailure.binding }
        if refresh && !item.current(truth.connection, now: Date()) { throw RHReadFailure.stale }
        return truth
    }
}
