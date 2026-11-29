import XCTest
@testable import ChaseINGreenAuthorization

final class ManualPositionManagementTests: XCTestCase {
    func testOnlyNonBannedAdmin() {
        for role in ["free", "gold", "secret", "admin"] {
            for banned in [true, false] {
                let profile = SessionCapabilityProfile(plan: role, isGold: role == "gold", isSecret: role == "secret", isAdmin: role == "admin", isBanned: banned)
                XCTAssertEqual(ManualPositionManagementPolicy.permits(profile), role == "admin" && !banned)
            }
        }
        XCTAssertFalse(ManualPositionManagementPolicy.permits(nil))
    }
    func testAccountConnectionAndSessionIsolation() {
        let account = UUID(), connection = UUID()
        XCTAssertTrue(ManualPositionManagementPolicy.accepts(account: account, connection: connection, responseAccount: account.uuidString, responseConnection: connection.uuidString, generation: 1, currentGeneration: 1))
        XCTAssertFalse(ManualPositionManagementPolicy.accepts(account: account, connection: connection, responseAccount: UUID().uuidString, responseConnection: connection.uuidString, generation: 1, currentGeneration: 1))
        XCTAssertFalse(ManualPositionManagementPolicy.accepts(account: account, connection: connection, responseAccount: account.uuidString, responseConnection: UUID().uuidString, generation: 1, currentGeneration: 1))
        XCTAssertFalse(ManualPositionManagementPolicy.accepts(account: account, connection: connection, responseAccount: account.uuidString, responseConnection: connection.uuidString, generation: 1, currentGeneration: 2))
    }
    func testNoExposureOrTrailingActionInEmergencySubset() {
        XCTAssertEqual(ManualManagementAction.allCases.count, 6)
        XCTAssertNil(ManualManagementAction(rawValue: "OPEN"))
        XCTAssertNil(ManualManagementAction(rawValue: "TRAILING_STOP"))
        XCTAssertEqual(ManualManagementAction.allCases.map(\.label).count, 6)
    }
    func testExactNumbersDecodeStringsAndNumbers() throws {
        let numbers = try JSONDecoder().decode([ManagementNumber].self, from: Data("[\"0.00000123\",0.1]".utf8))
        XCTAssertEqual(numbers.map(\.text), ["0.00000123", "0.1"])
    }
    func testSameInstrumentPositionsKeepDistinctNativeTargets() {
        let account = UUID(), connection = UUID()
        let prefix = "match_trader:\(connection.uuidString.lowercased()):\(account.uuidString.lowercased()):"
        XCTAssertEqual(ManualPositionManagementPolicy.nativePositionID(externalID: prefix + "BTC-1", account: account, connection: connection), "BTC-1")
        XCTAssertEqual(ManualPositionManagementPolicy.nativePositionID(externalID: prefix + "BTC-2", account: account, connection: connection), "BTC-2")
        XCTAssertNil(ManualPositionManagementPolicy.nativePositionID(externalID: prefix + "BTC-1", account: UUID(), connection: connection))
        XCTAssertNil(ManualPositionManagementPolicy.nativePositionID(externalID: prefix + "BTC-1", account: account, connection: UUID()))
        XCTAssertNil(ManualPositionManagementPolicy.nativePositionID(externalID: "BTCUSD", account: account, connection: connection))
        XCTAssertNil(ManualPositionManagementPolicy.nativePositionID(externalID: prefix, account: account, connection: connection))
    }

    func testSizedTicketRetainsExactScopeAndDoesNotGrantExecution() throws {
        let account = UUID(), connection = UUID()
        let payload: [String: Any] = ["quantity":"0.02", "mode":"DOLLAR_RISK", "modeled_loss":"2.50", "required_margin":"10",
            "account_id":account.uuidString, "connection_id":connection.uuidString, "execution_authorized":false,
            "ticket":["native_account_id":"synthetic-account", "symbol":"BTCUSD", "side":"BUY", "quantity":"0.02",
                "order_type":"MARKET", "bid":"100", "ask":"101", "spread":"1", "entry_basis":"101", "stop_distance":"2",
                "observed_at":"2026-11-29T19:00:00Z", "evidence_hash":"fixture", "state":"PREVIEW_ONLY", "can_submit":false, "blockers":[]]]
        let decoded = try JSONDecoder().decode(OfficialManualSizeCalculation.self, from: JSONSerialization.data(withJSONObject: payload))
        XCTAssertEqual(decoded.account_id, account)
        XCTAssertEqual(decoded.connection_id, connection)
        XCTAssertEqual(decoded.quantity, decoded.ticket.quantity)
        XCTAssertFalse(decoded.execution_authorized)
        XCTAssertFalse(decoded.ticket.can_submit)
    }

}
