import Foundation
import XCTest
@testable import ChaseINGreenAuthorization
final class MarketReadRecoveryTests: XCTestCase {
    func testProviderWindowCannotBeShortened() {
        XCTAssertEqual(MarketReadRecoveryPolicy.delay(providerDelay: 120),120)
        XCTAssertEqual(MarketReadRecoveryPolicy.delay(providerDelay: 2),60)
        XCTAssertEqual(MarketReadRecoveryPolicy.delay(providerDelay: .nan),60)
        XCTAssertEqual(MarketReadRecoveryPolicy.retryAfter("120"),120)
        XCTAssertNil(MarketReadRecoveryPolicy.retryAfter("nan"))
        let now=Date(timeIntervalSince1970: 0)
        XCTAssertEqual(MarketReadRecoveryPolicy.retryAfter("Thu, 01 Jan 1970 00:02:00 GMT",now:now),120)
    }
    func testOnlyOneForegroundRecoveryPerFailureStreak() {
        XCTAssertTrue(MarketReadRecoveryPolicy.permits(active:true,failed:true,attempts:0))
        XCTAssertFalse(MarketReadRecoveryPolicy.permits(active:true,failed:true,attempts:1))
        XCTAssertFalse(MarketReadRecoveryPolicy.permits(active:false,failed:true,attempts:0))
        XCTAssertFalse(MarketReadRecoveryPolicy.permits(active:true,failed:false,attempts:0))
    }
}
