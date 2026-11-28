import Foundation

extension APIService {
    func accountNamingAvailable(accessToken: String) async -> Bool {
        guard let data = try? await sendRequest(path: "/openapi.json", method: "GET",
            accessToken: accessToken, label: "accountNamingCapability", timeoutInterval: 10) else { return false }
        return AccountNamingCapability.supports(data)
    }

    func renameBrokerAccount(accountId: UUID, displayName: String, accessToken: String) async throws -> BrokerAccountResponse {
        guard await accountNamingAvailable(accessToken: accessToken) else {
            throw NSError(domain: "AccountNaming", code: 501, userInfo: [NSLocalizedDescriptionKey: "Account naming is not available on this server. Your connection is unchanged."])
        }
        let body = try JSONEncoder().encode(["display_name": displayName])
        let data = try await sendRequest(path: "/broker-accounts/\(accountId.uuidString)/display-name",
                                        method: "PATCH", accessToken: accessToken, body: body,
                                        label: "renameBrokerAccount")
        return try JSONDecoder().decode(BrokerAccountResponse.self, from: data)
    }
}
