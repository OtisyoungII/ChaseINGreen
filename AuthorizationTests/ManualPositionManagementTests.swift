import XCTest
@testable import ChaseINGreenAuthorization

final class ManualPositionManagementTests: XCTestCase {
    func testManualTicketUsesBrokerRoomAccess() {
        for role in ["free", "gold", "secret", "admin"] {
            for banned in [true, false] {
                let profile = SessionCapabilityProfile(plan: role, isGold: role == "gold", isSecret: role == "secret", isAdmin: role == "admin", isBanned: banned)
                XCTAssertEqual(ManualPositionManagementPolicy.permits(profile), role != "free" && !banned)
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
        XCTAssertEqual(Set(ManualManagementAction.allCases.map(\.rawValue)), ["AMEND_PROTECTION", "STOP_LOSS", "TAKE_PROFIT", "BREAK_EVEN", "PARTIAL_CLOSE", "CLOSE_POSITION", "CANCEL_PENDING"])
        XCTAssertNil(ManualManagementAction(rawValue: "OPEN"))
        XCTAssertNil(ManualManagementAction(rawValue: "TRAILING_STOP"))
        XCTAssertEqual(Set(ManualManagementAction.allCases.map(\.label)).count, 7)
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

    func testInactiveCopyDraftNeverAdoptsMissingOrDuplicateAccounts() throws {
        let master = UUID(), follower = UUID()
        let draft = InactiveCopyDraft(master: master, followers: [follower], mode: "DIRECT", quantity: "0.01", savedAt: Date())
        let restored = try JSONDecoder().decode(InactiveCopyDraft.self, from: JSONEncoder().encode(draft))
        XCTAssertTrue(restored.isEligible(roster: [master, follower]))
        XCTAssertFalse(restored.matchesConnections([master.uuidString: UUID().uuidString]))
        let scoped = InactiveCopyDraft(master: master, followers: [follower], mode: "DIRECT", quantity: "0.01", savedAt: Date(), connections: [master.uuidString:"connection-a", follower.uuidString:"connection-b"])
        XCTAssertTrue(scoped.matchesConnections(scoped.connections))
        XCTAssertFalse(scoped.matchesConnections([master.uuidString:"replacement", follower.uuidString:"connection-b"]))
        XCTAssertFalse(restored.isEligible(roster: [master]))
        XCTAssertFalse(InactiveCopyDraft(master: master, followers: [master], mode: "DIRECT", quantity: "0.01", savedAt: Date()).isEligible(roster: [master]))
        XCTAssertFalse(InactiveCopyDraft(master: master, followers: [follower, follower], mode: "DIRECT", quantity: "0.01", savedAt: Date()).isEligible(roster: [master, follower]))
    }
    func testReconnectRevisionInvalidatesSavedCopyDraftEvenWithSameConnection() throws {
        let master = UUID(), follower = UUID(), connection = UUID().uuidString
        let first = try XCTUnwrap(InactiveCopyDraft.connectionFingerprint(connection: connection, revision: 1))
        let renewed = try XCTUnwrap(InactiveCopyDraft.connectionFingerprint(connection: connection, revision: 2))
        let draft = InactiveCopyDraft(master: master, followers: [follower], mode: "DIRECT", quantity: "0.01", savedAt: Date(),
            connections: [master.uuidString: first, follower.uuidString: first])
        XCTAssertTrue(draft.matchesConnections([master.uuidString: first, follower.uuidString: first]))
        XCTAssertFalse(draft.matchesConnections([master.uuidString: first, follower.uuidString: renewed]))
        XCTAssertNil(InactiveCopyDraft.connectionFingerprint(connection: connection, revision: nil))
    }

    func testCopyVerificationRejectsStaleFutureAndInvalidReceipts() {
        let now = Date(timeIntervalSince1970: 1000), formatter = ISO8601DateFormatter()
        XCTAssertTrue(CopyReadVerificationPolicy.isFresh(formatter.string(from: now.addingTimeInterval(-1)), now: now))
        XCTAssertFalse(CopyReadVerificationPolicy.isFresh(formatter.string(from: now.addingTimeInterval(-20)), now: now))
        XCTAssertFalse(CopyReadVerificationPolicy.isFresh(formatter.string(from: now.addingTimeInterval(1)), now: now))
        XCTAssertFalse(CopyReadVerificationPolicy.isFresh("unknown", now: now))
    }

}
