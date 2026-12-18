import XCTest
@testable import ChaseINGreenAuthorization

final class SubscriptionAccountPresentationTests: XCTestCase {
    func testEveryPurchaseGateExplainsWhyWithoutEnablingPurchase() throws {
        var p = SubscriptionAccountPresentation()
        try p.accept(plan: "free", gold: false, admin: false, secret: false, banned: false)
        func reason(_ blocked: String? = nil) -> String? {
            p.purchaseBlocker(signedIn: blocked != "signedIn", currentSession: blocked != "session",
                checking: blocked == "checking", purchasing: blocked == "purchasing",
                restoring: blocked == "restoring", pending: blocked == "pending",
                awaitingDelivery: blocked == "delivery", conflictingEvidence: blocked == "conflict",
                contextReady: blocked != "context", localGold: blocked == "localGold")
        }
        // Both products use the identical ordinary Free policy, with no Admin/test allowlist.
        for _ in AppleSubscriptionContract.productIDs { XCTAssertNil(reason()) }
        for gate in ["signedIn", "session", "checking", "purchasing", "restoring", "pending", "delivery", "conflict", "context", "localGold"] {
            XCTAssertFalse(try XCTUnwrap(reason(gate)).isEmpty, gate)
        }
        p.fail()
        XCTAssertNotNil(reason())
        try p.accept(plan: "gold", gold: true, admin: false, secret: false, banned: false)
        XCTAssertTrue(try XCTUnwrap(reason()).contains("already active"))
        try p.accept(plan: "free", gold: false, admin: false, secret: false, banned: true)
        XCTAssertTrue(try XCTUnwrap(reason()).contains("restricted"))
        try p.accept(plan: "admin", gold: true, admin: true, secret: true, banned: false)
        XCTAssertTrue(try XCTUnwrap(reason()).contains("Internal"))
    }

    func testLoadingAndFailureNeverManufactureFree() {
        var p = SubscriptionAccountPresentation()
        XCTAssertEqual(p.title, "Current Plan: Checking…")
        p.fail()
        XCTAssertEqual(p.title, "Current Plan: Unavailable")
        XCTAssertFalse(p.mayPurchase(contextReady: true, localGold: false))
    }
    func testVerifiedFreeAndPurchaseReadinessAreSeparate() throws {
        var p = SubscriptionAccountPresentation()
        try p.accept(plan: "free", gold: false, admin: false, secret: false, banned: false)
        XCTAssertEqual(p.title, "Current Plan: Free")
        XCTAssertFalse(p.mayPurchase(contextReady: false, localGold: false))
        XCTAssertTrue(p.mayPurchase(contextReady: true, localGold: false))
        XCTAssertFalse(p.mayPurchase(contextReady: true, localGold: true))
    }
    func testMonthlyAndYearlyVerifiedGoldDoNotInviteDuplicatePurchase() throws {
        for _ in AppleSubscriptionContract.productIDs {
            var p = SubscriptionAccountPresentation()
            try p.accept(plan: "gold", gold: true, admin: false, secret: false, banned: false)
            XCTAssertEqual(p.title, "Current Plan: Gold")
            XCTAssertFalse(p.mayPurchase(contextReady: true, localGold: false))
            XCTAssertFalse(p.lastVerified!.internalAccess)
        }
    }
    func testUnavailablePreservesLastVerifiedGoldWithoutGrantingAccess() throws {
        var p = SubscriptionAccountPresentation()
        try p.accept(plan: "gold", gold: true, admin: false, secret: false, banned: false)
        p.begin(); p.fail()
        XCTAssertEqual(p.title, "Last verified: Gold")
        XCTAssertFalse(p.current)
        XCTAssertFalse(p.mayPurchase(contextReady: true, localGold: false))
    }
    func testAuthoritativeExpiryReplacesCachedGold() throws {
        var p = SubscriptionAccountPresentation()
        try p.accept(plan: "gold", gold: true, admin: false, secret: false, banned: false)
        p.begin()
        try p.accept(plan: "free", gold: false, admin: false, secret: false, banned: false)
        XCTAssertEqual(p.title, "Current Plan: Free")
    }
    func testRestoreAndAuthoritativeGoldReplaceCachedFree() throws {
        var p = SubscriptionAccountPresentation()
        try p.accept(plan: "free", gold: false, admin: false, secret: false, banned: false)
        p.begin()
        try p.accept(plan: "gold", gold: true, admin: false, secret: false, banned: false)
        XCTAssertEqual(p.title, "Current Plan: Gold")
    }
    func testInternalAuthorityDoesNotClaimApplePurchase() throws {
        var p = SubscriptionAccountPresentation()
        try p.accept(plan: "admin", gold: true, admin: true, secret: true, banned: false)
        XCTAssertEqual(p.title, "Current Plan: Internal access — Admin")
        XCTAssertTrue(p.explanation.contains("not proof of a paid Apple subscription"))
        XCTAssertFalse(p.mayPurchase(contextReady: true, localGold: false))
        try p.accept(plan: "free", gold: false, admin: false, secret: true, banned: false)
        XCTAssertEqual(p.title, "Current Plan: Internal access — Secret")
        XCTAssertTrue(p.explanation.contains("does not currently grant Gold"))
    }
    func testMissingMalformedAndContradictoryPlanAreExplicitlyUnavailable() {
        for plan: String? in [nil, "", "garbage", "gold"] {
            var p = SubscriptionAccountPresentation()
            XCTAssertThrowsError(try p.accept(plan: plan, gold: false, admin: false, secret: false, banned: false))
            XCTAssertEqual(p.title, "Current Plan: Unavailable")
        }
    }
    func testBannedAccountCannotPurchaseItsWayOut() throws {
        var p = SubscriptionAccountPresentation()
        try p.accept(plan: "gold", gold: true, admin: false, secret: false, banned: true)
        XCTAssertFalse(p.mayPurchase(contextReady: true, localGold: false))
        XCTAssertEqual(p.title, "Current Plan: Account access restricted")
    }
    func testGoldCapabilitiesNeverImplyInternalAuthority() {
        let p = SessionCapabilityProfile(plan: "gold", isGold: true, isSecret: false, isAdmin: false, isBanned: false)
        XCTAssertTrue(p.hasGold)
        XCTAssertFalse(p.canAccessBatCave)
    }
}
