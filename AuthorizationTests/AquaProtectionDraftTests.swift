import XCTest
@testable import ChaseINGreenAuthorization
final class AquaProtectionDraftTests: XCTestCase {
    func testHistoricalPercentagePrices() {
        XCTAssertEqual(AquaProtectionDraftPolicy.price(current: 100, side: "BUY", percent: 1, stop: true, fresh: true), 99)
        XCTAssertEqual(AquaProtectionDraftPolicy.price(current: 100, side: "SELL", percent: 1, stop: true, fresh: true), 101)
        XCTAssertEqual(AquaProtectionDraftPolicy.price(current: 100, side: "BUY", percent: 2, stop: false, fresh: true), 102)
    }
    func testMissingStaleAndUnknownDirectionCannotPopulatePrice() {
        XCTAssertNil(AquaProtectionDraftPolicy.price(current: nil, side: "BUY", percent: 1, stop: true, fresh: true))
        XCTAssertNil(AquaProtectionDraftPolicy.price(current: 100, side: "BUY", percent: 1, stop: true, fresh: false))
        XCTAssertNil(AquaProtectionDraftPolicy.price(current: 100, side: "?", percent: 1, stop: true, fresh: true))
    }
    func testHistoricalEstimateAndUnavailableEvidence() {
        XCTAssertEqual(AquaProtectionDraftPolicy.estimatedPL(current: 110, entry: 100, profit: 5, proposed: 105, fresh: true), 2.5)
        XCTAssertEqual(AquaProtectionDraftPolicy.estimatedPL(current: 90, entry: 100, profit: 5, proposed: 95, fresh: true), 2.5)
        XCTAssertNil(AquaProtectionDraftPolicy.estimatedPL(current: 100, entry: 100, profit: 0, proposed: 95, fresh: true))
        XCTAssertNil(AquaProtectionDraftPolicy.estimatedPL(current: 110, entry: 100, profit: nil, proposed: 95, fresh: true))
    }
    func testOfficialEvidenceDecodesRatherThanInvents() throws {
        let minimal = Data(#"{"id":"P1","symbol":"BTCUSD","side":"BUY","volume":"0.05"}"#.utf8)
        let value = try JSONDecoder().decode(ManualBrokerTarget.self, from: minimal)
        XCTAssertNil(value.currentPrice); XCTAssertNil(value.profit)
        XCTAssertNotNil(AquaProtectionDraftPolicy.observationDate("2026-11-29T18:30:00.123456+00:00"))
        XCTAssertNil(AquaProtectionDraftPolicy.observationDate("unavailable"))
    }
}
