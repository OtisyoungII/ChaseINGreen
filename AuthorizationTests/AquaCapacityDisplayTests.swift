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
}
