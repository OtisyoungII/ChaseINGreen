import XCTest
@testable import ChaseINGreenAuthorization

final class AccountNamingCapabilityTests: XCTestCase {
    func testCurrentProductionWithoutEndpointFailsClosed() {
        XCTAssertFalse(AccountNamingCapability.supports(Data(#"{"paths":{"/match-trader/readonly/connect":{"post":{}}}}"#.utf8)))
    }
    func testMalformedOrWrongMethodFailsClosed() {
        XCTAssertFalse(AccountNamingCapability.supports(Data("unavailable".utf8)))
        XCTAssertFalse(AccountNamingCapability.supports(Data(#"{"paths":{"/broker-accounts/{account_id}/display-name":{"get":{}}}}"#.utf8)))
    }
    func testVerifiedPatchCapabilityEnablesPresentationOnly() {
        XCTAssertTrue(AccountNamingCapability.supports(Data(#"{"paths":{"/broker-accounts/{account_id}/display-name":{"patch":{}}}}"#.utf8)))
    }
}
