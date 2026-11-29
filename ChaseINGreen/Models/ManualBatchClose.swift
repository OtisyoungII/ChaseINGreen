import Foundation

struct ManualBatchClose: Decodable, Identifiable {
    var id: String { batch_id }
    let batch_id, evidence_hash, account_id, connection_id, native_account_id, symbol, expires_at, state: String
    let children: [ManualManagementPreview]
    let verified: Bool

    func matches(account: UUID, connection: UUID, targets: Set<String>? = nil) -> Bool {
        UUID(uuidString: account_id) == account && UUID(uuidString: connection_id) == connection
            && !children.isEmpty && children.count <= 10
            && Set(children.map(\.target_id)).count == children.count
            && children.allSatisfy { UUID(uuidString: $0.account_id) == account && UUID(uuidString: $0.connection_id) == connection && $0.before.symbol == symbol && $0.action == "CLOSE_POSITION" }
            && (targets == nil || Set(children.map(\.target_id)) == targets)
    }
}
