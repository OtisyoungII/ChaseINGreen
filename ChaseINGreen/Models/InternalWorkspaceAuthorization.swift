//
//  InternalWorkspaceAuthorization.swift
//  ChaseINGreen
//

import Foundation

/// Stable, server-issued product capabilities for the current authenticated
/// session. Provider/account selection is deliberately not part of this type.
struct SessionCapabilityProfile: Equatable {
    let plan: String
    let isGold: Bool
    let isSecret: Bool
    let isAdmin: Bool
    let isBanned: Bool

    init(
        plan: String,
        isGold: Bool,
        isSecret: Bool,
        isAdmin: Bool,
        isBanned: Bool
    ) {
        self.plan = plan
        self.isGold = isGold
        self.isSecret = isSecret
        self.isAdmin = isAdmin
        self.isBanned = isBanned
    }

    var hasGold: Bool { !isBanned && isGold }
    var canAccessBatCave: Bool { !isBanned && (isSecret || isAdmin) }
    var canUseCustomerChartTools: Bool { hasGold || canAccessBatCave }
    var canUseBasicAI: Bool { hasGold || canAccessBatCave }
    var canReviewCopyQualification: Bool { !isBanned && isAdmin }
    // Presentation only. Each operation still needs server and broker authorization.
    var canOpenBoundBrokerWorkspace: Bool { hasGold || canAccessBatCave }
    var canUseMarketDiscovery: Bool { hasGold || canAccessBatCave }
    var canUseDiscovery: Bool { canAccessBatCave }
    var canUseAdvancedAI: Bool { canAccessBatCave }
    var canUseQuantChartWorkbench: Bool { canAccessBatCave }
}

/// Server-issued capabilities used to protect the internal trading workspace.
/// Subscription labels and broker availability are intentionally absent: they
/// are product/display state, not authorization.
struct InternalWorkspaceAuthorization: Equatable {
    let isGold: Bool
    let isSecret: Bool
    let isAdmin: Bool
    let isBanned: Bool

    var canAccessInternalWorkspace: Bool {
        !isBanned && (isSecret || isAdmin)
    }
}

enum InternalWorkspaceEntryPoint: CaseIterable {
    case tradeHome
    case groupedProfitAndLoss
    case accountSelection
    case tradingCalendar
    case notification
    case deepLink
    case restoredNavigation
    case dashboard
    case marketDetail
    case brokerActivity
}

/// All entry points share one fail-closed decision. The entry point is kept in
/// the signature so a new route cannot silently invent a different policy.
struct InternalWorkspaceRoutePolicy {
    static func permits(
        _ entryPoint: InternalWorkspaceEntryPoint,
        authorization: InternalWorkspaceAuthorization?
    ) -> Bool {
        _ = entryPoint
        return authorization?.canAccessInternalWorkspace == true
    }

    static func mustReturnToAuthorizedScreen(
        afterRefresh authorization: InternalWorkspaceAuthorization?
    ) -> Bool {
        authorization?.canAccessInternalWorkspace != true
    }
}

/// Customer room access is not internal-workspace authority. Never use this
/// policy to authorize research, Auto Trader, diagnostics, or execution.
enum BrokerRoomAccessPolicy {
    static func permits(_ profile: SessionCapabilityProfile?) -> Bool {
        guard let profile, !profile.isBanned else { return false }
        return profile.hasGold || profile.canAccessBatCave
    }
}

/// Presentation rules only; no broker capability or execution authority.
enum BrokerRoomEvidencePolicy {
    static func retainedSelection(_ selected: UUID?, available: [UUID]) -> UUID? {
        if let selected, available.contains(selected) { return selected }
        return selected == nil && available.count == 1 ? available.first : nil
    }

    static func isFresh(observedAt: String?, maxAge: Double?, providerFresh: Bool?, stale: Bool?, now: Date = Date()) -> Bool {
        guard providerFresh == true, stale != true, let observedAt,
              let maxAge, maxAge > 0, maxAge.isFinite else { return false }
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = parser.date(from: observedAt) ?? ISO8601DateFormatter().date(from: observedAt) else { return false }
        let age = now.timeIntervalSince(date)
        return age >= 0 && age <= maxAge
    }

    static func isManual(sourceMode: String?, connectionMode: String?) -> Bool {
        sourceMode?.lowercased() == "manual" || connectionMode?.lowercased() == "manual"
    }
}


/// An explicit room route is not a provider-wide or saved-account fallback.
struct BrokerRoomWorkspaceRoute: Equatable, Hashable {
    let owner: String
    let provider: String
    let accountID: UUID
    let connectionID: String
    let nativeAccountID: String
    let instrumentID: String
    let timeframe: String
}

enum BrokerRoomContextPolicy {
    static func provider(_ value: String) -> String {
        let value = value.lowercased()
        if value.contains("aqua") || value.contains("match") { return "aqua" }
        if value.contains("ibkr") || value.contains("interactive") { return "ibkr" }
        if value.contains("kraken") { return "kraken" }
        if value.contains("robinhood") { return "robinhood" }
        return value
    }
    // Instrument and timeframe are mutable market selections, not account authority.
    // The caller separately revalidates this exact connection against the owner roster.
    static func matchesAccount(route: BrokerRoomWorkspaceRoute, selectedProvider: String?, selectedID: String?) -> Bool {
        let expected = provider(route.provider) == "kraken" ? route.connectionID : route.accountID.uuidString
        return selectedID?.lowercased() == expected.lowercased()
            && provider(selectedProvider ?? "") == provider(route.provider)
    }
    static func eligible(owner: String, expectedOwner: String, provider: String, expectedProvider: String,
                         active: Bool, status: String?, participation: String?) -> Bool {
        owner == expectedOwner && self.provider(provider) == self.provider(expectedProvider)
            && active && !WorkspaceAccountPolicy.retired(status) && !["revoked", "deleted", "closed", "disabled", "disconnected", "unresolved", "unavailable", "expired", "failed", "historical", "ignored"].contains((status ?? "").lowercased())
            && (participation ?? "active").lowercased() == "active"
    }
    static func selection(_ selected: UUID?, available: [UUID], requiresChoice: Bool) -> UUID? {
        if let selected { return available.contains(selected) ? selected : nil }
        return !requiresChoice && available.count == 1 ? available.first : nil
    }
}

import CryptoKit

/// A preference only. Always compare against the authenticated active roster.
enum AquaSelection {
    static func historical(_ status: String?) -> Bool {
        WorkspaceAccountPolicy.retired(status) || ["revoked", "disabled"].contains(status?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? "")
    }

    struct Identity {
        let id: UUID
        let connection: String?
        let number: String?
        var fingerprint: String? {
            guard let connection, let uuid = UUID(uuidString: connection),
                  let number, !number.isEmpty, number.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
            let bytes = Data("\(id.uuidString)|\(uuid.uuidString)|\(number)".utf8)
            return Data(SHA256.hash(data: bytes)).base64EncodedString()
        }
    }

    static func resolve(_ preference: String?, in roster: [Identity]) -> UUID? {
        guard let preference else { return nil }
        let matches = roster.filter { $0.fingerprint == preference }
        guard matches.count == 1, let match = matches.first,
              roster.filter({ $0.id == match.id }).count == 1 else { return nil }
        return match.id
    }
}
