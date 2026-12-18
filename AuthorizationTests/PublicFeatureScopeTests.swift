import XCTest
@testable import ChaseINGreenAuthorization

final class PublicFeatureScopeTests: XCTestCase {
    func testPublicAndInternalCapabilitiesStayIndependent() {
        for role in ["free", "gold", "secret", "admin"] {
            for banned in [false, true] {
                let p = SessionCapabilityProfile(plan: role, isGold: role == "gold", isSecret: role == "secret", isAdmin: role == "admin", isBanned: banned)
                let internalRole = role == "secret" || role == "admin"
                XCTAssertEqual(p.canReviewCopyQualification, !banned && role == "admin")
                XCTAssertEqual(p.canUseDiscovery, !banned && internalRole)
                XCTAssertEqual(p.canUseAdvancedAI, !banned && internalRole)
                XCTAssertEqual(p.canUseQuantChartWorkbench, !banned && internalRole)
                XCTAssertEqual(p.canUseBasicAI, !banned && role != "free")
                XCTAssertEqual(BrokerRoomAccessPolicy.permits(p), !banned && role != "free")
                XCTAssertEqual(ManualPositionManagementPolicy.permits(p), !banned && role != "free")
            }
        }
    }
}
