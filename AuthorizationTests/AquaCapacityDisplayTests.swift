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

final class AquaRosterTests: XCTestCase {
    func testInactiveEvenWithActiveParticipation() {
        for status in ["FAILED", "passed", "archived", "revoked", "inactive", "disabled"] {
            XCTAssertFalse(AquaRosterPolicy.selectable(active: true, states: ["active", status]))
        }
        XCTAssertFalse(AquaRosterPolicy.selectable(active: false, states: ["active"]))
        XCTAssertTrue(AquaRosterPolicy.selectable(active: true, states: ["active", nil]))
    }

    func testBrokerClock() {
        let epoch = Date(timeIntervalSince1970: 1_800_000_000)
        let raw = "1800000000000"
        for seconds in [0, 119, 120, 121] {
            XCTAssertEqual(AquaRosterPolicy.elapsed(openMS: raw, observed: epoch,
                now: epoch.addingTimeInterval(Double(seconds))), seconds)
        }
        for invalid in [nil, "1800000000", "1800000000001", "unavailable"] {
            XCTAssertNil(AquaRosterPolicy.elapsed(openMS: invalid, observed: epoch, now: epoch))
        }
        XCTAssertNil(AquaRosterPolicy.elapsed(openMS: raw, observed: nil, now: epoch))
    }
}
