import XCTest
@testable import ChaseINGreenAuthorization

final class DirectionalRecoveryTests: XCTestCase {
    func testIndependentDirectionalPresentation() throws {
        for (direction, title, symbol) in [("up", "UP · Bullish", "arrow.up.circle.fill"),
                                          ("down", "DOWN · Bearish", "arrow.down.circle.fill"),
                                          ("sideways", "SIDEWAYS · Mixed structure", "arrow.left.and.right.circle.fill")] {
            let json = "{\"direction\":\"\(direction)\",\"evidence_confirmed\":true,\"phase\":\"under_pressure\",\"strength\":\"moderate\"}"
            let evidence = try JSONDecoder().decode(DirectionalEvidence.self, from: Data(json.utf8))
            XCTAssertEqual(evidence.title, title)
            XCTAssertEqual(evidence.symbol, symbol)
        }
    }
    func testMissingEvidenceIsNotNeutral() throws {
        let json = "{\"direction\":\"up\",\"evidence_confirmed\":false}"
        let evidence = try JSONDecoder().decode(DirectionalEvidence.self, from: Data(json.utf8))
        XCTAssertEqual(evidence.title, "UNAVAILABLE")
        XCTAssertEqual(evidence.symbol, "questionmark.circle")
    }
}
