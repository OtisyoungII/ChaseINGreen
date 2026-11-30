import XCTest
@testable import ChaseINGreenAuthorization
final class NewTradeTicketTests: XCTestCase {
    func testIndependentFixedAndProportionalQuantityPreferences() {
        XCTAssertEqual(CopyTicketQuantity.requested(master:"0.10", value:"0.03", proportional:false), "0.03")
        XCTAssertEqual(CopyTicketQuantity.requested(master:"0.10", value:"0.5", proportional:true), "0.05")
        XCTAssertEqual(CopyTicketQuantity.requested(master:"0.03", value:"0.5", proportional:true), "0.015") // Server must round to provider step.
    }
    func testInvalidQuantitiesNeverBecomeOrders() {
        for text in ["", "-1", "0", "NaN", "Infinity", "0.1garbage", "1,5", "1e9"] {
            XCTAssertNil(CopyTicketQuantity.requested(master:"0.1", value:text, proportional:false))
        }
        XCTAssertNil(CopyTicketQuantity.requested(master:"unknown", value:"1", proportional:true))
    }
}

extension NewTradeTicketTests {
    func testAccountDraftsRemainIndependentWhenProtectionAndDirectionChange() {
        let original = CopyAccountTicketDraft(side:"BUY", orderType:"MARKET", quantity:"0.01", stop:"90", target:"120", activation:"")
        var follower = original
        follower.side = "SELL"; follower.orderType = "LIMIT"; follower.stop = "130"; follower.target = "90"; follower.activation = "110"
        XCTAssertEqual(original.side,"BUY"); XCTAssertEqual(original.stop,"90")
        XCTAssertNotEqual(original.signature,follower.signature)
        XCTAssertTrue(follower.supportedChoice)
        follower.proportional = true; follower.quantity = "0.5"
        XCTAssertEqual(follower.requestedQuantity(master:"0.10"),"0.05")
        follower.orderType = "LOCAL_MONITORED"
        XCTAssertFalse(follower.supportedChoice)
    }
}
