import XCTest
@testable import ChaseINGreenAuthorization

final class DesktopEvidenceCorrectionTests: XCTestCase {
    func testUnavailableVolumeCannotClaimConfirmation() throws {
        let data = Data("""
        {"pattern_id":"v","pattern_namespace":"test","pattern_type":"volume_evidence_unavailable","state":"confirmed","finality":"closed","data_status":"available","decision_authority":false,"lifecycle_event_authority":"authoritative_closed_available","lifecycle_event_notification_eligible":true}
        """.utf8)
        let pattern = try JSONDecoder().decode(MarketPatternDTO.self, from: data)
        XCTAssertFalse(pattern.isAuthoritativePresentation)
        XCTAssertEqual(pattern.presentationState, "Unavailable")
        XCTAssertFalse(PatternPresentationAuthority.authoritativePatternIDs(in: [pattern]).contains("v"))
    }
    func testNearbyLabelsAreSeparatedAndPricesPreserved() {
        let input = [5.58: 120.0, 5.545: 121.0, 5.42: 122.0]
        let result = ChartPriceLabelLayout.positions(input, top: 20, bottom: 300)
        XCTAssertEqual(Set(result.keys), Set(input.keys))
        let positions = result.values.sorted()
        XCTAssertGreaterThanOrEqual(positions[1] - positions[0], 24)
        XCTAssertGreaterThanOrEqual(positions[2] - positions[1], 24)
        XCTAssertEqual(result, ChartPriceLabelLayout.positions(input, top: 20, bottom: 300))
    }
    func testLabelsNearBottomDoNotCollide() {
        let result = ChartPriceLabelLayout.positions([1: 299, 2: 300, 3: 301], top: 20, bottom: 300)
        XCTAssertEqual(result.values.sorted(), [252, 276, 300])
    }
}
