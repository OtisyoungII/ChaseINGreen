import Foundation

/// Sanitized server status only. Credentials are never part of this model.
struct AquaAPIIntake: Decodable, Identifiable {
    var id: UUID { intake_id }
    struct Capabilities: Decodable {
        let read_resources: [String]?
        struct Diagnostic: Decodable {
            let timestamp: String?
            let http_status: Int?
            let resource: String?
            let stage: String?
        }
        let validation_diagnostic: Diagnostic?
        let last_validation_at: String?
        let last_validation_state: String?
        let verified_at: String?
        let retry_after_at: String?
        let recovery_consumed: Bool?
        let replacement_failed: Bool?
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
    let connection_id: UUID?
    let pending_until: String?
    let updated_at: String
    let credential_retained: Bool
    let observation_active: Bool
    let trade_authorized: Bool

    var canNameAccount: Bool {
        state == "BOUND" && canonical_account_id != nil && !(native_account_id ?? "").isEmpty
    }

    var canResetRegistration: Bool {
        canonical_account_id == nil && connection_id == nil && native_account_id == nil &&
        !["BOUND", "DISCONNECTED", "VALIDATING", "REVOKED"].contains(state)
    }
    var needsFreshIntake: Bool {
        guard canResetRegistration, capabilities.last_validation_state != "VALIDATING" else { return false }
        if state == "EXPIRED" { return true }
        return !credential_retained && ["RECEIVED", "PROVIDER_AUTH_FAILED", "PERMISSION_FAILED",
            "PROVIDER_UNAVAILABLE", "UNKNOWN_FAILURE", "PERSISTENCE_FAILED", "RECOVERY_REQUIRED"].contains(state)
    }
    var canValidate: Bool {
        state == "BOUND" || credential_retained && ["RECEIVED", "PROVIDER_UNAVAILABLE", "UNKNOWN_FAILURE", "PERSISTENCE_FAILED", "RECOVERY_REQUIRED"].contains(state)
    }
    var canRetry: Bool {
        if needsFreshIntake { return true }
        return capabilities.last_validation_state != "VALIDATING" &&
        (state == "BOUND" || capabilities.recovery_consumed != true) &&
        (canValidate || (credential_retained && ["PROVIDER_AUTH_FAILED", "PERMISSION_FAILED"].contains(state)))
    }
    static func failedStatus(_ message: String) -> Bool {
        message.range(of: #"(?i)\b(?:http\s*:?\s*|status code\s+)[45][0-9]{2}\b|not confirmed|not applicable|failed|rejected|unavailable"#,
                      options: .regularExpression) != nil
    }
    var lastAttempt: String? {
        capabilities.last_validation_at ?? capabilities.validation_diagnostic?.timestamp ?? lastSuccess
    }
    var retryBlocked: Bool {
        guard let raw = capabilities.retry_after_at else { return false }
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = parser.date(from: raw) ?? ISO8601DateFormatter().date(from: raw) else { return true }
        return date > Date()
    }
    var lastSuccess: String? { capabilities.last_provider_validation ?? capabilities.verified_at }
    var verified: Bool { state == "BOUND" && capabilities.last_validation_state == "VALID" }
    var verificationMessage: String {
        if needsFreshIntake { return "Retry Connection lets you re-enter your existing Trader API key for a fresh registration." }
        if capabilities.replacement_failed == true && credential_retained {
            return "Replacement not verified. Original encrypted key retained."
        }
        switch capabilities.last_validation_state ?? failure ?? state {
        case "VALIDATING": return "Checking saved connection…"
        case "VALIDATION_INTERRUPTED": return "Interrupted. Refresh before retrying."
        case "VALID": return state == "BOUND" ? "Read access verified" : "Refresh connection status"
        case "BEARER_INVALID_TOKEN": return "Match-Trader rejected this token. Reset registration to start again."
        case "BEARER_INVALID_REQUEST": return "Match-Trader rejected the authentication request."
        case "BEARER_INSUFFICIENT_SCOPE": return "Match-Trader reported insufficient permissions."
        case "PROVIDER_AUTH_FAILED", "UNAUTHORIZED":
            guard let diagnostic = capabilities.validation_diagnostic,
                  diagnostic.stage == "PROVIDER_READ", diagnostic.http_status == 401 else {
                return "Saved authentication failure. Current provider response unverified."
            }
            if diagnostic.resource == "account", state != "BOUND", credential_retained {
                return "Match-Trader returned HTTP 401 before account discovery. Check API Access for this account in Match-Trader. Retry Connection uses the saved key. No account number is required."
            }
            return "Last recorded provider read returned HTTP 401. Current access unverified."
        case "FORBIDDEN", "PERMISSION_FAILED": return "The provider denied read access. Check permissions."
        case "PROVIDER_RATE_LIMITED", "RATE_LIMITED", "LOCAL_ADMISSION_DENIED": return "Request limit reached. Wait before retrying."
        case "NETWORK_ERROR", "TIMEOUT": return "Network interrupted or timed out. Retry when connected."
        case "PROVIDER_SERVER_ERROR", "PROVIDER_UNAVAILABLE": return "Provider unavailable. Retry later."
        case "CREDENTIAL_EXPIRED", "EXPIRED": return "The credential or its retention window expired."
        case "INVALID_FORMAT": return "Invalid API key format."
        case "IDENTITY_FAILED", "IDENTITY_MISMATCH": return "Account identity could not be verified. No connection was replaced."
        case "BOUND": return "Saved binding. Current read access unverified."
        default: return state == "BOUND" ? "Read verification failed" : explanation
        }
    }
    var explanation: String {
        switch state {
        case "RECEIVED": return "Encrypted key saved. Provider validation has not started."
        case "VALIDATING": return "Validation admitted. Refresh status; do not submit another key."
        case "BOUND": return "Saved account binding. Observation activation is a separate step."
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

extension AquaAPIIntake {
    enum Receipt: Equatable {
        case absent, conflict, saved, bound, inactive
    }
    static func receipt(_ id: UUID, rows: [Self]) -> Receipt {
        let matches = rows.filter { $0.id == id }
        guard let row = matches.first else { return .absent }
        guard matches.count == 1 else { return .conflict }
        if row.state == "BOUND" { return row.canNameAccount ? .bound : .conflict }
        if ["DISCONNECTED", "EXPIRED", "REVOKED"].contains(row.state) { return .inactive }
        return row.credential_retained ? .saved : .inactive
    }
}
