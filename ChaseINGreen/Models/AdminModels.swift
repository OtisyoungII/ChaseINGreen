//
//  AdminModels.swift
//  ChaseINGreen
//
//  Created by Otis Young on 5/28/26.
//



import Foundation

struct AdminDashboardResponse: Codable {
    let users: AdminDashboardUserCounts
    let trades: AdminDashboardTradeCounts
}

struct AdminDashboardUserCounts: Codable {
    let total: Int
    let free: Int
    let premium: Int
    let gold: Int
    let secret: Int
    let secretAccessCount: Int?
    let secretNonAdminCount: Int?
    let admin: Int
    let banned: Int

    enum CodingKeys: String, CodingKey {
        case total, free, premium, gold, secret, admin, banned
        case secretAccessCount = "secret_access_count"
        case secretNonAdminCount = "secret_non_admin_count"
    }
}

enum AdminUserBadgeKind: String, Equatable {
    case free
    case gold
    case secret
    case admin
    case banned
    case apple
    case tester

    var label: String { rawValue.uppercased() }
}

struct AdminDashboardTradeCounts: Codable {
    let open: Int
    let closed: Int
}

struct AdminUserResponse: Identifiable, Codable {
    let id: UUID
    let auth0UserId: String
    let email: String?
    let alias: String?
    let plan: String
    let isPremium: Bool
    let isGold: Bool
    let isSecret: Bool
    let isAdmin: Bool
    let adminPlanOverride: String?
    let appleSubscriptionActive: Bool?
    let appleSubscriptionProductId: String?
    let appleSubscriptionExpiresAt: String?
    let testerGroup: String?
    let appVersionLabel: String?
    let notes: String?
    let isBanned: Bool
    let createdAt: String
    let updatedAt: String
    var lastAuthenticatedApiAt: String? = nil
    var lastObservedAppActivityAt: String? = nil
    var lastLoginAt: String? = nil
    var loginCount: Int? = nil
    var recentlyActive: Bool? = nil
    var activityDefinition: String? = nil
    var appleSubscriptionEnvironment: String? = nil
    var appleSubscriptionVerificationStatus: String? = nil
    var appleSubscriptionVerifiedAt: String? = nil
    var entitlementSource: String? = nil
    var membershipReporting: [String: Bool]? = nil
    var observedPlatform: String? = nil
    var observedAppVersion: String? = nil
    var observedBuild: String? = nil
    var subscriptionStartedAt: String? = nil
    var autoRenewEnabled: Bool? = nil
    var cancellationAt: String? = nil
    var revocationAt: String? = nil
    var profileName: String? = nil
    var profileNameSource: String? = nil
    var profileNameCapturedAt: String? = nil

    var accountReference: String { "CIG-" + id.uuidString.prefix(8) }
    var displayIdentity: String {
        if let alias = alias?.trimmingCharacters(in: .whitespacesAndNewlines), !alias.isEmpty { return alias }
        if let name = profileName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { return name }
        if let email = email?.trimmingCharacters(in: .whitespacesAndNewlines), !email.isEmpty { return email }
        return accountReference
    }
    var emailDescription: String {
        guard let email = email?.trimmingCharacters(in: .whitespacesAndNewlines), !email.isEmpty else { return "Email unavailable" }
        return email.lowercased().hasSuffix("@privaterelay.appleid.com") ? "Apple private relay email" : "Email recorded"
    }
    var contactLabel: String {
        guard let address = email?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty else { return emailDescription }
        return address
    }
    var providerLabel: String {
        switch identityProvider { case "apple": return "Apple"; case "google": return "Google"; case "auth0": return "Auth0 database"; default: return "Provider unavailable" }
    }
    // Legacy servers supply a plan but no verified subscriber breakdown.
    var rosterReport: [String: Bool] {
        if let membershipReporting { return membershipReporting }
        let admin = isAdmin || adminPlanOverride == "admin" || plan == "admin"
        let gold = !admin && !isBanned && (adminPlanOverride == "gold" || isGold || plan == "gold")
        let free = !admin && !isBanned && !gold && plan == "free"
        return ["administrator": admin, "gold_member": gold, "free_member": free,
                "complimentary": adminPlanOverride == "gold",
                "unverified_member": !admin && !gold && !free && !isBanned]
    }

