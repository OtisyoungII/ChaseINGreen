import XCTest
@testable import ChaseINGreenAuthorization

final class IBKRStockReviewTests: XCTestCase {
    private let request = IBKRStockReview(owner: "owner", account: UUID(), connection: UUID(),
        native: "U100001", instrument: "test-stock", symbol: "TEST", venue: "NYSE", provider: "source",
        observation: "2026-01-01", delivery: "delayed", currency: "USD", contractIdentity: nil)

    private func response(_ changes: [String: Any] = [:], duplicates: Bool = false) throws -> IBKRStockReview.Response {
        var row: [String: Any] = ["id": request.account.uuidString, "account_id": request.native,
            "broker_connection_id": request.connection.uuidString, "user_id": request.owner,
            "broker": "ibkr", "connection_mode": "local_agent", "is_active": true, "visible": true,
            "account_mode": "live", "participation_state": "available", "account_status": "active",
            "data_state": "live", "broker_session_status": "authenticated", "stale": false,
            "connection_status": "connected", "summary": ["available_funds": 1, "buying_power": 2, "currency": "USD"]]
        row.merge(changes) { _, new in new }
        let data = try JSONSerialization.data(withJSONObject: ["broker":"ibkr", "accounts":duplicates ? [row,row] : [row]])
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(IBKRStockReview.Response.self, from: data)
    }

    func testExactSnapshotOnly() throws {
        let row = try XCTUnwrap(request.verified(response()))
        let now = Date()
        XCTAssertEqual(request.funds(row, observed: now, now: now)?.buyingPower, 2)
        XCTAssertNil(request.funds(row, observed: now.addingTimeInterval(-181), now: now))
        XCTAssertNil(request.funds(row, observed: now.addingTimeInterval(1), now: now))
        XCTAssertNil(try request.verified(response(duplicates: true)))
    }

    func testRejectsAccountSubstitutionAndInactiveBindings() throws {
        let changes: [String:Any] = ["account_id":"U200001", "id":UUID().uuidString,
            "broker_connection_id":UUID().uuidString, "user_id":"other", "broker":"other",
            "visible":false, "is_active":false, "account_mode":"paper", "connection_mode":"manual",
            "participation_state":"disabled", "account_status":"closed"]
        for (key,value) in changes {
            XCTAssertNil(try request.verified(response([key:value])),key)
        }
    }

    func testNoCapacityFallback() throws {
        let now = Date()
        let changes: [String:Any] = ["stale":true, "broker_session_status":"disconnected",
            "data_state":"stale", "connection_status":"offline", "summary":NSNull()]
        for (key,value) in changes {
            let row = try XCTUnwrap(request.verified(response([key:value])))
            XCTAssertNil(request.funds(row, observed:now, now:now),key)
        }
    }
}

extension IBKRStockReviewTests {
    func testUTCBridgeTimestampAndSnapshotIsolation() throws {
        let raw = "2026-12-17T14:20:00.123456"
        let date = try XCTUnwrap(IBKRStockReview.bridgeDate(raw))
        XCTAssertEqual(date, IBKRStockReview.bridgeDate(raw + "Z"))
        XCTAssertNil(IBKRStockReview.bridgeDate("not a date"))
        let row = try XCTUnwrap(request.verified(response(["positions_count":0,"last_successful_sync":raw])))
        XCTAssertEqual(request.holdings(.init(broker:"ibkr",positions:[]),for:row)?.count,0)
        let cross = IBKRStockReview.Holding(connectionId: UUID(),accountId:request.native,conid:"1",
            symbol:"TEST",currency:"USD",lastSuccessfulSync:raw,stale:false,visible:true,
            position:0,unrealizedPnl:nil,marketValue:nil,marketPrice:nil)
        XCTAssertNil(request.holdings(.init(broker:"ibkr",positions:[cross]),for:row))
        XCTAssertFalse(request.current(row,observed:date,now:date.addingTimeInterval(181)))
    }
}

extension IBKRStockReviewTests {
    func testBoundManualCapability() throws {
        let record: [String: Any] = [
            "provider":"ibkr", "native":request.native, "connection":request.connection.uuidString,
            "account":request.account.uuidString, "device_key":Data(repeating:4,count:32).base64EncodedString(),
            "mode":"manual-only", "auto_trade":false, "operation":"protected_buy_limit"
        ]
        func accepts(_ changes: [String:Any]) throws -> Bool {
            let data = try JSONSerialization.data(withJSONObject: record.merging(changes) { _, new in new })
            return try JSONDecoder().decode(IBKRStockReview.ManualCapability.self,from:data).matches(request)
        }
        XCTAssertTrue(try accepts([:]))
        for change: [String:Any] in [["provider":"kraken"],["native":"U000002"],["auto_trade":true],
             ["account":UUID().uuidString],["connection":UUID().uuidString],["mode":"disabled"],
             ["operation":"market"],["device_key":"invalid"]] {
            XCTAssertFalse(try accepts(change))
        }
    }
}
