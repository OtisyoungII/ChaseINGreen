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

/// Quantity preference only; the shared server engine applies instrument steps and risk.
enum CopyTicketQuantity {
    static func requested(master: String, value: String, proportional: Bool) -> String? {
        guard value.range(of: "^[0-9]+(?:\\.[0-9]+)?$", options: .regularExpression) != nil,
              let amount = Decimal(string: value, locale: Locale(identifier: "en_US_POSIX")), !amount.isNaN, amount > 0 else { return nil }
        if !proportional { return NSDecimalNumber(decimal: amount).stringValue }
        guard master.range(of: "^[0-9]+(?:\\.[0-9]+)?$", options: .regularExpression) != nil,
              let quantity = Decimal(string: master, locale: Locale(identifier: "en_US_POSIX")), !quantity.isNaN, quantity > 0 else { return nil }
        let result = quantity * amount
        guard !result.isNaN, result > 0 else { return nil }
        return NSDecimalNumber(decimal: result).stringValue
    }
}
