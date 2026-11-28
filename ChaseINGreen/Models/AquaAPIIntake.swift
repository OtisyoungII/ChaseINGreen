import Foundation

/// Sanitized server status only. Credentials are never part of this model.
struct AquaAPIIntake: Decodable, Identifiable {
    var id: UUID { intake_id }
    struct Capabilities: Decodable {
        let read_resources: [String]?
        let last_provider_validation: String?
        let account_access_right: String?
        let last_completed_stage: String?
    }
    let capabilities: Capabilities
    let intake_id: UUID
    let state: String
    let failure: String?
    let native_account_id: String?
    let canonical_account_id: UUID?
    let pending_until: String?
    let updated_at: String
    let credential_retained: Bool
    let observation_active: Bool
    let trade_authorized: Bool

    var canNameAccount: Bool {
        state == "BOUND" && canonical_account_id != nil && !(native_account_id ?? "").isEmpty
    }

    var canValidate: Bool {
        state == "BOUND" || credential_retained && ["RECEIVED", "PROVIDER_UNAVAILABLE", "UNKNOWN_FAILURE", "PERSISTENCE_FAILED", "RECOVERY_REQUIRED"].contains(state)
    }
    var explanation: String {
        switch state {
        case "RECEIVED": return "Encrypted key saved. Provider validation has not started."
        case "VALIDATING": return "Validation admitted. Refresh status; do not submit another key."
        case "BOUND": return "Exact account and required reads verified. Observation activation is a separate step."
        case "RECOVERY_REQUIRED": return "Validation was interrupted. The encrypted key is retained until its retention deadline. Validate again only when ready."
        case "EXPIRED": return "Pending retention expired. The pending encrypted key was removed."
        case "DISCONNECTED": return "This intake is disconnected. Historical evidence is preserved."
        default: return "Validation did not complete. See the safe failure category."
        }
    }
}

/// A nickname is presentation only; canonical UUID/native identity remain separate.
enum AccountAliasPresentation {
    static func saved(_ alias: String?) -> String? {
        guard let value = alias?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }
    static func draft(_ alias: String?) -> String { saved(alias) ?? "" }
    static func title(alias: String?, providerName: String?) -> String {
        saved(alias) ?? saved(providerName) ?? "Account"
    }
    static func valid(_ draft: String) -> Bool {
        guard let value = saved(draft), value.count <= 80 else { return false }
        return !value.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
    }
    static func preview(_ draft: String, nativeID: String?) -> String {
        let name = saved(draft) ?? "Your account name"
        return "\(name) · Aqua Funding · …\((nativeID ?? "").suffix(4))"
    }
}

/// Presentation capability only; authorization remains server-enforced.
enum AccountNamingCapability {
    static func supports(_ data: Data) -> Bool {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let paths = root["paths"] as? [String: Any],
              let endpoint = paths["/broker-accounts/{account_id}/display-name"] as? [String: Any],
              endpoint["patch"] is [String: Any] else { return false }
        return true
    }
}