    var activitySortKey: String { lastObservedAppActivityAt ?? "" }
    var sourceBadge: String? {
        if rosterReport["production_subscriber"] == true { return "Production" }
        if rosterReport["sandbox_subscriber"] == true { return "Sandbox" }
        if rosterReport["complimentary"] == true { return "Complimentary" }
        if appleSubscriptionVerificationStatus == "revoked" { return "Revoked" }
        if rosterReport["expired_subscription"] == true { return "Expired" }
        return nil
    }
    var reportedMembershipLabel: String {
        let report = rosterReport
        if report["administrator"] == true { return "Admin" }
        if isBanned { return "Restricted" }
        if report["gold_member"] == true { return "Gold" }
        if report["free_member"] == true { return "Free" }
        return "Unavailable"
    }

    var appleEvidenceLabel: String {
        guard let report = membershipReporting else { return "Apple classification unavailable" }
        if report["expired_subscription"] == true { return "Recorded Apple subscription expired" }
        if report["production_subscriber"] == true { return "Verified Production subscription · recorded" }
        if report["sandbox_subscriber"] == true { return "Verified Sandbox subscription · not revenue" }
        if appleSubscriptionVerificationStatus == "revoked" { return "Apple subscription revoked" }
        return "No current verified Apple subscription recorded"
    }

    var subscriptionSourceLabel: String {
        if adminPlanOverride == "gold" || adminPlanOverride == "admin" { return "Administrative access" }
        switch entitlementSource {
        case "production_apple_recorded": return "Production Apple · recorded"
        case "sandbox_apple_recorded": return "Sandbox Apple · recorded"
        case "administrative": return "Administrative access"
        case "free": return "Free"
        case "unverified_or_expired": return "Unverified / expired evidence"
        default: return "Source unavailable"
        }
    }


    enum CodingKeys: String, CodingKey {
        case id
        case auth0UserId = "auth0_user_id"
        case email
        case alias
        case plan
        case isPremium = "is_premium"
        case isGold = "is_gold"
        case isSecret = "is_secret"
        case isAdmin = "is_admin"
        case adminPlanOverride = "admin_plan_override"
        case appleSubscriptionActive = "apple_subscription_active"
        case appleSubscriptionProductId = "apple_subscription_product_id"
        case appleSubscriptionExpiresAt = "apple_subscription_expires_at"
        case testerGroup = "tester_group"
        case appVersionLabel = "app_version_label"
        case notes
        case isBanned = "is_banned"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case lastAuthenticatedApiAt = "last_authenticated_api_at"
        case lastObservedAppActivityAt = "last_observed_app_activity_at"
        case lastLoginAt = "last_login_at"
        case loginCount = "login_count"
        case recentlyActive = "recently_active"
        case activityDefinition = "activity_definition"
        case appleSubscriptionEnvironment = "apple_subscription_environment"
        case appleSubscriptionVerificationStatus = "apple_subscription_verification_status"
        case appleSubscriptionVerifiedAt = "apple_subscription_verified_at"
        case entitlementSource = "entitlement_source"
        case membershipReporting = "membership_reporting"
        case observedPlatform = "observed_platform"
        case observedAppVersion = "observed_app_version"
        case observedBuild = "observed_build"
        case subscriptionStartedAt = "subscription_started_at"
        case autoRenewEnabled = "auto_renew_enabled"
        case cancellationAt = "cancellation_at"
        case revocationAt = "revocation_at"
        case profileName = "profile_name"
        case profileNameSource = "profile_name_source"
        case profileNameCapturedAt = "profile_name_captured_at"

    }

    var identityProvider: String {
        let subject = auth0UserId.lowercased()
        if subject.hasPrefix("apple|") { return "apple" }
        if subject.hasPrefix("google-oauth2|") { return "google" }
        if subject.hasPrefix("auth0|") { return "auth0" }
        return subject.split(separator: "|").first.map(String.init) ?? "unknown"
    }

    var bestAdminIdentity: String {
        if let email = email?.trimmingCharacters(in: .whitespacesAndNewlines),
           !email.isEmpty {
            return email
        }
        if let alias = alias?.trimmingCharacters(in: .whitespacesAndNewlines),
           !alias.isEmpty {
            return alias
        }
        let suffix = auth0UserId.split(separator: "|").last.map(String.init) ?? auth0UserId
        return suffix.count > 12
            ? "…" + suffix.suffix(12)
            : suffix
    }

    var adminBadges: [AdminUserBadgeKind] {
        var result: [AdminUserBadgeKind] = []
        if membershipReporting?["administrator"] ?? isAdmin {
            result.append(.admin)
        } else if membershipReporting?["gold_member"] ?? (isGold || plan.lowercased() == "gold") {
            result.append(.gold)
        } else if membershipReporting == nil || membershipReporting?["free_member"] == true {
            result.append(.free)
        }
        if isSecret { result.append(.secret) }
        if isBanned { result.append(.banned) }
        if identityProvider == "apple" { result.append(.apple) }
        if testerGroup?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
            result.append(.tester)
        }
        return result
    }

    var rosterAccent: AdminUserBadgeKind {
        if isBanned { return .banned }
        if membershipReporting?["administrator"] ?? isAdmin { return .admin }
        if isSecret { return .secret }
        if membershipReporting?["gold_member"] ?? isGold { return .gold }
        return .free
    }
}


