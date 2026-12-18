//
//  SubscriptionManager.swift
//  ChaseINGreen
//
//  Created by Otis Young on 6/24/26.
//

import Foundation
import OSLog
import StoreKit
import CryptoKit

@MainActor
final class SubscriptionManager: ObservableObject {
    static let shared = SubscriptionManager()
    private let diagnostics = Logger(subsystem: "com.APLDEVO.ChaseINGreen", category: "Gold")

    func recordPaywallOpened() {
        diagnostics.notice("gold_paywall_opened")
        guard !didCheckAppStoreEnvironment else { return }
        didCheckAppStoreEnvironment = true
        environmentCheck = Task {
            do {
                if case .verified(let appTransaction) = try await AppTransaction.shared {
                    verifiedSandbox = appTransaction.environment == .sandbox
                    diagnostics.notice("gold_app_store_environment environment=\(appTransaction.environment.rawValue, privacy: .public)")
                } else {
                    didCheckAppStoreEnvironment = false
                    diagnostics.notice("gold_app_store_environment_unverified")
                }
            } catch {
                didCheckAppStoreEnvironment = false
                diagnostics.notice("gold_app_store_environment_unavailable")
            }
        }
    }

    func recordProfileCheck(_ result: String) {
        diagnostics.notice("gold_profile_check result=\(result, privacy: .public)")
    }

    func recordPaywallScene(_ phase: String) {
        diagnostics.notice("gold_paywall_scene phase=\(phase, privacy: .public)")
    }

    let goldMonthlyID = AppleSubscriptionContract.monthlyProductID
    let goldYearlyID = AppleSubscriptionContract.yearlyProductID

    private let alternateGoldProductIDs: Set<String> = [
        "com.apldevo.chaseingreen.gold.monthly",
        "com.apldevo.chaseingreen.gold.yearly",
        "com.oes.chaseingreen.gold.monthly",
        "com.oes.chaseingreen.gold.yearly",
    ]

    private let legacyGoldEntitlementIDs: Set<String> = [
        "chaseingreen_premium_monthly",
        "chaseingreen_premium_yearly",
        "com.oes.chaseingreen.premium.monthly",
        "com.oes.chaseingreen.premium.yearly",
    ]

    @Published private(set) var products: [Product] = []
    @Published private(set) var purchasedProductIDs: Set<String> = []
    @Published private(set) var isLoadingProducts = false
    @Published private(set) var isPurchasing = false
    @Published private(set) var isRestoring = false
    @Published private(set) var lastErrorMessage: String?
    @Published private(set) var productLoadMessage: String?
    @Published private(set) var purchaseContextReady = false
    @Published private(set) var hasConflictingPurchaseEvidence = false
    @Published private(set) var canRetryEntitlementVerification = false
    private(set) var readinessFailureIsTransient = false
    @Published private(set) var appleEvidenceMessage = "Apple subscription: Not yet verified"
    @Published private(set) var awaitingDelivery = false
    @Published private(set) var purchasePending = false
    @Published private(set) var purchaseProgress: String?

    private var appAccountToken: UUID?
    private var accountGeneration: UInt64?
    private var operationGate = SubscriptionOperationGate()
    private var entitlementSyncTask: Task<Void, Never>?
    private var entitlementSyncGeneration: UInt64?
    private var lastDelivery: (proof: SHA256.Digest, result: AppleEntitlementPolicy.Delivery)?
    @Published private var verifiedSandbox = false
    @Published private var purchaseContext: AppleSubscriptionContract.ContextResponse?
    private var environmentCheck: Task<Void, Never>?
    private var didCheckAppStoreEnvironment = false

    var enrollmentNotice: String? {
        guard accountGeneration == AuthSessionCoordinator.shared.sessionGeneration else { return nil }
        return purchaseContext?.enrollmentNotice(verifiedSandbox: verifiedSandbox)
    }
    private var reconciliationBackoff = SubscriptionReconciliationBackoff()

