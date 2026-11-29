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

}
