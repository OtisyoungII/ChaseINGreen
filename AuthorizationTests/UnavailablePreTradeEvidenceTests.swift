import Foundation
import XCTest
@testable import ChaseINGreenAuthorization

final class UnavailablePreTradeEvidenceTests: XCTestCase {
    func testUnavailableEvidenceNeverDisplaysLegacyScore() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "market_decision_contract", withExtension: "json", subdirectory: "Fixtures"))
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [[String: Any]])
        for row in rows where ["unavailable", "degraded", "provisional", "unknown"].contains(row["name"] as? String ?? "") {
            var payload = try XCTUnwrap(row["pre_trade"] as? [String: Any])
            for grade: Any in [NSNull(), 20] {
                payload["entry_grade"] = grade
                let response = try JSONDecoder().decode(PreTradeContextResponse.self, from: JSONSerialization.data(withJSONObject: payload))
                XCTAssertFalse(response.hasUsableMarketEvidence)
                XCTAssertEqual(response.gradeDisplay, "Unavailable")
            }
        }
    }
}
