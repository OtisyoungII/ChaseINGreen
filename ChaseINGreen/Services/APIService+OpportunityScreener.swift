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
        return try MarketScan.decode(data)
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
        let path = "/opportunity-screener/market/account?account_id=\(account.uuidString)&connection_id=\(connection.uuidString)"
        let data = try await sendRequest(path: path, method: "GET", accessToken: token,
                                         label: "discoverAccount", expectedAuthGeneration: session)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(DiscoverAccountRead.self, from: data)
    }
}
