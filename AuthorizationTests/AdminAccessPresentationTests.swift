import XCTest
@testable import ChaseINGreenAuthorization

final class AdminAccessPresentationTests: XCTestCase {
    func testSubscriptionClassificationDoesNotInferRevenueFromGold() throws {
        var user = makeUser(plan: "admin", isGold: true, isAdmin: true)
        XCTAssertEqual(user.appleEvidenceLabel, "Apple classification unavailable")
        user.membershipReporting = ["administrator": true, "gold_member": false,
            "production_subscriber": false, "sandbox_subscriber": true, "expired_subscription": false]
        XCTAssertTrue(user.appleEvidenceLabel.contains("not revenue"))
        let decoded = try JSONDecoder().decode(AdminUserResponse.self, from: JSONEncoder().encode(user))
        XCTAssertEqual(decoded.membershipReporting?["gold_member"], false)
        XCTAssertEqual(user.reportedMembershipLabel, "Admin")
        user.membershipReporting?["expired_subscription"] = true
        XCTAssertEqual(user.appleEvidenceLabel, "Recorded Apple subscription expired")
    }

    func testCapturedProfileNameAndRegistrationSummary() throws {
        var user = makeUser(email: nil, alias: nil)
        user.profileName = "Available Apple Name"
        XCTAssertEqual(user.displayIdentity, "Available Apple Name")
        let encoded = try JSONEncoder().encode(user)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object["created_at"] = "2026-12-10T12:00:00.123456"
        let recent = try JSONDecoder().decode(AdminUserResponse.self, from: JSONSerialization.data(withJSONObject: object))
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-11T12:00:00Z"))
        XCTAssertEqual(AdminRegistrationSummary.recentCount([recent], now: now), 1)
        object["created_at"] = "unavailable"
        let missing = try JSONDecoder().decode(AdminUserResponse.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertNil(AdminRegistrationSummary.recentCount([missing], now: now))
        object.removeValue(forKey: "profile_name")
        let legacy = try JSONDecoder().decode(AdminUserResponse.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertNil(legacy.profileName)
        XCTAssertEqual(legacy.displayIdentity, legacy.accountReference)
    }

    func testFreeSecretKeepsIndependentBadgesAndAccent() {
        let user = makeUser(plan: "free", isGold: false, isSecret: true)
        XCTAssertEqual(user.adminBadges, [.free, .secret])
        XCTAssertEqual(user.rosterAccent, .secret)
    }

    func testGoldSecretShowsBothBadges() {
        let user = makeUser(plan: "gold", isGold: true, isSecret: true)
        XCTAssertEqual(user.adminBadges, [.gold, .secret])
    }

    func testAdminSecretShowsAuthorityAndPrivateAccess() {
        let user = makeUser(plan: "admin", isGold: true, isSecret: true, isAdmin: true)
        XCTAssertEqual(user.adminBadges, [.admin, .secret])
        XCTAssertEqual(user.rosterAccent, .admin)
    }

    func testAppleMissingEmailUsesAliasThenStableSubject() {
        let aliased = makeUser(
            subject: "apple|000123456789",
            email: nil,
            alias: "Apple Tester"
        )
        XCTAssertEqual(aliased.identityProvider, "apple")
        XCTAssertEqual(aliased.bestAdminIdentity, "Apple Tester")
        XCTAssertTrue(aliased.adminBadges.contains(.apple))

        let anonymous = makeUser(
            subject: "apple|000123456789012345",
            email: nil,
            alias: nil
        )
        XCTAssertEqual(anonymous.bestAdminIdentity, "…456789012345")
    }

    func testTesterBadgeRequiresRealTesterMetadata() {
        XCTAssertFalse(makeUser(isSecret: true).adminBadges.contains(.tester))
        XCTAssertTrue(makeUser(isSecret: false, testerGroup: "beta-a").adminBadges.contains(.tester))
    }

    func testBannedStateIsIndependentAndHighestRowAccent() {
        let user = makeUser(plan: "gold", isGold: true, isSecret: true, isBanned: true)
        XCTAssertEqual(user.adminBadges, [.gold, .secret, .banned])
        XCTAssertEqual(user.rosterAccent, .banned)
    }

    func testLegacyGoldDoesNotBecomeVerifiedProductionRevenue() {
        let user = makeUser(plan: "gold", isGold: true)
        XCTAssertNil(user.entitlementSource)
        XCTAssertEqual(user.subscriptionSourceLabel, "Source unavailable")
    }

    func testRecordedSandboxIsLabeledSeparatelyFromProduction() {
        var user = makeUser(plan: "gold", isGold: true)
        user.entitlementSource = "sandbox_apple_recorded"
        XCTAssertEqual(user.subscriptionSourceLabel, "Sandbox Apple · recorded")
        user.entitlementSource = "production_apple_recorded"
        XCTAssertEqual(user.subscriptionSourceLabel, "Production Apple · recorded")
    }

    func testMissingIdentityUsesLocalReferenceWithoutSubjectDisclosure() {
        let user = makeUser(subject: "apple|private-provider-identifier", email: nil, alias: nil)
        XCTAssertEqual(user.displayIdentity, user.accountReference)
        XCTAssertFalse(user.displayIdentity.contains("private-provider"))
        XCTAssertEqual(user.providerLabel, "Apple")
        XCTAssertEqual(user.emailDescription, "Email unavailable")
        XCTAssertTrue(user.accountReference.hasPrefix("CIG-"))
    }
    func testRelayEmailIsAvailableAndAliasWinsDisplay() {
        let user = makeUser(subject: "apple|one", email: "test@privaterelay.appleid.com", alias: "Tester")
        XCTAssertEqual(user.emailDescription, "Apple private relay email")
        XCTAssertEqual(user.displayIdentity, "Tester")
    }

    func testRosterUsesVerifiedAccessOverStalePlan() {
        var user = makeUser(plan: "gold", isGold: true)
        XCTAssertEqual(user.reportedMembershipLabel, "Gold")
        XCTAssertNil(user.rosterReport["production_subscriber"])
        user.membershipReporting = ["free_member": true, "gold_member": false,
            "sandbox_subscriber": true, "production_subscriber": false]
        XCTAssertEqual(user.reportedMembershipLabel, "Free")
        XCTAssertEqual(user.sourceBadge, "Sandbox")
        XCTAssertEqual(user.rosterReport["production_subscriber"], false)
        XCTAssertEqual(makeUser(isBanned: true).reportedMembershipLabel, "Restricted")
    }

    private func makeUser(
        subject: String = "auth0|tester",
        email: String? = "tester@example.com",
        alias: String? = nil,
        plan: String = "free",
        isGold: Bool = false,
        isSecret: Bool = false,
        isAdmin: Bool = false,
        isBanned: Bool = false,
        testerGroup: String? = nil
    ) -> AdminUserResponse {
        AdminUserResponse(
            id: UUID(), auth0UserId: subject, email: email, alias: alias,
            plan: plan, isPremium: isGold, isGold: isGold,
            isSecret: isSecret, isAdmin: isAdmin,
            adminPlanOverride: nil, appleSubscriptionActive: false,
            appleSubscriptionProductId: nil, appleSubscriptionExpiresAt: nil,
            testerGroup: testerGroup, appVersionLabel: nil, notes: nil,
            isBanned: isBanned, createdAt: "2026-01-01T00:00:00Z",
            updatedAt: "2026-01-01T00:00:00Z"
        )
    }
}
