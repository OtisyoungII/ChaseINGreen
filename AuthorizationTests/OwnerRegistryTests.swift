import XCTest
@testable import ChaseINGreenAuthorization

final class OwnerRegistryTests: XCTestCase {
    func testExactPairsAndRetainedOnly() throws {
        let one = UUID().uuidString, two = UUID().uuidString
        let first = UUID().uuidString, second = UUID().uuidString
        let body = """
        {"schema":"oes.owner.registry.v1","mode":"STOPPED","execution_authorized":false,
        "connections":[{"provider":"aqua","id":"\(one)","execution_authorized":false},
        {"provider":"match_trader","id":"\(two)","execution_authorized":false}],
        "accounts":[{"id":"\(first)","broker":"aqua","suffix":"840","connection_id":"\(one)","execution_authorized":false},
        {"id":"\(second)","broker":"aqua","suffix":"285","connection_id":"\(two)","execution_authorized":false}],
        "retained_evidence":null}
        """
        func read(_ json: String, _ a: OwnerRegistry.Account? = nil) throws -> OwnerRegistry {
            try OwnerRegistry.decode(Data(json.utf8), selected: a)
        }
        let inventory = try read(body)
        let a = inventory.accounts[0]
        XCTAssertFalse(inventory.accounts[1].execution_authorized)
        let detail = body.replacingOccurrences(of: "null", with: """
        {"source":"RETAINED_ONLY","account_id":"\(first)","connection_id":"\(one)",
         "stale":true,"positions":0,"balance":"12.30","equity":12.3}
        """)
        let evidence = try XCTUnwrap(read(detail, a).retained_evidence)
        XCTAssertEqual(evidence.stale, true)
        XCTAssertNil(evidence.provider_at)
        XCTAssertNil(evidence.pending_orders)
        XCTAssertEqual(evidence.positions, 0)
        XCTAssertEqual(evidence.balance?.text, "12.30")
        XCTAssertThrowsError(try read(detail))
        XCTAssertThrowsError(try read(detail, inventory.accounts[1]))
        XCTAssertThrowsError(try read(detail.replacingOccurrences(of: "RETAINED_ONLY", with: "LIVE"), a))
        for (from, to) in [(one,two), (first,second), ("STOPPED","RUNNING"), ("false","true"), ("v1","v2"), ("285","123456")] {
            XCTAssertThrowsError(try read(body.replacingOccurrences(of: from, with: to)))
        }
    }
}

extension OwnerRegistryTests {
    func testKrakenRequiresStoppedAndExactScope() throws {
        let pair = ["personal": [UUID(),UUID()], "business": [UUID(),UUID()]]
        func sample(_ allowed: Bool) throws -> Data {
            try JSONSerialization.data(withJSONObject: [
                "schema":"oes.kraken.review.v1", "bindings":pair.mapValues { $0.map(\.uuidString) },
                "mode":"STOPPED", "execution_authorized":allowed, "allocation":"0",
                "permissions":[[String](),[String]()],"received_at":"test", "same_key":true, "same_account":true, "markets":[:]
            ] as [String:Any])
        }
        XCTAssertTrue(try KrakenCapitalReview.checked(sample(false), expected:pair).same_account)
        XCTAssertThrowsError(try KrakenCapitalReview.checked(sample(true), expected:pair))
        XCTAssertThrowsError(try KrakenCapitalReview.checked(sample(false), expected:[:]))
    }
}

extension OwnerRegistryTests {
    func testBusinessConnectionsRequireIndependentSelection() throws {
        let scopes = ["personal","business","business"]
        let ids = scopes.map { _ in UUID().uuidString }
        let connections: [[String:Any]] = zip(ids,scopes).map { id,scope in
            ["id":id,"provider":"kraken","ownership":scope,"execution_authorized":false]
        }
        let accounts: [[String:Any]] = ids.map { id in
            ["id":UUID().uuidString,"connection_id":id,"broker":"kraken","execution_authorized":false]
        }
        let data = try JSONSerialization.data(withJSONObject:[
            "schema":"oes.owner.registry.v1","mode":"STOPPED","execution_authorized":false,
            "accounts":accounts,"connections":connections] as [String:Any])
        let pairs = try OwnerRegistry.decode(data,selected:nil).krakenPairs
        XCTAssertEqual(pairs.count,2)
        XCTAssertEqual(pairs[0]["personal"],pairs[1]["personal"])
        XCTAssertNotEqual(pairs[0]["business"],pairs[1]["business"])
    }
}

extension OwnerRegistryTests {
    func testFractionalInventoryDoesNotRequirePriceOrApproval() throws {
        let raw = """
        {"asset":"DUST","total":"0.0000000027","reserved":"0","pricing":"MISSING","permission":"UNKNOWN",
         "actions":{"HOLD":"Observe","ADD":"STOP","EXIT":"STOP","REDUCE":"STOP","PROTECT":"STOP"},
         "execution_authorized":false}
        """
        func decode(_ text: String) throws -> OwnerRegistry.HoldingRow {
            try JSONDecoder().decode(OwnerRegistry.HoldingRow.self, from: Data(text.utf8))
        }
        let row = try decode(raw)
        XCTAssertTrue(row.valid)
        XCTAssertEqual(row.total, "0.0000000027")
        XCTAssertNil(row.pnl)
        XCTAssertFalse(try decode(raw.replacingOccurrences(of: "false", with: "true")).valid)
    }
}
