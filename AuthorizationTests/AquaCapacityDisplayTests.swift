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
