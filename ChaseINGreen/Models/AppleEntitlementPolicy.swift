import Foundation

/// One typed contract shared by the StoreKit coordinator and deterministic tests.
/// These values mirror the authenticated FastAPI `/me` router; they grant no access.
enum AppleSubscriptionContract {
    static let contextPath = "/me/apple-subscription/context"
    static let syncPath = "/me/apple-subscription/sync"
    static let profilePath = "/me"
    static let monthlyProductID = "chaseingreen_gold_monthly"
    static let yearlyProductID = "chaseingreen_gold_yearly"
    static let productIDs = [monthlyProductID, yearlyProductID]

    static func yearlySavings(monthly: Decimal, yearly: Decimal) -> Decimal? {
        guard monthly > 0, yearly > 0 else { return nil }
        let savings = monthly * 12 - yearly
        return savings > 0 ? savings : nil
    }

    struct ContextResponse: Decodable, Equatable {
        let app_account_token: UUID
        var sandbox_enrolled: Bool? = nil

        func enrollmentNotice(verifiedSandbox: Bool) -> String? {
            guard verifiedSandbox, sandbox_enrolled == false else { return nil }
            return "This TestFlight account needs Sandbox enrollment before testing Gold. Contact support. You can still restore an existing purchase."
        }
    }

    struct SyncRequest: Encodable, Equatable {
        let signed_transaction: String
    }

    struct SyncResponse: Decodable, Equatable {
        let success: Bool
        let is_gold: Bool?
        let subscription: SubscriptionStatus

        struct SubscriptionStatus: Decodable, Equatable {
            let status: String
            let environment: String?
            var reason_code: String? = nil
            var is_active: Bool? = nil

            var failureMessage: String {
                switch reason_code {
                case "sandbox_not_authorized":
                    return "This TestFlight purchase needs sandbox test access for your ChaseINGreen account. Contact support; do not purchase again. Public App Store purchases do not require test access."
                case "identity_or_product_mismatch", "transaction_mismatch":
                    return "This Apple purchase does not match the signed-in ChaseINGreen account or subscription. Sign in to the account used for the purchase, then restore."
                case "apple_server_credentials_rejected", "apple_configuration_unavailable", "status_app_mismatch":
                    return "ChaseINGreen’s Apple verification service needs attention. Your purchase has not been delivered; do not purchase again. Contact support."
                case "signed_transaction_unverified":
                    return "Apple purchase evidence could not be verified. Use Restore Purchases or contact support. Gold has not been activated."
                default:
                    return "Apple verification is unavailable. Use Retry Verification to check the purchase."
                }
            }

            var failureIsTransient: Bool {
                guard status != "rejected" else { return false }
                guard let reason_code else { return true }
                return ["apple_verification_retryable", "apple_status_unavailable",
                        "apple_verification_unavailable"].contains(reason_code)
            }
        }
    }
}

/// Local StoreKit evidence is purchase UX only. Server capabilities come from `/me`.
enum AppleEntitlementPolicy {
    struct ReadinessCadence {
        static let interval = Duration.seconds(15 * 60)
        private var consecutiveRetries = 0
        private static let backoff: [Duration] = [.seconds(3), .seconds(15), .seconds(60)]

        mutating func nextDelay(transientFailure: Bool) -> Duration {
            guard transientFailure else {
                consecutiveRetries = 0
                return Self.interval
            }
            guard consecutiveRetries < Self.backoff.count else { return Self.interval }
            defer { consecutiveRetries += 1 }
            return Self.backoff[consecutiveRetries]
        }
    }

    enum PurchaseEvidence: Equatable {
        case none, activeBound, bindingConflict, unverified

        var blocksPurchase: Bool { self != .none }

        static func classify(verified: Bool, currentlyActive: Bool,
                             transactionAccount: UUID?, signedInAccount: UUID?) -> Self {
            if !verified { return .unverified }
            guard currentlyActive else { return .none }
            guard let signedInAccount, transactionAccount == signedInAccount else { return .bindingConflict }
            return .activeBound
        }
    }

    enum CheckFailure: String, Error {
        case authentication, accessDenied, accountMissing, invalidBinding, invalidResponse, network, service

