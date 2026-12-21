import XCTest
@testable import ChaseINGreenAuthorization

final class AppleEntitlementPolicyTests: XCTestCase {
    func testRejectedTransactionDoesNotLoopOrInviteDuplicatePurchase() {
        var backoff = SubscriptionReconciliationBackoff()
        let now = Date(timeIntervalSince1970: 1000)
        let key = "owner-generation:Sandbox:transaction"
        backoff.rejected(key: key, now: now)
        for seconds in [0.0, 3, 15, 60, 899] {
            XCTAssertFalse(backoff.shouldAttempt(key: key, explicitRetry: false, now: now.addingTimeInterval(seconds)))
        }
        XCTAssertTrue(backoff.shouldAttempt(key: key, explicitRetry: false, now: now.addingTimeInterval(900)))
        XCTAssertTrue(backoff.shouldAttempt(key: key, explicitRetry: true, now: now))
        XCTAssertTrue(backoff.shouldAttempt(key: "new-owner:Sandbox:transaction", explicitRetry: false, now: now))
        XCTAssertTrue(backoff.shouldAttempt(key: "owner-generation:Production:new-transaction", explicitRetry: false, now: now))
        backoff.clear()
        XCTAssertTrue(backoff.shouldAttempt(key: key, explicitRetry: false, now: now))
    }

    func testSandboxEnrollmentIsAdvisoryAndNeverRestrictsProduction() throws {
        let token = UUID()
        for enrollment in [nil, true, false] as [Bool?] {
            var json: [String: Any] = ["app_account_token": token.uuidString]
            if let enrollment { json["sandbox_enrolled"] = enrollment }
            let data = try JSONSerialization.data(withJSONObject: json)
            let context = try JSONDecoder().decode(AppleSubscriptionContract.ContextResponse.self, from: data)
            XCTAssertEqual(context.app_account_token, token)
            XCTAssertNil(context.enrollmentNotice(verifiedSandbox: false))
            XCTAssertEqual(context.enrollmentNotice(verifiedSandbox: true) != nil, enrollment == false)
        }
    }

