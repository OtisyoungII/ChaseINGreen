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
    func testBidirectionalFineAdjustmentAndAccountImpact() {
        for side in ["BUY", "SELL"] {
            for stop in [true, false] {
                let price = AquaProtectionDraftPolicy.price(current: 60000, side: side, percent: 0.1, stop: stop, fresh: true)!
                XCTAssertEqual(AquaProtectionDraftPolicy.percent(current: 60000, proposed: price, side: side, stop: stop, fresh: true)!, 0.1, accuracy: 0.000001)
            }
        }
        XCTAssertEqual(AquaProtectionDraftPolicy.accountImpact(equity: 10058.6, currentPL: 58.6, proposedPL: 20), 10020)
        XCTAssertNil(AquaProtectionDraftPolicy.accountImpact(equity: nil, currentPL: 58.6, proposedPL: 20))
        XCTAssertNil(AquaProtectionDraftPolicy.percent(current: 60000, proposed: 59000, side: "BUY", stop: true, fresh: false))
    }
    func testTwoPositionsHaveIndependentFinancialEstimates() {
        let first = AquaProtectionDraftPolicy.estimatedPL(current: 110, entry: 100, profit: 5, proposed: 105, fresh: true)!
        let second = AquaProtectionDraftPolicy.estimatedPL(current: 110, entry: 102, profit: 4, proposed: 105, fresh: true)!
        XCTAssertEqual(first, 2.5); XCTAssertEqual(second, 1.5); XCTAssertEqual(first + second, 4)
    }
}

final class AquaProtectionPricePrecisionTests: XCTestCase {
    func testBrokerPrecisionAndDecimalInputs() {
        XCTAssertEqual(AquaProtectionDraftPolicy.normalizedPrice("59393.03813", precision: 2), "59393.04")
        XCTAssertEqual(AquaProtectionDraftPolicy.normalizedPrice("63045.0336", precision: 2), "63045.03")
        XCTAssertNil(AquaProtectionDraftPolicy.normalizedPrice("59,393.03813", precision: 2))
        XCTAssertNil(AquaProtectionDraftPolicy.normalizedPrice("59393", precision: nil))
        XCTAssertNil(AquaProtectionDraftPolicy.normalizedPrice("-2", precision: 2))
    }
}
