import XCTest
@testable import ChaseINGreenAuthorization

final class RobinhoodEvidenceTests: XCTestCase {
    let cid = UUID(), aid = UUID()
    let stamp = "2026-12-21T14:00:00.123456"
    func truth(states: [String] = [], complete: Bool = true, power: Double? = nil,
               status: String = "CONNECTED", sync: String? = nil, quantities: [Double] = [],
               duplicate: Bool = false, quoteTime: String? = nil) throws -> RHTruth {
        let id = ["owner":"test","broker":"robinhood","provider":"robinhood","connection_id":cid.uuidString,
                  "canonical_account_id":aid.uuidString,"native_account_id":"A","currency":"USD"]
        var account: [String:Any] = ["identity":id,"freshness":"FRESH","status":"OBSERVED","source":"robinhood_crypto_v2",
            "session":"VERIFIED","visible":true,"received_at":stamp+"Z"]
        account["buying_power"] = power
        let orders: [[String:Any]] = states.enumerated().map { ["order_id":duplicate ? "X" : String($0.offset),
            "identity":id,"side":"BUY","order_status":$0.element] }
        let positions: [[String:Any]] = quantities.map { ["identity":id,"quantity":$0] }
        let snapshot: [String:Any] = ["account":account,"positions":positions,"orders":orders,
                                      "positions_complete":complete,"orders_complete":complete]
        var row: [String:Any] = ["snapshot":snapshot,"observed_at":stamp+"+00:00"]
        row["pairs"] = [["symbol":"BTC-USD","is_api_tradable":true]]
        row["quotes"] = [["symbol":"BTC-USD","bid":"90.02","ask":"91.03"]]
        row["endpoint_health"] = ["products":"HEALTHY","quotes":"HEALTHY"]
        var root: [String:Any] = ["connection":["id":cid.uuidString,"name":"Test","status":status,"last_sync_at":sync ?? stamp],
            "accounts":[row]]
        if let quoteTime {
            root["diagnostics"] = ["stage":"COMPLETE","requests":[["endpoint_category":"marketdata/best_bid_ask",
                "category":"SUCCESS","provider_http_status":200,"response_received_at":quoteTime]]]
        }
        return try JSONDecoder().decode(RHTruth.self, from: JSONSerialization.data(withJSONObject:root))
    }
    func testAccountScope() throws {
        let result = try truth()
        XCTAssertNotNil(result.selected(owner:"test",connectionID:cid,accountID:aid,native:"A"))
        XCTAssertNil(result.selected(owner:"other",connectionID:cid,accountID:aid,native:"A"))
        XCTAssertNil(result.selected(owner:"test",connectionID:UUID(),accountID:aid,native:"A"))
        XCTAssertNil(result.selected(owner:"test",connectionID:cid,accountID:UUID(),native:"A"))
        XCTAssertNil(result.selected(owner:"test",connectionID:cid,accountID:aid,native:"B"))
    }
    func testUTCAndExpiry() throws {
        let value = try truth(status:"CONNECTED_PARTIAL")
        let item = value.accounts[0]
        let date = try XCTUnwrap(item.receipt)
        XCTAssertTrue(item.current(value.connection, now:date))
        XCTAssertFalse(item.current(value.connection, now:date.addingTimeInterval(-1)))
        XCTAssertFalse(item.current(value.connection, now:date.addingTimeInterval(60)))
        XCTAssertFalse(item.current(try truth(status:"AUTH_REQUIRED").connection, now:date))
        XCTAssertFalse(item.current(try truth(sync:"2026-12-21T14:00:02").connection, now:date))
    }
    func testEmptyAndMissing() throws {
        let missing = try truth(complete:false).accounts[0]
        XCTAssertNil(missing.verifiedCounts)
        XCTAssertNil(missing.verifiedHoldings)
        XCTAssertNil(missing.snapshot.account.buying_power)
        let empty = try truth(power:0, quantities:[0]).accounts[0]
        XCTAssertEqual(empty.verifiedHoldings?.count,0)
        XCTAssertEqual(empty.snapshot.account.buying_power,0)
        XCTAssertEqual(try truth(quantities:[0,1]).accounts[0].verifiedHoldings?.count,1)
    }
    func testOrderCoverage() throws {
        let states = ["open","pending","partially_filled","filled","canceled","failed"]
        XCTAssertEqual(try truth(states:states).accounts[0].verifiedCounts,
                       .init(open:1,partial:1,pending:1,completed:1,canceled:1,failed:1))
        XCTAssertNil(try truth(states:["unknown"]).accounts[0].verifiedCounts)
        XCTAssertNil(try truth(states:states,duplicate:true).accounts[0].verifiedCounts)
    }
    func testPricesAndFees() throws {
        let q = RHMarket(native:"BTC-USD",bid:99,ask:100,observed:100,expires:120,executable:false)
        XCTAssertTrue(q.fresh(at:114,receipt:101))
        XCTAssertFalse(q.fresh(at:115,receipt:101))
        XCTAssertFalse(q.fresh(at:101,receipt:99))
        XCTAssertEqual(RobinhoodTradeProposal.netEstimate(side:"BUY",notional:"10",fee:"0.05"),10.05)
        XCTAssertEqual(RobinhoodTradeProposal.netEstimate(side:"SELL",notional:"10",fee:"0.05"),9.95)
        XCTAssertNil(RobinhoodTradeProposal.netEstimate(side:"SELL",notional:"10",fee:"0x"))
    }
    func testQuoteRequiresItsOwnReceipt() throws {
        let response = try truth(quoteTime:"2026-12-21T13:59:56Z")
        let row = response.accounts[0]
        let now = try XCTUnwrap(row.receipt)
        XCTAssertEqual(response.book(for:row, now:now).first?.bid,90.02)
        XCTAssertEqual(response.book(for:row, now:now).first?.ask,91.03)
        XCTAssertTrue(response.book(for:row, now:now.addingTimeInterval(11)).isEmpty)
        XCTAssertTrue(try truth().book(for:row,now:now).isEmpty)
        XCTAssertTrue(try truth(quoteTime:"2026-12-21T14:00:01Z").book(for:row,now:now).isEmpty)
    }

    func testFailures() {
        XCTAssertTrue(RHReadFailure.message(URLError(.notConnectedToInternet)).contains("Network"))
        XCTAssertTrue(RHReadFailure.message(NSError(domain:"APIService",code:503)).contains("503"))
        XCTAssertTrue(RHReadFailure.message(RHReadFailure.authentication).contains("authentication"))
    }
}