struct AdminUserUpdateRequest: Codable {
    let alias: String?
    let plan: String?
    let isPremium: Bool?
    let isGold: Bool?
    let isSecret: Bool?
    let isAdmin: Bool?
    let testerGroup: String?
    let appVersionLabel: String?
    let notes: String?
    let isBanned: Bool?

    enum CodingKeys: String, CodingKey {
        case alias
        case plan
        case isPremium = "is_premium"
        case isGold = "is_gold"
        case isSecret = "is_secret"
        case isAdmin = "is_admin"
        case testerGroup = "tester_group"
        case appVersionLabel = "app_version_label"
        case notes
        case isBanned = "is_banned"
    }
}

struct ProductIntelligenceResponse: Decodable {
    struct Overview: Decodable {
        let total_accounts: Int
        let new_accounts: Int
        let active_accounts: Int
        let dau: Int
        let wau: Int
        let mau: Int
        let returning_accounts: Int
        let authenticated_sessions: Int
        let return_rate: Double?
    }
    let overview: Overview
    let available_since: String?
    let collection_enabled: Bool
    let sample_truncated: Bool
    let features: [String: Int]
    let platform_event_counts: [String: Int]
    let device_event_counts: [String: Int]
    let os_event_counts: [String: Int]
    let release_active_accounts: [String: Int]
    let plan_accounts: [String: Int]
    let pipeline_event_counts: [String: Int]
    let broker_outcomes_by_release: [String: Int]
    let reliability_categories: [String: Int]
    let workflow_completions: [String: Int]
    let daily_active: [String: Int]
    let new_accounts_by_day: [String: Int]
    struct BrokerMetrics: Decodable {
        let events: Int
        let sync_attempts: Int
        let sync_successes: Int
        let sync_failures: Int
        let membership_complete: Int
        let valuation_complete: Int
        let pnl_complete: Int
        let basis_incomplete: Int
        let valuation_observations: Int
        let pnl_observations: Int
        let stale_events: Int
        let average_latency_ms: Double?
        let p50_latency_ms: Double?
        let p95_latency_ms: Double?
        let last_success_at: String?
        var counts: [String: Int] {
            ["Observed events": events, "Sync attempts": sync_attempts, "Successful syncs": sync_successes,
             "Failed syncs": sync_failures, "Membership complete": membership_complete,
             "Valuation complete (observed)": valuation_complete, "P/L complete (observed)": pnl_complete,
             "Valuation observations": valuation_observations, "P/L observations": pnl_observations,
             "Unknown basis": basis_incomplete, "Stale observations": stale_events]
        }
    }
    struct AccountInventory: Decodable {
        let source_mode: String
        let provider: String
        let count: Int
    }
    struct ConnectionInventory: Decodable {
        let provider: String
        let active: Bool
        let count: Int
    }
    let account_inventory: [AccountInventory]
    let connection_inventory: [ConnectionInventory]
    let brokers: [String: BrokerMetrics]
    let same_request_mark_pl_disagreements: Int
    let limitations: [String]
}

struct AdminAccessHistory: Decodable {
    let retention: String
    let events: [Event]
    struct Event: Decodable, Identifiable {
        let id: String
        let at: String
        let changes: Changes
    }
    struct Changes: Decodable {
        let actor_alias: String
        let before: Access
        let after: Access
    }
    struct Access: Decodable {
        let override: String?
        let secret: Bool
        let banned: Bool
    }
}

// Counts only loaded records with parseable authoritative creation timestamps.
enum AdminRegistrationSummary {
    static func recentCount(_ users: [AdminUserResponse], now: Date = Date()) -> Int? {
        let formatter = ISO8601DateFormatter()
        var count = 0
        for user in users {
            var value = user.createdAt
            if !value.hasSuffix("Z") && !value.dropFirst(10).contains("+") && !value.dropFirst(10).contains("-") { value += "Z" }
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            var date = formatter.date(from: value)
            if date == nil {
                formatter.formatOptions = [.withInternetDateTime]
                date = formatter.date(from: value)
            }
            guard let date, date <= now else { return nil }
            if date >= now.addingTimeInterval(-7 * 24 * 60 * 60) { count += 1 }
        }
        return count
    }
}
