import XCTest
@testable import ChaseINGreenAuthorization

final class ManualIntentRecoveryTests: XCTestCase {
    func testOnlyExpiredUnclaimedStatusReleasesWarning() throws {
        let intent: [String: Any] = ["intent_id":"intent", "evidence_hash":"hash", "account_id":UUID().uuidString,
            "connection_id":UUID().uuidString, "native_account_id":"fixture", "action":"PARTIAL_CLOSE", "target_id":"P1",
            "before":["id":"P1","symbol":"BTCUSD","side":"BUY","volume":"0.05"], "changes":["volume":"0.01"],
            "expires_at":"2026-12-01T00:00:00Z", "observed_at":"2026-12-01T00:00:00Z", "state":"previewed", "verified":false]
        for attempted in [false, true] {
            for expired in [false, true] {
                for canReview in [false, true] {
                    let data = try JSONSerialization.data(withJSONObject: ["intent":intent, "submission_attempted":attempted,
                        "confirmation_expired":expired, "can_review_new":canReview])
                    let status = try JSONDecoder().decode(ManualManagementIntentStatus.self, from: data)
                    XCTAssertEqual(status.safelyUnsubmitted, !attempted && expired && canReview)
                }
            }
        }
    }
}
