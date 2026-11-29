import Foundation

struct ManualAuthorizationStatus: Decodable {
    let account_id, connection_id, native_account_id, state: String
    let management_enabled, entry_enabled: Bool
    let actions: [String]
    let expires_at: String?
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
        let permission_basis: String
        let provider_mutation_verified: Bool
        let confirmation_expires_at: String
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
    }
    func matches(_ preview: ManualAuthorizationPreview) -> Bool {
        UUID(uuidString: grant.account_id) == UUID(uuidString: preview.proposal.account_id)
            && UUID(uuidString: grant.connection_id) == UUID(uuidString: preview.proposal.connection_id)
            && grant.authorization_id == preview.id && grant.state == "APPROVED"
            && grant.actions == preview.proposal.actions && grant.symbols == preview.proposal.symbols
            && grant.target_ids == preview.proposal.target_ids && !execution_activated && exact_action_confirmation_required
    }
}
