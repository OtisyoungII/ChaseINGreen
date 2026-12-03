import XCTest
@testable import ChaseINGreenAuthorization

final class AquaExecutionReceiptTests: XCTestCase {
    private func intent(verified: Bool, result: String?, receipt: Bool = false, state: String? = nil) throws -> OfficialManualOrderIntent {
        var payload: [String: Any] = [
            "intent_id":"synthetic", "evidence_hash":"hash", "account_id":UUID().uuidString,
            "connection_id":UUID().uuidString, "native_account_id":"synthetic-account", "expires_at":"2026-12-02T12:00:00Z",
            "state":verified ? "filled" : "unknown_broker_state", "verified":verified, "automatic_retry":false, "can_confirm":false,
            "ticket":["native_account_id":"synthetic-account", "symbol":"BTCUSD", "side":"BUY", "quantity":"0.02",
                "order_type":"LIMIT", "bid":"100", "ask":"101", "spread":"1", "entry_basis":"99", "stop_distance":"2",
                "observed_at":"2026-12-02T11:59:00Z", "evidence_hash":"fixture", "state":"PREVIEW_ONLY", "can_submit":false, "blockers":[]]]
        if let state { payload["state"] = state }
        if let result { payload["result"] = ["state":result,"verified":verified] }
        if receipt { payload["broker_response"] = ["http_status":409,"error_code":"error://trader-api/trading/session-closed", "message":"Broker reports the instrument session is closed.","automatic_retry":false] }
        return try JSONDecoder().decode(OfficialManualOrderIntent.self, from: JSONSerialization.data(withJSONObject: payload))
    }
    func testPendingIsNotPresentedAsFill() throws {
        let value = try intent(verified: true, result: "PENDING_VERIFIED")
        XCTAssertTrue(value.outcomeMessage.contains("not a confirmed fill"))
    }
    func testRealRejectionDisplayedWithoutRetry() throws {
        let value = try intent(verified: false, result: "SUBMISSION_UNKNOWN", receipt: true)
        XCTAssertTrue(value.outcomeMessage.contains("session is closed"))
        XCTAssertTrue(value.outcomeMessage.contains("do not resubmit"))
        XCTAssertFalse(value.automatic_retry)
    }
    func testLegacyResponseRemainsDecodableWithoutInventingFill() throws {
        let value = try intent(verified: true, result: nil)
        XCTAssertNil(value.broker_response)
        XCTAssertFalse(value.outcomeMessage.contains("fill and protection"))
    }
    func testTicketRecoveryNeverReleasesUnknownOrInFlightSubmission() throws {
        for state in ["previewed", "expired", "unknown_broker_state", "submitting"] {
            for attempted in [true, false] {
                for expired in [true, false] {
                    let status = OfficialManualOrderStatus(intent: try intent(verified: false, result: nil, state: state),
                        submission_attempted: attempted, confirmation_expired: expired, can_review_new: true)
                    XCTAssertEqual(status.safeToReviewNew, !attempted && expired && ["previewed", "expired"].contains(state))
                }
            }
        }
    }
}

extension AquaExecutionReceiptTests {
    func testCombinedProtectionUsesBothExistingPermissions() {
        XCTAssertTrue(ManualPositionManagementPolicy.authorized(action: "AMEND_PROTECTION", grants: ["STOP_LOSS", "TAKE_PROFIT"]))
        XCTAssertFalse(ManualPositionManagementPolicy.authorized(action: "AMEND_PROTECTION", grants: ["STOP_LOSS"]))
        XCTAssertFalse(ManualPositionManagementPolicy.authorized(action: "AMEND_PROTECTION", grants: ["TAKE_PROFIT"]))
        XCTAssertFalse(ManualPositionManagementPolicy.authorized(action: "AMEND_PROTECTION", grants: nil))
        XCTAssertTrue(ManualPositionManagementPolicy.authorized(action: "CLOSE_POSITION", grants: ["CLOSE_POSITION"]))
    }
    func testPriceOnlyConfirmationDoesNotFabricateDollarLimits() throws {
        let json = #"{"minimum_price":"100","maximum_price":"102","maximum_loss":null,"maximum_margin":null,"maximum_combined_risk":null,"fill_price_guaranteed":false}"#
        let limits = try JSONDecoder().decode(ManualConfirmationLimits.self, from: Data(json.utf8))
        XCTAssertNil(limits.maximum_loss)
        XCTAssertNil(limits.maximum_margin)
        XCTAssertFalse(limits.fill_price_guaranteed)
    }
}