        var isTransient: Bool { self == .network || self == .service }

        static func classify(_ error: Error) -> Self {
            let error = error as NSError
            if error.domain == "AuthSessionCoordinator", error.code == 401 { return .authentication }
            if error.domain == "APIService" {
                switch error.code {
                case 401: return .authentication
                case 403: return .accessDenied
                case 404: return .accountMissing
                case 408, 429, 500...599: return .service
                default: return .invalidResponse
                }
            }
            if error.domain == NSCocoaErrorDomain { return .invalidResponse }
            return error.domain == NSURLErrorDomain ? .network : .service
        }

        var message: String {
            switch self {
            case .authentication: return "Your ChaseINGreen session expired. Sign in again."
            case .accessDenied: return "This ChaseINGreen account cannot purchase Gold."
            case .accountMissing: return "Your ChaseINGreen account could not be found. Sign in again or contact support."
            case .invalidBinding: return "ChaseINGreen could not confirm the Apple purchase binding for this account. Retry account verification."
            case .invalidResponse: return "ChaseINGreen received an unexpected verification response. Retry verification or contact support."
            case .network: return "ChaseINGreen could not connect. Check your connection and retry verification."
            case .service: return "ChaseINGreen verification is temporarily unavailable. Retry verification."
            }
        }
    }

    enum Delivery: Equatable {
        case retry, active, inactive
    }

    static func delivery(for response: AppleSubscriptionContract.SyncResponse,
                         transactionEnvironment: String, sameSession: Bool,
                         locallyActive: Bool) -> Delivery {
        let environment = transactionEnvironment.lowercased()
        guard sameSession, response.success,
              response.subscription.environment?.lowercased() == environment,
              environment == "production" || environment == "sandbox" else { return .retry }
        switch (environment, response.subscription.status) {
        case ("production", "active"), ("sandbox", "sandbox_active"):
            return response.is_gold == true && response.subscription.is_active == true ? .active : .retry
        case (_, "no_entitlement") where locallyActive:
            return .retry
        case (_, "inactive"), (_, "revoked"), (_, "no_entitlement"):
            return response.subscription.is_active == false ? .inactive : .retry
        default:
            return .retry
        }
    }

    static func accepts(verified: Bool, revoked: Bool, expiration: Date?,
                        transactionAccount: UUID?, signedInAccount: UUID?, now: Date = Date()) -> Bool {
        guard verified, !revoked, let expiration, expiration > now,
              let signedInAccount, transactionAccount == signedInAccount else { return false }
        return true
    }

    static func showsGold(serverVerified: Bool, serverGold: Bool) -> Bool {
        serverVerified && serverGold
    }
}

/// Invalidates in-flight entitlement work when credentials or account change.
struct EntitlementSessionEpoch {
    private(set) var generation: UInt64 = 0
    mutating func advance() { generation &+= 1 }
    func accepts(_ candidate: UInt64) -> Bool { candidate == generation }
}

/// Prevents repeated taps from creating overlapping StoreKit operations.
struct SubscriptionOperationGate {
    private(set) var operation: String?
    mutating func begin(_ candidate: String) -> Bool {
        guard operation == nil else { return false }
        operation = candidate
        return true
    }
    mutating func finish(_ candidate: String) {
        if operation == candidate { operation = nil }
    }
}

/// Presentation only. Never grants capabilities or infers an Apple purchase from a role.
struct SubscriptionAccountPresentation: Equatable {
    struct Verified: Equatable {
        let plan: String
        let gold: Bool
        let admin: Bool
        let secret: Bool
        let banned: Bool
        var internalAccess: Bool { admin || secret }
        var label: String {
            if banned { return "Account access restricted" }
            if admin { return "Internal access — Admin" }
            if secret { return "Internal access — Secret" }
            return gold ? "Gold" : "Free"
        }
    }
    private(set) var lastVerified: Verified?
    private(set) var current = false
    private(set) var loading = true