    func resetForAccountChange() {
        reconciliationBackoff.clear()
        purchaseContext = nil
        appAccountToken = nil
        accountGeneration = nil
        purchasedProductIDs = []
        purchaseContextReady = false
        hasConflictingPurchaseEvidence = false
        canRetryEntitlementVerification = false
        readinessFailureIsTransient = false
        appleEvidenceMessage = "Apple subscription: Not yet verified"
        lastErrorMessage = nil
        awaitingDelivery = false
        purchasePending = false
        purchaseProgress = nil
        lastDelivery = nil
    }

    private func prepareAccount(accessToken: String) async throws {
        purchaseContextReady = false
        diagnostics.notice("gold_purchase_context_requested")
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        let data = try await APIService.shared.sendRequest(
            path: AppleSubscriptionContract.contextPath, method: "GET",
            accessToken: accessToken, label: "appleSubscriptionContext",
            expectedAuthGeneration: generation)
        let context: AppleSubscriptionContract.ContextResponse
        do {
            context = try JSONDecoder().decode(AppleSubscriptionContract.ContextResponse.self, from: data)
        } catch {
            throw AppleEntitlementPolicy.CheckFailure.invalidBinding
        }
        guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { throw CancellationError() }
        if appAccountToken != context.app_account_token { purchasedProductIDs = [] }
        purchaseContext = context
        appAccountToken = context.app_account_token
        accountGeneration = generation
        purchaseContextReady = true
        diagnostics.notice("gold_purchase_context_verified")
    }

    private func accepts(_ transaction: Transaction) -> Bool {
        guard let generation = accountGeneration,
              AuthSessionCoordinator.shared.isCurrentSession(generation) else { return false }
        return recognizedGoldEntitlementIDs.contains(transaction.productID)
            && AppleEntitlementPolicy.accepts(
                verified: true, revoked: transaction.revocationDate != nil,
                expiration: transaction.expirationDate, transactionAccount: transaction.appAccountToken,
                signedInAccount: appAccountToken)
    }

    private func owns(_ transaction: Transaction) -> Bool {
        guard accountGeneration == AuthSessionCoordinator.shared.sessionGeneration,
              let appAccountToken else { return false }
        return recognizedGoldEntitlementIDs.contains(transaction.productID)
            && transaction.appAccountToken == appAccountToken
    }

    private var transactionUpdatesTask: Task<Void, Never>?

    private init() {
        transactionUpdatesTask = listenForTransactionUpdates()
    }

    deinit {
        transactionUpdatesTask?.cancel()
    }

    var productIDs: [String] {
        AppleSubscriptionContract.productIDs
    }

    private var recognizedGoldEntitlementIDs: Set<String> {
        Set(productIDs)
            .union(alternateGoldProductIDs)
            .union(legacyGoldEntitlementIDs)
    }

    var premiumProducts: [Product] {
        []
    }


    var goldProducts: [Product] {
        products
            .filter { productIDs.contains($0.id) }
            .sorted { lhs, rhs in
                let lhsPeriod = lhs.subscription?.subscriptionPeriod
                let rhsPeriod = rhs.subscription?.subscriptionPeriod

                if lhsPeriod?.unit == .month && rhsPeriod?.unit == .year {
                    return true
                }

                if lhsPeriod?.unit == .year && rhsPeriod?.unit == .month {
                    return false
                }

                return lhs.price < rhs.price
            }
    }

    var missingGoldProductIDs: [String] {
        let loaded = Set(products.map(\.id))
        return productIDs.filter { !loaded.contains($0) }
    }

    var hasPremium: Bool {
        hasGold
    }

    var hasGold: Bool {
        !purchasedProductIDs.isDisjoint(
            with: recognizedGoldEntitlementIDs
        )
    }

    var currentPlanName: String {
        if hasGold { return "Gold" }
        return "Free"
    }

