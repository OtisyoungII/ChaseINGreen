import Foundation

struct ManualBatchClose: Decodable, Identifiable {
    var id: String { batch_id }
    let batch_id, evidence_hash, account_id, connection_id, native_account_id, symbol, expires_at, state: String
    let children: [ManualManagementPreview]
    let verified: Bool
    let action: String?
    var operation: String { action ?? "CLOSE_POSITION" }
    var isClosure: Bool { operation == "CLOSE_POSITION" }

    func matches(account: UUID, connection: UUID, targets: Set<String>? = nil, expectedAction: String? = nil) -> Bool {
        UUID(uuidString: account_id) == account && UUID(uuidString: connection_id) == connection
            && !children.isEmpty && children.count <= 10
            && Set(children.map(\.target_id)).count == children.count
            && ["CLOSE_POSITION","STOP_LOSS","TAKE_PROFIT","AMEND_PROTECTION","BREAK_EVEN"].contains(operation)
            && children.allSatisfy { UUID(uuidString: $0.account_id) == account && UUID(uuidString: $0.connection_id) == connection && $0.native_account_id == native_account_id && $0.before.id == $0.target_id && $0.before.symbol == symbol && $0.action == operation }
            && (expectedAction == nil || expectedAction == operation)
            && (targets == nil || Set(children.map(\.target_id)) == targets)
    }
}
