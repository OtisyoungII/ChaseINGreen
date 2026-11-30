import XCTest
@testable import ChaseINGreenAuthorization

final class ManualProtectionBatchTests: XCTestCase {
    func testExactAccountOperationAndTargetsRequired() throws {
        let account = UUID(), connection = UUID()
        var child: [String: Any] = ["intent_id":"fixture-intent", "evidence_hash":"fixture-hash",
            "account_id":account.uuidString,"connection_id":connection.uuidString,"native_account_id":"fixture-account",
            "action":"AMEND_PROTECTION","target_id":"P1","before":["id":"P1","symbol":"BTCUSD","side":"BUY","volume":"0.1"],
            "changes":["slPrice":"100","tpPrice":"120"],"expires_at":"fixture-time","observed_at":"fixture-time",
            "state":"previewed","verified":false]
        func decode(_ row: [String: Any], action: String = "AMEND_PROTECTION") throws -> ManualBatchClose {
            let payload: [String:Any] = ["batch_id":"fixture-batch","evidence_hash":"fixture-hash",
                "account_id":account.uuidString,"connection_id":connection.uuidString,"native_account_id":"fixture-account",
                "symbol":"BTCUSD","expires_at":"fixture-time","state":"PREVIEWED","action":action,
                "children":[row],"verified":false]
            return try JSONDecoder().decode(ManualBatchClose.self,from:JSONSerialization.data(withJSONObject:payload))
        }
        let valid = try decode(child)
        XCTAssertTrue(valid.matches(account:account,connection:connection,targets:["P1"],expectedAction:"AMEND_PROTECTION"))
        XCTAssertFalse(valid.isClosure)
        XCTAssertFalse(valid.matches(account:account,connection:connection,expectedAction:"CLOSE_POSITION"))
        XCTAssertFalse(valid.matches(account:UUID(),connection:connection))
        child["native_account_id"] = "different-account"
        XCTAssertFalse(try decode(child).matches(account:account,connection:connection))
        child["native_account_id"] = "fixture-account"
        child["target_id"] = "P2"
        XCTAssertFalse(try decode(child).matches(account:account,connection:connection))
        child["target_id"] = "P1"
        XCTAssertFalse(try decode(child,action:"CLOSE_POSITION").matches(account:account,connection:connection))
    }
}
