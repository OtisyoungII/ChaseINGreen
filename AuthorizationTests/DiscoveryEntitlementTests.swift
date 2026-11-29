import XCTest
@testable import ChaseINGreenAuthorization

final class DiscoveryEntitlementTests: XCTestCase {
    private func profile(_ plan: String = "free", gold: Bool = false, secret: Bool = false,
                         admin: Bool = false, banned: Bool = false) -> SessionCapabilityProfile {
        .init(plan: plan, isGold: gold, isSecret: secret, isAdmin: admin, isBanned: banned)
    }
    func testFreeUnknownAndLabelsCannotGrantDiscovery() {
        XCTAssertFalse(DiscoveryAccessPolicy.permits(nil))
        for label in ["free", "gold", "secret", "admin", "tester"] {
            XCTAssertFalse(DiscoveryAccessPolicy.permits(profile(label)))
        }
    }
    func testServerCapabilitiesAllowGoldAndPrivilegedUsers() {
        XCTAssertTrue(DiscoveryAccessPolicy.permits(profile(gold: true)))
        XCTAssertTrue(DiscoveryAccessPolicy.permits(profile(secret: true)))
        XCTAssertTrue(DiscoveryAccessPolicy.permits(profile(admin: true)))
        XCTAssertFalse(DiscoveryAccessPolicy.permits(profile(gold: true, secret: true, admin: true, banned: true)))
    }
    func testDowngradeLogoutAndAccountSwitchFailClosed() {
        var current: SessionCapabilityProfile? = profile(gold: true)
        XCTAssertTrue(DiscoveryAccessPolicy.permits(current))
        current = profile()
        XCTAssertFalse(DiscoveryAccessPolicy.permits(current))
        current = nil
        XCTAssertFalse(DiscoveryAccessPolicy.permits(current))
        current = profile(secret: true)
        XCTAssertTrue(DiscoveryAccessPolicy.permits(current))
    }
    func testDiscoveryDoesNotGrantInternalCapabilities() {
        let gold = profile(gold: true)
        XCTAssertTrue(DiscoveryAccessPolicy.permits(gold))
        XCTAssertFalse(gold.canAccessBatCave)
        XCTAssertFalse(gold.canUseAdvancedAI)
    }
}