    mutating func begin() { loading = true; current = false }
    mutating func fail() { loading = false; current = false }
    mutating func accept(plan: String?, gold: Bool, admin: Bool, secret: Bool, banned: Bool) throws {
        guard let plan = plan?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              ["free", "gold", "premium", "admin", "secret"].contains(plan),
              admin || secret || ((plan == "gold" || plan == "premium") == gold) else {
            fail()
            throw CocoaError(.coderReadCorrupt)
        }
        lastVerified = Verified(plan: plan, gold: gold, admin: admin, secret: secret, banned: banned)
        current = true
        loading = false
    }
    var title: String {
        if current, let lastVerified { return "Current Plan: \(lastVerified.label)" }
        if let lastVerified { return "Last verified: \(lastVerified.label)" }
        return loading ? "Current Plan: Checking…" : "Current Plan: Unavailable"
    }
    var explanation: String {
        guard current, let state = lastVerified else {
            return loading ? "Checking authenticated account access." : "Account verification is unavailable. This is not a verified Free plan."
        }
        if state.banned { return "Contact account support. Purchasing does not remove an account restriction." }
        if state.internalAccess {
            return state.gold ? "Gold-equivalent product access is included through internal authority. This is not proof of a paid Apple subscription."
                : "Internal tools are authorized separately. The server does not currently grant Gold product access."
        }
        return state.gold ? "Gold product access is verified by Chase. Apple billing status is shown separately."
            : "Chase currently grants Free product access. Apple billing verification is shown separately."
    }
    /// The same reason drives both the disabled control and its adjacent explanation.
    /// No environment or administrative privilege is required for ordinary Free purchases.
    func purchaseBlocker(signedIn: Bool, currentSession: Bool, checking: Bool,
                         purchasing: Bool, restoring: Bool, pending: Bool,
                         awaitingDelivery: Bool, conflictingEvidence: Bool,
                         contextReady: Bool, localGold: Bool) -> String? {
        if !signedIn { return "Sign in to your ChaseINGreen account to subscribe." }
        if purchasing { return "A purchase is in progress. Complete or cancel Apple's confirmation before trying again." }
        if restoring { return "Restoring your purchases. Please wait for the result." }
        if pending { return "Apple approval is pending. Do not purchase again; access will update after approval." }
        if awaitingDelivery { return "Your purchase is awaiting verification. Use Retry Verification; do not purchase again." }
        if conflictingEvidence { return "An existing Apple purchase could not be matched to this account. Use Retry Verification or sign in to the original ChaseINGreen account." }
        if checking { return "Checking your account. Purchasing becomes available when this check finishes." }
        guard currentSession, current, let state = lastVerified else {
            return "Account verification is unavailable. Use Retry Account Verification below the account status."
        }
        if state.banned { return "This account is restricted. Contact support; purchasing cannot remove the restriction." }
        if state.internalAccess { return "Internal account access is managed separately; no Gold purchase is needed here." }
        if state.gold { return "Gold is already active. Use Manage Subscription to review your Apple billing." }
        if localGold { return "Apple reports an existing Gold subscription. Use Retry Verification or Restore Purchases instead of buying again." }
        if !contextReady { return "Secure purchase setup is unavailable. Use Retry Account Verification to retry without a charge." }
        return nil
    }

    func mayPurchase(contextReady: Bool, localGold: Bool) -> Bool {
        guard current, let state = lastVerified else { return false }
        return contextReady && !localGold && !state.gold && !state.internalAccess && !state.banned
    }
}

/// A permanent delivery rejection is not repaired by replaying the same receipt
/// on every foreground/StoreKit update. Keep evidence, then retry at a bounded
/// interval or after an explicit owner Retry; never initiate another purchase.
struct SubscriptionReconciliationBackoff {
    private var rejectedKey: String?
    private var retryAfter: Date?
    mutating func rejected(key: String, now: Date = Date()) {
        rejectedKey = key
        retryAfter = now.addingTimeInterval(15 * 60)
    }
    func shouldAttempt(key: String, explicitRetry: Bool, now: Date = Date()) -> Bool {
        explicitRetry || key != rejectedKey || now >= (retryAfter ?? .distantPast)
    }
    mutating func clear() { rejectedKey = nil; retryAfter = nil }
}