    func testSandboxPolicyFailureIsVisibleAndDoesNotTriggerFastRetryOrDelivery() throws {
        let data = Data(#"{"success":false,"is_gold":false,"subscription":{"status":"rejected","environment":null,"reason_code":"sandbox_not_authorized"}}"#.utf8)
        let response = try JSONDecoder().decode(AppleSubscriptionContract.SyncResponse.self, from: data)
        XCTAssertTrue(response.subscription.failureMessage.contains("TestFlight"))
        XCTAssertFalse(response.subscription.failureIsTransient)
        XCTAssertEqual(AppleEntitlementPolicy.delivery(for: response, transactionEnvironment: "Sandbox",
                                                       sameSession: true, locallyActive: true), .retry)
    }

    func testLegacyFailureResponseStillDecodesAndTransientRecoveryRemainsAvailable() throws {
        let data = Data(#"{"success":false,"subscription":{"status":"verification_unavailable","environment":null}}"#.utf8)
        let response = try JSONDecoder().decode(AppleSubscriptionContract.SyncResponse.self, from: data)
        XCTAssertNil(response.subscription.reason_code)
        XCTAssertTrue(response.subscription.failureIsTransient)
    }

    func testServerConfigurationFailureDoesNotPromptRepurchase() {
        let status = AppleSubscriptionContract.SyncResponse.SubscriptionStatus(
            status: "verification_unavailable", environment: nil, reason_code: "apple_server_credentials_rejected")
        XCTAssertFalse(status.failureIsTransient)
        XCTAssertTrue(status.failureMessage.contains("do not purchase again"))
    }

    func testReadinessRetriesAreBoundedAndSuccessResetsBackoff() {
        var cadence = AppleEntitlementPolicy.ReadinessCadence()
        XCTAssertEqual(cadence.nextDelay(transientFailure: true), .seconds(3))
        XCTAssertEqual(cadence.nextDelay(transientFailure: true), .seconds(15))
        XCTAssertEqual(cadence.nextDelay(transientFailure: true), .seconds(60))
        XCTAssertEqual(cadence.nextDelay(transientFailure: true), .seconds(900))
        XCTAssertEqual(cadence.nextDelay(transientFailure: true), .seconds(900))
        XCTAssertEqual(cadence.nextDelay(transientFailure: false), .seconds(900))
        XCTAssertEqual(cadence.nextDelay(transientFailure: true), .seconds(3))
    }

    func testOnlyTransientReadinessFailuresReceiveFastRetries() {
        typealias Failure = AppleEntitlementPolicy.CheckFailure
        XCTAssertTrue(Failure.network.isTransient)
        XCTAssertTrue(Failure.service.isTransient)
        for failure in [Failure.authentication, .accessDenied, .accountMissing, .invalidBinding, .invalidResponse] {
            XCTAssertFalse(failure.isTransient)
        }
    }

    func testYearlySavingsUsesStorefrontPrices() {
        XCTAssertEqual(AppleSubscriptionContract.yearlySavings(monthly: Decimal(1499) / 100,
                                                               yearly: Decimal(14999) / 100),
                       Decimal(2989) / 100)
        XCTAssertNil(AppleSubscriptionContract.yearlySavings(monthly: 10, yearly: 120))
        XCTAssertNil(AppleSubscriptionContract.yearlySavings(monthly: 10, yearly: 130))
        XCTAssertNil(AppleSubscriptionContract.yearlySavings(monthly: 0, yearly: 100))
    }

    private let owner = UUID()
    private func accepts(verified: Bool = true, revoked: Bool = false,
                         expiration: Date? = Date().addingTimeInterval(3600), account: UUID?) -> Bool {
        AppleEntitlementPolicy.accepts(verified: verified, revoked: revoked, expiration: expiration,
                                      transactionAccount: account, signedInAccount: owner)
    }
    func testVerifiedBoundPurchaseAndRestore() { XCTAssertTrue(accepts(account: owner)) }
    func testAccountSwitchCannotInheritPurchase() { XCTAssertFalse(accepts(account: UUID())) }
    func testLegacyUnboundRestoreCannotGrant() { XCTAssertFalse(accepts(account: nil)) }
    func testUnverifiedCancelledPendingDoNotGrant() {
        XCTAssertFalse(accepts(verified: false, account: owner))
        XCTAssertFalse(accepts(expiration: nil, account: owner))
    }
    func testExpiredAndRevokedDoNotGrant() {
        XCTAssertFalse(accepts(revoked: true, account: owner))
        XCTAssertFalse(accepts(expiration: .distantPast, account: owner))
    }
    func testLogoutAndAccountChangeRejectInFlightResults() {
        var epoch = EntitlementSessionEpoch()
        let goldUserRequest = epoch.generation
        epoch.advance() // logout
        XCTAssertFalse(epoch.accepts(goldUserRequest))
        epoch.advance() // Free user login
        XCTAssertFalse(epoch.accepts(goldUserRequest))
        XCTAssertTrue(epoch.accepts(epoch.generation))
    }
    func testCachedGoldCannotReplaceServerVerification() {
        XCTAssertFalse(AppleEntitlementPolicy.showsGold(serverVerified: false, serverGold: true))
        XCTAssertFalse(AppleEntitlementPolicy.showsGold(serverVerified: true, serverGold: false))
        XCTAssertTrue(AppleEntitlementPolicy.showsGold(serverVerified: true, serverGold: true))
    }
    func testSubscriptionOperationsCannotOverlap() {
        var gate = SubscriptionOperationGate()
        XCTAssertTrue(gate.begin("purchase"))
        XCTAssertFalse(gate.begin("purchase"))
        XCTAssertFalse(gate.begin("restore"))
        gate.finish("restore")
        XCTAssertFalse(gate.begin("restore"))
        gate.finish("purchase")
        XCTAssertTrue(gate.begin("restore"))
    }

    func testBuild13SubscriptionContractMatchesBackendRoutesAndApprovedProducts() throws {
        XCTAssertEqual(AppleSubscriptionContract.contextPath, "/me/apple-subscription/context")
        XCTAssertEqual(AppleSubscriptionContract.syncPath, "/me/apple-subscription/sync")
        XCTAssertEqual(AppleSubscriptionContract.profilePath, "/me")
        XCTAssertEqual(AppleSubscriptionContract.productIDs, [
            "chaseingreen_gold_monthly", "chaseingreen_gold_yearly"
        ])
        let token = UUID()
        let context = try JSONDecoder().decode(
            AppleSubscriptionContract.ContextResponse.self,
            from: Data("{\"app_account_token\":\"\(token.uuidString)\"}".utf8)
        )
        XCTAssertEqual(context.app_account_token, token)
        let sync = try JSONDecoder().decode(
            AppleSubscriptionContract.SyncResponse.self,
            from: Data("{\"success\":true,\"subscription\":{\"status\":\"active\",\"environment\":\"Production\"}}".utf8)
        )
        XCTAssertTrue(sync.success)
        XCTAssertEqual(sync.subscription.status, "active")
    }

    func testSyncRequestContainsOnlySignedTransactionEvidence() throws {
        let data = try JSONEncoder().encode(
            AppleSubscriptionContract.SyncRequest(signed_transaction: "signed-evidence")
        )
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object.keys.sorted(), ["signed_transaction"])
        XCTAssertEqual(object["signed_transaction"] as? String, "signed-evidence")
    }

    private func delivery(_ status: String, reported: String? = "Sandbox",
                          actual: String = "Sandbox", success: Bool = true,
                          gold: Bool? = true, sameSession: Bool = true,
                          locallyActive: Bool = true) -> AppleEntitlementPolicy.Delivery {
        let response = AppleSubscriptionContract.SyncResponse(success: success, is_gold: gold,
            subscription: .init(status: status, environment: reported, is_active: ["active","sandbox_active"].contains(status)))
        return AppleEntitlementPolicy.delivery(for: response, transactionEnvironment: actual,
                                               sameSession: sameSession, locallyActive: locallyActive)
    }

    func testInterruptedDeliveryRemainsUnfinishedUntilServerAcknowledgesIt() {
        XCTAssertEqual(delivery("verification_unavailable", success: false), .retry)
        XCTAssertEqual(delivery("sandbox_active", gold: nil), .retry)
        XCTAssertEqual(delivery("sandbox_active", gold: false), .retry)
        XCTAssertEqual(delivery("no_entitlement", gold: false), .retry)
        // Replaying the same server result after restart or Restore is idempotent.
        XCTAssertEqual(delivery("sandbox_active"), .active)
        XCTAssertEqual(delivery("sandbox_active"), .active)
    }

    func testDeliveryRequiresSameAccountSessionAndAppleEnvironment() {
        XCTAssertEqual(delivery("sandbox_active", sameSession: false), .retry)
        XCTAssertEqual(delivery("sandbox_active", actual: "Production"), .retry)
        XCTAssertEqual(delivery("active", reported: "Production", actual: "Production"), .active)
        XCTAssertEqual(delivery("active"), .retry)
        XCTAssertEqual(delivery("active", reported: nil, actual: "Production"), .retry)
        XCTAssertEqual(delivery("sandbox_active", reported: "Xcode", actual: "Xcode"), .retry)
    }

    func testContradictoryReceiptsStayUnfinished() {
        for active in [nil, false, true] as [Bool?] {
            let response = AppleSubscriptionContract.SyncResponse(success: true, is_gold: true,
                subscription: .init(status: active == true ? "revoked" : "active",
                                    environment: "Production", is_active: active))
            XCTAssertEqual(AppleEntitlementPolicy.delivery(for: response, transactionEnvironment: "Production",
                sameSession: true, locallyActive: true), .retry)
        }
    }

    func testExpirationAndRevocationAreTerminalWithoutGold() {
        XCTAssertEqual(delivery("inactive", gold: false), .inactive)
        XCTAssertEqual(delivery("revoked", gold: false), .inactive)
        XCTAssertEqual(delivery("no_entitlement", gold: false, locallyActive: false), .inactive)
        XCTAssertEqual(delivery("rejected", success: false, gold: false), .retry)
    }

    func testFreePurchaseCanResumeAfterContextRecoveryWithoutExistingEvidence() throws {
        var account = SubscriptionAccountPresentation()
        try account.accept(plan: "free", gold: false, admin: false, secret: false, banned: false)
        let expired = AppleEntitlementPolicy.PurchaseEvidence.classify(verified: true,
            currentlyActive: false, transactionAccount: owner, signedInAccount: owner)
        XCTAssertFalse(account.mayPurchase(contextReady: false, localGold: expired.blocksPurchase))
        XCTAssertTrue(account.mayPurchase(contextReady: true, localGold: expired.blocksPurchase))
    }

    func testAnExistingPurchaseRequiresBindingAndVerificationBeforeAnotherPurchase() {
        typealias Evidence = AppleEntitlementPolicy.PurchaseEvidence
        XCTAssertEqual(Evidence.classify(verified: true, currentlyActive: true,
            transactionAccount: nil, signedInAccount: owner), .bindingConflict)
        XCTAssertEqual(Evidence.classify(verified: true, currentlyActive: true,
            transactionAccount: UUID(), signedInAccount: owner), .bindingConflict)
        XCTAssertTrue(Evidence.classify(verified: true, currentlyActive: true,
            transactionAccount: owner, signedInAccount: owner).blocksPurchase)
        XCTAssertTrue(Evidence.classify(verified: false, currentlyActive: true,
            transactionAccount: owner, signedInAccount: owner).blocksPurchase)
    }

    func testReadinessFailuresDistinguishHTTPAndConnectionErrors() {
        typealias Failure = AppleEntitlementPolicy.CheckFailure
        XCTAssertEqual(Failure.classify(NSError(domain: "APIService", code: 401)), .authentication)
        XCTAssertEqual(Failure.classify(NSError(domain: "AuthSessionCoordinator", code: 401)), .authentication)
        XCTAssertEqual(Failure.classify(NSError(domain: "APIService", code: 403)), .accessDenied)
        XCTAssertEqual(Failure.classify(NSError(domain: "APIService", code: 404)), .accountMissing)
        XCTAssertEqual(Failure.classify(NSError(domain: "APIService", code: 503)), .service)
        XCTAssertEqual(Failure.classify(NSError(domain: "APIService", code: 422)), .invalidResponse)
        XCTAssertEqual(Failure.classify(URLError(.notConnectedToInternet)), .network)
    }
}
