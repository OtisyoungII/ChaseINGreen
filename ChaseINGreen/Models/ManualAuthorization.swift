import Foundation

struct ManualAuthorizationStatus: Decodable {
    let account_id, connection_id, native_account_id, state: String
    let management_enabled, entry_enabled: Bool
    let actions: [String]
    let expires_at: String?
    let scope_type: String?
    let symbols, target_ids: [String]?
    func permits(account: UUID, connection: UUID, action: String, target: String, symbol: String, now: Date = Date()) -> Bool {
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard UUID(uuidString: account_id) == account, UUID(uuidString: connection_id) == connection,
              state == "APPROVED", ManualPositionManagementPolicy.authorized(action: action, grants: actions), let expiry = expires_at,
              let date = formatter.date(from: expiry) ?? ISO8601DateFormatter().date(from: expiry), date > now else { return false }
        if scope_type == "ACCOUNT" { return true }
        return symbols?.contains(symbol) == true && target_ids?.contains(target) == true
    }
}

struct ManualAuthorizationPreview: Decodable, Identifiable {
    let authorization_id, evidence_hash: String
    let execution_activated: Bool
    let proposal: Scope
    var id: String { authorization_id }
    struct Scope: Decodable {
        let account_id, connection_id, native_account_id: String
        let actions, symbols, target_ids: [String]
        let duration_minutes: Int
        let scope_type: String?
        let permission_basis: String
        let provider_mutation_verified: Bool
        let confirmation_expires_at: String
    }
    static let accountActions = ["ADD_EXPOSURE", "AMEND_PENDING", "BREAK_EVEN", "CANCEL_PENDING", "CLOSE_POSITION", "ENTRY", "PARTIAL_CLOSE", "STOP_LOSS", "TAKE_PROFIT"]
    func matchesAccount(account: UUID, connection: UUID, actions: [String] = Self.accountActions) -> Bool {
        UUID(uuidString: proposal.account_id) == account && UUID(uuidString: proposal.connection_id) == connection
            && proposal.scope_type == "ACCOUNT" && proposal.target_ids.isEmpty && proposal.symbols.isEmpty
            && proposal.actions == actions.sorted() && Set(actions).isSubset(of: Set(Self.accountActions)) && !actions.isEmpty && !execution_activated
            && proposal.permission_basis == "OWNER_REPORTED_API_ACCESS" && !proposal.provider_mutation_verified
    }
    func matches(account: UUID, connection: UUID, target: String, symbol: String, action: String) -> Bool {
        UUID(uuidString: proposal.account_id) == account && UUID(uuidString: proposal.connection_id) == connection
            && proposal.target_ids == [target] && proposal.symbols == [symbol] && proposal.actions == [action]
            && proposal.duration_minutes == 15 && !execution_activated
            && proposal.permission_basis == "OWNER_REPORTED_API_ACCESS" && !proposal.provider_mutation_verified
    }
}

struct ManualAuthorizationResult: Decodable {
    let execution_activated, exact_action_confirmation_required: Bool
    let grant: Grant
    struct Grant: Decodable {
        let account_id, connection_id, authorization_id, state, expires_at: String
        let actions, symbols, target_ids: [String]
        let scope_type: String?
    }
    func matches(_ preview: ManualAuthorizationPreview) -> Bool {
        UUID(uuidString: grant.account_id) == UUID(uuidString: preview.proposal.account_id)
            && UUID(uuidString: grant.connection_id) == UUID(uuidString: preview.proposal.connection_id)
            && grant.authorization_id == preview.id && grant.state == "APPROVED"
            && grant.actions == preview.proposal.actions && grant.symbols == preview.proposal.symbols
            && grant.target_ids == preview.proposal.target_ids && grant.scope_type == preview.proposal.scope_type && !execution_activated && exact_action_confirmation_required
    }
}
