import Foundation
import XCTest
@testable import ChaseINGreenAuthorization

final class AquaCapacityDisplayTests: XCTestCase {
    func testUsesOnlyMatchingUnexpiredObservation() throws {
        let raw = #"{"currency":"USD","observed_at":"2026-12-14T12:00:00Z","expires_at":"2026-12-14T12:03:00Z","rule":"TRAILING","total_left":"4.10","daily_exempt":true}"#
        let cap = try JSONDecoder().decode(AquaCapacityDisplay.self, from: Data(raw.utf8))
        let date = try XCTUnwrap(AquaCapacityDisplay.instant(cap.observed_at))
        XCTAssertTrue(cap.current(snapshot: cap.observed_at, currency: "USD", now: date))
        XCTAssertFalse(cap.current(snapshot: cap.observed_at, currency: "USD", now: date.addingTimeInterval(20)))
        XCTAssertFalse(cap.current(snapshot: cap.observed_at, currency: "USD", now: date.addingTimeInterval(-1)))
        XCTAssertFalse(cap.current(snapshot: nil, currency: "USD", now: date))
        XCTAssertFalse(cap.current(snapshot: cap.observed_at, currency: "EUR", now: date))
    }

    func testPreservesBreachAndMissingDenominator() {
        XCTAssertNil(AquaCapacityDisplay.fraction(2, nil))
        XCTAssertNil(AquaCapacityDisplay.fraction(.infinity, 1))
        XCTAssertNil(AquaCapacityDisplay.fraction(2, 0))
        XCTAssertEqual(AquaCapacityDisplay.fraction(-5, 100), -0.05)
        XCTAssertEqual(AquaCapacityDisplay.fraction(105, 100), 1.05)
    }

    func testDailyResetAndInvalidCapacity() throws {
        let observed = "2026-12-14T12:00:00Z"
        let date = try XCTUnwrap(AquaCapacityDisplay.instant(observed))
        func usable(_ value: String, after seconds: Double) throws -> Bool {
            let raw = #"{"currency":"USD","observed_at":"2026-12-14T12:00:00Z","expires_at":"2026-12-14T12:02:00Z","rule":"STATIC","total_left":"50","daily_left":"\#(value)","reset_at":"2026-12-14T12:00:15Z"}"#
            let cap = try JSONDecoder().decode(AquaCapacityDisplay.self, from: Data(raw.utf8))
            return cap.current(snapshot: observed, currency: "USD", now: date.addingTimeInterval(seconds))
        }
        XCTAssertTrue(try usable("-0.50", after: 14))
        XCTAssertFalse(try usable("5", after: 15))
        XCTAssertFalse(try usable("NaN", after: 1))
        XCTAssertFalse(try usable("inf", after: 1))
    }
}

extension AquaCapacityDisplayTests {
    func testFiniteBrokerAmountsOnly() {
        XCTAssertNil(AquaCapacityDisplay.amount(nil))
        XCTAssertNil(AquaCapacityDisplay.amount("nan"))
        XCTAssertNil(AquaCapacityDisplay.amount("1e999"))
        XCTAssertEqual(AquaCapacityDisplay.amount("-12.50"), -12.5)
    }

    func testIndependentReadback() throws {
        func message(_ raw: String) throws -> String {
            try JSONDecoder().decode(ManualBrokerReadback.self, from: Data(raw.utf8)).evidenceSummary
        }
        XCTAssertTrue(try message(#"{"state":"PENDING_VERIFIED","verified":true,"pending_verified":true}"#).contains("Fill and protection unconfirmed"))
        XCTAssertTrue(try message(#"{"state":"FILL_AND_PROTECTION_VERIFIED","verified":true,"fill_verified":true}"#).contains("Stop unconfirmed"))
        XCTAssertTrue(try message(#"{"state":"FILL_AND_PROTECTION_VERIFIED","verified":true,"fill_verified":true,"stop_verified":true}"#).contains("stop verified"))
        XCTAssertTrue(try message(#"{"state":"FILL_OUTSIDE_APPROVED_LIMITS","verified":false}"#).contains("Do not resubmit"))
        XCTAssertTrue(try message(#"{"state":"FILL_AND_PROTECTION_VERIFIED","verified":true}"#).contains("incomplete"))
    }
}

extension AquaCapacityDisplayTests {
    func testReadOnlyAccountSwitchAndExpiry() throws {
        let id = UUID(), other = UUID(), connection = UUID()
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let observed = ISO8601DateFormatter().string(from: date)
        let payload: [String: Any] = [
            "success":true, "execution_authorized":false, "account_id":"fixture-a",
            "canonical_account_id":id.uuidString, "connection_id":connection.uuidString,
            "currency":"USD", "provider":"match_trader", "broker":"aqua_funded",
            "balance":120, "equity":110, "observed_at":observed,
            "accounts":[["account_id":"fixture-a","account_uuid":id.uuidString,"available":true,"count":1]],
            "positions":[["id":"1","symbol":"X","slPrice":10]], "positions_state":"CURRENT",
            "pending_orders":[], "pending_orders_state":"CONFIRMED_EMPTY"
        ]
        func decode(_ extra: [String:Any] = [:]) throws -> AquaRoomRead {
            try JSONDecoder().decode(AquaRoomRead.self, from: JSONSerialization.data(withJSONObject: payload.merging(extra) { _, replacement in replacement }))
        }
        let read = try decode()
        XCTAssertTrue(read.matches(id, connection: connection, native:"fixture-a", code:"USD", now:date))
        XCTAssertFalse(read.matches(other, connection: connection, native:"fixture-a", code:"USD", now:date))
        XCTAssertFalse(read.matches(id, connection: other, native:"fixture-a", code:"USD", now:date))
        XCTAssertFalse(read.matches(id, connection: connection, native:"fixture-b", code:"USD", now:date))
        XCTAssertFalse(read.matches(id, connection: connection, native:"fixture-a", code:"USD", now:date.addingTimeInterval(120)))
        for change: [String:Any] in [["execution_authorized":true],["pending_orders_state":"UNAVAILABLE"],
                                    ["positions":[]],["currency":"EUR"],["accounts":[]]] {
            XCTAssertFalse(try decode(change).matches(id, connection: connection, native:"fixture-a", code:"USD", now:date))
        }
    }
}
