import Foundation

extension APIService {
    func fetchOpportunityScreener(accessToken: String) async throws -> ScreenerResponse {
        let permitted = await MainActor.run {
            DiscoveryAccessPolicy.permits(AuthSessionCoordinator.shared.capabilityProfile)
        }
        guard permitted else {
            throw NSError(domain: "APIService", code: 403,
                userInfo: [NSLocalizedDescriptionKey: "Gold access required for Discovery."])
        }
        let data = try await sendRequest(path: "/opportunity-screener", method: "GET",
            accessToken: accessToken, label: "fetchOpportunityScreener")
        return try ScreenerResponse.decode(data)
    }
}