    func loadProducts() async {
        guard !isLoadingProducts else { return }
        isLoadingProducts = true
        productLoadMessage = nil
        defer { isLoadingProducts = false }

        do {
            let loadedProducts = try await Product.products(for: productIDs)

            products = loadedProducts.sorted { $0.price < $1.price }
            diagnostics.notice("gold_products_loaded count=\(loadedProducts.count, privacy: .public)")

            if !missingGoldProductIDs.isEmpty {
                productLoadMessage = "The App Store did not return all Gold subscriptions. Try loading them again."
            }
        } catch {
            products = []
            productLoadMessage = "Gold subscriptions could not be loaded from the App Store."
            diagnostics.notice("gold_products_load_failed")
        }
    }

    func refreshPurchasedProducts() async {
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        guard accountGeneration == generation, appAccountToken != nil else {
            appleEvidenceMessage = "Apple subscription: Verification unavailable"
            return
        }
        var purchased = Set<String>()
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, accepts(transaction) else { continue }
            purchased.insert(transaction.productID)
        }
        guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
        purchasedProductIDs = purchased
        appleEvidenceMessage = purchased.isEmpty
            ? "Apple subscription: No verified account-bound entitlement found on this device"
            : "Apple subscription: Verified on this device; server verification required"
    }

    func purchase(_ product: Product, accessToken: String?) async -> Bool {
        guard !awaitingDelivery, !purchasePending, !hasConflictingPurchaseEvidence else { return false }
        guard operationGate.begin("purchase") else { return false }
        diagnostics.notice("gold_purchase_tapped")
        isPurchasing = true
        lastErrorMessage = nil
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        purchaseProgress = "Checking account eligibility"
        defer {
            isPurchasing = false
            purchaseProgress = nil
            operationGate.finish("purchase")
        }

        let result: Product.PurchaseResult
        do {
            guard let accessToken else { throw CancellationError() }
            try await prepareAccount(accessToken: accessToken)
        } catch {
            if AuthSessionCoordinator.shared.isCurrentSession(generation) {
                diagnostics.notice("gold_purchase_preflight_failed")
                lastErrorMessage = checkFailure(error).message
            }
            return false
        }
        await environmentCheck?.value
        guard AuthSessionCoordinator.shared.isCurrentSession(generation), let appAccountToken,
              !awaitingDelivery, !purchasePending, !hasConflictingPurchaseEvidence else { return false }
        if let enrollmentNotice {
            lastErrorMessage = enrollmentNotice
            return false
        }
        do {
            purchaseProgress = "Connecting to App Store"
            diagnostics.notice("gold_purchase_initiated")
            result = try await product.purchase(options: [.appAccountToken(appAccountToken)])
        } catch {
            if AuthSessionCoordinator.shared.isCurrentSession(generation) {
                diagnostics.notice("gold_purchase_failed reason=storekit")
                lastErrorMessage = "The App Store could not complete the purchase. Check your Apple Account sign-in and subscriptions."
            }
            return false
        }
        guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return false }

        purchaseProgress = "Processing purchase"
        do {
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    diagnostics.notice("gold_purchase_failed reason=verification")
                    lastErrorMessage = "Apple could not verify this purchase. Check your App Store subscriptions before trying again."
                    return false
                }

                guard accepts(transaction) else {
                    diagnostics.notice("gold_purchase_failed reason=account_match")
                    lastErrorMessage = "This purchase could not be matched to your ChaseINGreen account. Sign in to the account you used to subscribe."
                    return false
                }
                diagnostics.notice("gold_transaction_verified environment=\(transaction.environment.rawValue, privacy: .public)")
                awaitingDelivery = true
                purchaseProgress = "Verifying Gold with ChaseINGreen"
                if let accessToken {
                    await syncEntitlementsWithServer(accessToken: accessToken, submittedPurchase: verification)
                }
                guard AuthSessionCoordinator.shared.isCurrentSession(generation),
                      owns(transaction), let lastDelivery else { return false }
                return lastDelivery.proof == SHA256.hash(data: Data(verification.jwsRepresentation.utf8))
                    && lastDelivery.result == .active && !awaitingDelivery

            case .userCancelled:
                diagnostics.notice("gold_purchase_cancelled")
                return false

            case .pending:
                diagnostics.notice("gold_purchase_pending")
                purchasePending = true
                appleEvidenceMessage = "Purchase pending with Apple"

            @unknown default:
                diagnostics.notice("gold_purchase_failed reason=unknown_result")
                lastErrorMessage = "Purchase did not complete."
            }
        }
        return false
    }

    func restorePurchases() async -> Bool {
        guard operationGate.begin("restore") else { return false }
        diagnostics.notice("gold_restore_started")
        isRestoring = true
        lastErrorMessage = nil
        defer { isRestoring = false; operationGate.finish("restore") }

        do {
            try await AppStore.sync()
            await refreshPurchasedProducts()
            if hasGold {
                diagnostics.notice("gold_restore_device_entitlement_found")
            }
            return true
        } catch {
            lastErrorMessage = "The App Store could not restore purchases: \(error.localizedDescription)"
            diagnostics.notice("gold_restore_failed")
            return false
        }
    }

    func recoverUnfinishedPurchases() async {
        guard !isPurchasing, !isRestoring, entitlementSyncTask == nil,
              let token = AuthSessionCoordinator.shared.currentAccessToken else { return }
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        for await result in Transaction.unfinished {
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            guard case .verified(let transaction) = result,
                  recognizedGoldEntitlementIDs.contains(transaction.productID) else { continue }
            await syncEntitlementsWithServer(accessToken: token)
            return
        }
    }

    func syncEntitlementsWithServer(accessToken: String?,
                                   submittedPurchase: VerificationResult<Transaction>? = nil,
                                   readinessOnly: Bool = false, explicitRetry: Bool = false) async {
        let generation = AuthSessionCoordinator.shared.sessionGeneration
        if let entitlementSyncTask, entitlementSyncGeneration == generation {
            diagnostics.notice("gold_entitlement_sync_joined")
            await entitlementSyncTask.value
            if (submittedPurchase != nil || explicitRetry), AuthSessionCoordinator.shared.isCurrentSession(generation) {
                await syncEntitlementsWithServer(accessToken: accessToken, submittedPurchase: submittedPurchase, explicitRetry: explicitRetry)
            }
            return
        }
        let task = Task<Void, Never> { [weak self] in
            guard let self else { return }
            defer {
                if self.entitlementSyncGeneration == generation {
                    self.entitlementSyncTask = nil
                    self.entitlementSyncGeneration = nil
                }
            }
            await self.performEntitlementSync(accessToken: accessToken, generation: generation,
                                              submittedPurchase: submittedPurchase, readinessOnly: readinessOnly, explicitRetry: explicitRetry)
        }
        entitlementSyncTask = task
        entitlementSyncGeneration = generation
        await task.value
    }

    private func performEntitlementSync(accessToken: String?, generation: UInt64,
                                        submittedPurchase: VerificationResult<Transaction>?,
                                        readinessOnly: Bool, explicitRetry: Bool) async {
        guard AuthSessionCoordinator.shared.sessionGeneration == generation else { return }
        guard let accessToken, !accessToken.isEmpty else {
            resetForAccountChange()
            return
        }
        diagnostics.notice("gold_entitlement_sync_started")
        canRetryEntitlementVerification = false
        readinessFailureIsTransient = false
        do {
            try await prepareAccount(accessToken: accessToken)
            var unfinished: [UInt64: Transaction] = [:]
            var candidate: (Transaction, String)?
            var otherEvidence: AppleEntitlementPolicy.PurchaseEvidence = .none
            var activeOwnedProducts = Set<String>()
            func consider(_ result: VerificationResult<Transaction>, needsFinish: Bool) {
                guard case .verified(let transaction) = result else {
                    if case .unverified(let transaction, _) = result,
                       otherEvidence == .none, recognizedGoldEntitlementIDs.contains(transaction.productID) {
                        otherEvidence = .unverified
                    }
                    return
                }
                guard recognizedGoldEntitlementIDs.contains(transaction.productID) else { return }
                let evidence = AppleEntitlementPolicy.PurchaseEvidence.classify(verified: true,
                    currentlyActive: transaction.revocationDate == nil && (transaction.expirationDate ?? .distantPast) > Date(),
                    transactionAccount: transaction.appAccountToken, signedInAccount: appAccountToken)
                if evidence == .bindingConflict { otherEvidence = evidence }
                guard owns(transaction) else { return }
                if evidence == .activeBound { activeOwnedProducts.insert(transaction.productID) }
                if needsFinish { unfinished[transaction.id] = transaction }
                guard let selected = candidate?.0 else {
                    candidate = (transaction, result.jwsRepresentation)
                    return
                }
                let priority = (transaction.environment == .production ? 1 : 0,
                                accepts(transaction) ? 1 : 0, transaction.purchaseDate, transaction.id)
                let selectedPriority = (selected.environment == .production ? 1 : 0,
                                        accepts(selected) ? 1 : 0, selected.purchaseDate, selected.id)
                if priority > selectedPriority {
                    candidate = (transaction, result.jwsRepresentation)
                }
            }
            if let submittedPurchase { consider(submittedPurchase, needsFinish: true) }
            for await result in Transaction.unfinished { consider(result, needsFinish: true) }
            for await result in Transaction.currentEntitlements { consider(result, needsFinish: false) }
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            hasConflictingPurchaseEvidence = otherEvidence.blocksPurchase
            purchasedProductIDs = activeOwnedProducts
            guard let (transaction, signedTransaction) = candidate else {
                await refreshPurchasedProducts()
                guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
                if awaitingDelivery {
                    canRetryEntitlementVerification = true
                    readinessFailureIsTransient = true
                    appleEvidenceMessage = "Your purchase is still being verified"
                } else if otherEvidence == .bindingConflict {
                    canRetryEntitlementVerification = true
                    appleEvidenceMessage = "This Apple subscription is linked to a different ChaseINGreen account or has no account binding."
                } else if otherEvidence == .unverified {
                    canRetryEntitlementVerification = true
                    appleEvidenceMessage = "Apple could not verify an existing subscription. Retry verification or restore purchases."
                } else {
                    appleEvidenceMessage = "No existing Apple Gold subscription found"
                    lastErrorMessage = nil
                }
                return
            }
            // StoreKit can update revocation evidence without changing a transaction ID.
            let proof = SHA256.hash(data: Data(signedTransaction.utf8))
            if lastDelivery?.proof == proof, lastDelivery?.result == .active,
               accepts(transaction), !explicitRetry,
               (submittedPurchase != nil && unfinished.count <= 1 || readinessOnly && unfinished.isEmpty) {
                awaitingDelivery = false
                purchasePending = false
                return
            }
            let reconciliationKey = String(generation) + "-" + Data(proof).base64EncodedString()
            guard reconciliationBackoff.shouldAttempt(key: reconciliationKey, explicitRetry: explicitRetry) else {
                diagnostics.notice("gold_reconciliation_deferred reason=unchanged_rejection")
                return
            }
            lastDelivery = nil
            awaitingDelivery = accepts(transaction)
            if awaitingDelivery {
                purchasePending = false
                appleEvidenceMessage = "Checking your existing Apple purchase — Gold is not yet activated"
            }
            let body = try JSONEncoder().encode(AppleSubscriptionContract.SyncRequest(signed_transaction: signedTransaction))
            let data = try await APIService.shared.sendRequest(
                path: AppleSubscriptionContract.syncPath, method: "POST", accessToken: accessToken,
                body: body, label: "syncAppleSubscription", expectedAuthGeneration: generation)
            let response = try JSONDecoder().decode(AppleSubscriptionContract.SyncResponse.self, from: data)
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            let delivery = AppleEntitlementPolicy.delivery(for: response,
                transactionEnvironment: transaction.environment.rawValue, sameSession: owns(transaction),
                locallyActive: accepts(transaction))
            guard delivery != .retry else {
                let reason = response.subscription.status == "rejected" ? "rejected" : "unavailable"
                diagnostics.notice("gold_receipt_verification_outcome reason=\(reason, privacy: .public)")
                canRetryEntitlementVerification = true
                readinessFailureIsTransient = response.subscription.failureIsTransient
                if !readinessFailureIsTransient { reconciliationBackoff.rejected(key: reconciliationKey) }
                appleEvidenceMessage = awaitingDelivery
                    ? "Unable to verify purchase — retry verification"
                    : "No active purchase found. Previous Apple subscription could not be verified."
                lastErrorMessage = response.subscription.reason_code != nil
                    ? response.subscription.failureMessage
                    : reason == "rejected"
                    ? "ChaseINGreen could not accept this Apple transaction for the current account or store environment."
                    : "Apple verification is unavailable. Use Retry Verification to check the purchase."
                return
            }

            // The server verified the Apple chain and committed the account state.
            // StoreKit retains unfinished evidence if the app stops before this point.
            for item in unfinished.values where item.originalID == transaction.originalID
                && item.environment == transaction.environment {
                guard AuthSessionCoordinator.shared.isCurrentSession(generation), owns(item) else { return }
                await item.finish()
                diagnostics.notice("gold_transaction_finished source=server_ack")
            }
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            reconciliationBackoff.clear()
            lastDelivery = (proof, delivery)
            awaitingDelivery = false
            purchasePending = false
            lastErrorMessage = nil
            await refreshPurchasedProducts()
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            if delivery == .active && transaction.environment == .production {
                diagnostics.notice("gold_server_entitlement_verified environment=production")
                appleEvidenceMessage = "Gold activated"
            } else if delivery == .active {
                diagnostics.notice("gold_server_entitlement_verified environment=sandbox")
                appleEvidenceMessage = "Gold activated in Apple sandbox"
            } else {
                diagnostics.notice("gold_server_entitlement_inactive")
                appleEvidenceMessage = "Apple reports no active Gold subscription for this account"
            }
        } catch {
            guard AuthSessionCoordinator.shared.isCurrentSession(generation) else { return }
            let failure = checkFailure(error)
            readinessFailureIsTransient = failure.isTransient
            diagnostics.notice("gold_entitlement_sync_failed reason=\(failure.rawValue, privacy: .public)")
            if failure == .authentication || failure == .accessDenied || failure == .accountMissing {
                purchaseContextReady = false
            }
            canRetryEntitlementVerification = true
            appleEvidenceMessage = awaitingDelivery
                ? "Unable to verify purchase — retry verification"
                : "Apple subscription verification is unavailable"
            lastErrorMessage = failure.message
        }
    }

    private func checkFailure(_ error: Error) -> AppleEntitlementPolicy.CheckFailure {
        (error as? AppleEntitlementPolicy.CheckFailure) ?? .classify(error)
    }

    private func listenForTransactionUpdates() -> Task<Void, Never> {
        Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                guard case .verified(let transaction) = result else {
                    self.diagnostics.notice("gold_transaction_update_unverified")
                    continue
                }
                guard self.recognizedGoldEntitlementIDs.contains(transaction.productID) else { continue }
                self.diagnostics.notice("gold_transaction_update_verified environment=\(transaction.environment.rawValue, privacy: .public)")

                if let token = AuthSessionCoordinator.shared.currentAccessToken {
                    await self.syncEntitlementsWithServer(accessToken: token, submittedPurchase: result)
                }
            }
        }
    }
}
