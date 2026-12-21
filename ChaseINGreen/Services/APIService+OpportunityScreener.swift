import Foundation

extension APIService {
    func fetchOpportunityScreener(accessToken: String) async throws -> ScreenerResponse {
        let data = try await sendRequest(path: "/opportunity-screener", method: "GET",
            accessToken: accessToken, label: "fetchOpportunityScreener")
        return try ScreenerResponse.decode(data)
    }
}

extension APIService {
    func marketDiscovery(token: String, session: UInt64) async throws -> MarketScan {
        let data = try await sendRequest(path: "/opportunity-screener/market?venues=true", method: "GET",
            accessToken: token, label: "marketDiscovery", expectedAuthGeneration: session)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let batch = try decoder.decode(MarketScan.self, from: data)
        let now = Date()
        let stamps = [batch.krakenCatalog?.receivedAt, batch.venueCatalog?.receivedAt]
            + (batch.venueObservations ?? []).map { Optional($0.observed) }
        // Wait once for a small lead; never rewrite a provider timestamp or TTL.
        if let wait = stamps.compactMap({ DiscoverReceiptClock.wait(for: $0, at: now) }).max(), wait > 0 {
            try await Task.sleep(for: .seconds(wait))
        }
        try Task.checkCancellation()
        guard batch.valid else { throw URLError(.cannotParseResponse) }
        return batch
    }

    func marketContext(_ symbol: String, token: String, session: UInt64) async throws -> MarketContextRead {
        guard symbol.range(of: "^[A-Z.-]{1,12}$", options: .regularExpression) != nil else {
            throw URLError(.badURL)
        }
        let data = try await sendRequest(path: "/opportunity-screener/market/context?symbol=" + symbol,
            method: "GET", accessToken: token, label: "marketContext", expectedAuthGeneration: session)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(MarketContextRead.self, from: data)
    }
}

extension APIService {
    func discoverAccount(_ account: UUID, connection: UUID, token: String, session: UInt64) async throws -> DiscoverAccountRead {
        try await scopedMarket(DiscoverAccountRead.self, account: account, connection: connection, token: token, session: session)
    }

    func scopedMarket<T: Decodable>(_ type: T.Type, account: UUID, connection: UUID, token: String, session: UInt64) async throws -> T {
        let path = "/opportunity-screener/market/account?account_id=\(account.uuidString)&connection_id=\(connection.uuidString)"
        let data = try await sendRequest(path: path, method: "GET", accessToken: token,
                                         label: "discoverAccount", expectedAuthGeneration: session)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(type, from: data)
    }
}
