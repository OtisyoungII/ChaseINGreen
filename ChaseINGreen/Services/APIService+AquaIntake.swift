import Foundation

enum AquaActionFailure: Error { case sessionCheck(Int?), invalidReceipt }

extension APIService {
    private func aquaIntakeSession() async throws -> String {
        // Each authenticated endpoint enforces Broker Room access and account ownership.
        try await AuthSessionCoordinator.shared.validAccessToken()
    }
    func aquaIntakes() async throws -> [AquaAPIIntake] {
        struct Envelope: Decodable { let intakes: [AquaAPIIntake] }
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        let token = try await aquaIntakeSession()
        let data = try await sendRequest(path: "/match-trader/readonly/intakes", method: "GET", accessToken: token,
            label: "aquaIntakeStatus", allowsAuthRefresh: false, expectedAuthGeneration: generation)
        return try JSONDecoder().decode(Envelope.self, from: data).intakes
    }
    func saveAquaAPIKey(_ key: String, intakeID: UUID, reconnectFrom: UUID? = nil) async throws -> AquaAPIIntake {
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        let token = try await aquaIntakeSession()
        var fields = ["intake_id": intakeID.uuidString, "token": key]
        if let reconnectFrom { fields["reconnect_from"] = reconnectFrom.uuidString }
        let body = try JSONEncoder().encode(fields)
        let data = try await sendRequest(path: "/match-trader/readonly/connect", method: "POST", accessToken: token,
            body: body, label: "aquaSecureIntake", allowsAuthRefresh: false, expectedAuthGeneration: generation)
        return try JSONDecoder().decode(AquaAPIIntake.self, from: data)
    }
    func aquaIntakeAction(_ id: UUID, disconnect: Bool, initial: Bool = false, resetOnly: Bool = false) async throws -> AquaAPIIntake {
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        let token: String
        do { token = try await aquaIntakeSession() }
        catch {
            let failure = error as NSError
            throw AquaActionFailure.sessionCheck(failure.domain == "APIService" ? failure.code : nil)
        }
        let action = disconnect ? (resetOnly ? "disconnect?reset_only=true" : "disconnect") : (initial ? "validate" : "validate?retry=true")
        let data = try await sendRequest(path: "/match-trader/readonly/intakes/\(id.uuidString)/\(action)",
            method: "POST", accessToken: token, label: "aquaIntakeAction", timeoutInterval: 90, allowsAuthRefresh: false, expectedAuthGeneration: generation)
        guard let receipt = try? JSONDecoder().decode(AquaAPIIntake.self, from: data),
              receipt.id == id, !disconnect || receipt.state == "DISCONNECTED" || (resetOnly && receipt.state == "EXPIRED") else { throw AquaActionFailure.invalidReceipt }
        return receipt
    }
}
