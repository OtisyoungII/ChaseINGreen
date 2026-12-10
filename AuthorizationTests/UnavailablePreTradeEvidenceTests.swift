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
    func testLegacyIntegerAndNewNullableContracts() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "market_decision_contract", withExtension: "json", subdirectory: "Fixtures"))
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [[String: Any]])
        var payload = try XCTUnwrap(rows.first?["pre_trade"] as? [String: Any])
        payload["entry_grade"] = 75
        payload["market_evidence_available"] = true
        payload.removeValue(forKey: "market_semantics") // Gold public contract
        let available = try JSONSerialization.data(withJSONObject: payload)
        XCTAssertEqual(try JSONDecoder().decode(LegacyPreTradeContextResponse.self, from: available).entryGrade, 75)
        XCTAssertTrue(try JSONDecoder().decode(PreTradeContextResponse.self, from: available).hasUsableMarketEvidence)
        payload["entry_grade"] = NSNull()
        payload["market_evidence_available"] = false
        let unavailable = try JSONSerialization.data(withJSONObject: payload)
        XCTAssertThrowsError(try JSONDecoder().decode(LegacyPreTradeContextResponse.self, from: unavailable))
        XCTAssertFalse(try JSONDecoder().decode(PreTradeContextResponse.self, from: unavailable).hasUsableMarketEvidence)
        // HTTP compatibility tests ensure this null success is never sent to legacy clients.
    }
}
