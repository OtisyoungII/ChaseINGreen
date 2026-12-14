import Foundation

enum WorkspaceAccountPolicy {
    enum Filter: String, CaseIterable { case active = "Active", archived = "Archived", all = "All" }
    static func archived(active: Bool, status: String?, participation: String?) -> Bool {
        !active || participation == "ignored" || ["archived", "closed", "expired", "deleted", "revoked", "disabled", "failed", "terminated"].contains(status?.lowercased() ?? "")
    }
    static func visible(filter: Filter, active: Bool, status: String?, participation: String?, manual: Bool, connected: Bool) -> Bool {
        let archived = archived(active: active, status: status, participation: participation)
        switch filter {
        case .all: return true
        case .archived: return archived
        case .active: return !archived && (manual || connected)
        }
    }
    static func uniqueIndices(ids: [String], verifiedKeys: [String?]) -> [Int] {
        var seen = Set<String>()
        return ids.indices.filter { index in
            let key = verifiedKeys[index].flatMap { $0.isEmpty ? nil : "verified:\($0)" } ?? "canonical:\(ids[index])"
            return seen.insert(key).inserted
        }
    }
    static func group(_ value: String) -> String { String(value.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80)) }
}

/// Device workspace organization only. No credentials, broker authority or alias fallback.
enum WorkspaceAccountGroups {
    static func read(owner: String, defaults: UserDefaults = .standard) -> [String: String] {
        defaults.dictionary(forKey: "workspace.account-groups.\(owner)") as? [String: String] ?? [:]
    }
    static func save(_ groups: [String: String], owner: String, defaults: UserDefaults = .standard) {
        defaults.set(groups, forKey: "workspace.account-groups.\(owner)")
    }
}

/// Presentation only: classification and account matching never grant authority.
enum BrokerPositionPresentation {
    static func isEquityHolding(provider: String, assetClass: String?) -> Bool {
        provider.lowercased() == "ibkr" && ["STK", "STOCK", "ETF"].contains(assetClass?.uppercased() ?? "")
    }

    static func belongs(positionProvider: String, accountProvider: String,
                        positionCanonicalID: String?, accountCanonicalID: String,
                        positionNativeID: String?, accountNativeID: String,
                        positionConnectionID: String?, accountConnectionID: String?) -> Bool {
        guard positionProvider.lowercased() == accountProvider.lowercased() else { return false }
        if let p = positionConnectionID, let a = accountConnectionID,
           p.lowercased() != a.lowercased() { return false }
        if let canonical = positionCanonicalID, !canonical.isEmpty {
            return canonical.lowercased() == accountCanonicalID.lowercased()
        }
        guard let native = positionNativeID, !native.isEmpty else { return false }
        return native.lowercased() == accountNativeID.lowercased()
            || native.lowercased() == accountCanonicalID.lowercased()
    }

    static func ibkrAccountLabel(alias: String?, nativeID: String?, classification: String?) -> String {
        let name = alias?.trimmingCharacters(in: .whitespacesAndNewlines)
        return AccountEquityPresentation.accountLabel(name: name?.isEmpty == false ? name : "IBKR account",
            number: nativeID, classification: classification)
    }
}

/// Stable UI identity for broker-position-scoped operations. Symbols are not
/// identities: the same instrument can exist at multiple providers/accounts.
struct BrokerPositionIdentity: Hashable, Sendable {
    let provider: String
    let accountID: String
    let positionID: String

    init(
        provider: String?,
        accountID: String?,
        positionID: String?,
        fallbackTradeID: String
    ) {
        self.provider = Self.normalized(provider, fallback: "unknown-provider")
        self.accountID = Self.normalized(accountID, fallback: "unknown-account")
        self.positionID = Self.normalized(positionID, fallback: fallbackTradeID)
    }

    var rawValue: String {
        [provider, accountID, positionID].joined(separator: "|")
    }

    private static func normalized(
        _ value: String?,
        fallback: String
    ) -> String {
        let clean = value?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return clean?.isEmpty == false ? clean! : fallback.lowercased()
    }
}

/// Floor distances belong only to their original, unexpired account snapshot.
struct AquaCapacityDisplay: Codable, Hashable {
    let observed_at, expires_at, currency, rule, total_left: String
    let total_allowance, daily_left, daily_allowance, daily_reference, reset_at: String?
    let initial_balance, target_balance: String?
    let daily_exempt: Bool?
    var balance, equity, total_floor, daily_floor, nearest_floor_distance: String?
    var balance_change, balance_to_target: String?

    static func amount(_ raw: String?) -> Double? {
        guard let raw, let value = Double(raw), value.isFinite else { return nil }
        return value
    }

    static func instant(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return parser.date(from: raw) ?? ISO8601DateFormatter().date(from: raw)
    }

    func current(snapshot: String?, currency code: String?, now: Date) -> Bool {
        guard let observed = Self.instant(observed_at), observed == Self.instant(snapshot),
              let expiry = Self.instant(expires_at), observed <= now, now < expiry,
              code == currency, !currency.isEmpty, ["STATIC", "TRAILING"].contains(rule),
              now.timeIntervalSince(observed) < (rule == "TRAILING" ? 20 : 120) else { return false }
        guard Double(total_left)?.isFinite == true else { return false }
        if daily_exempt == true { return daily_left == nil && reset_at == nil }
        guard let daily_left, Double(daily_left)?.isFinite == true else { return false }
        guard let reset = Self.instant(reset_at) else { return false }
        return now < reset
    }

    static func fraction(_ value: Double?, _ limit: Double?) -> Double? {
        guard let value, value.isFinite, let limit, limit.isFinite, limit > 0,
              (value / limit).isFinite else { return nil }
        return value / limit
    }
}

/// Display-only response from the official, selected-account positions read.
struct AquaRoomRead: Decodable {
    struct Item: Decodable {
        let id, symbol, side, type: String?
        let volume, slPrice, tpPrice: Double?
    }
    struct Binding: Decodable {
        let account_id: String
        let account_uuid: UUID
        let available: Bool
        let count: Int
    }
    let account_id, observed_at, currency, provider, broker: String
    let canonical_account_id, connection_id: UUID
    let success, execution_authorized: Bool
    let accounts: [Binding]
    let balance, equity: Double
    let positions_state, pending_orders_state: String
    let positions, pending_orders: [Item]
    let account_capacity: AquaCapacityDisplay?

    var received: Date? { AquaCapacityDisplay.instant(observed_at) }
    func matches(_ canonical: UUID, connection: UUID?, native: String?, code: String?, now: Date) -> Bool {
        guard success, !execution_authorized, provider == "match_trader", broker == "aqua_funded",
              !account_id.isEmpty, account_id == native, canonical_account_id == canonical,
              connection_id == connection, accounts.count == 1, let binding = accounts.first,
              binding.account_uuid == canonical, binding.account_id == native, binding.available,
              binding.count == positions.count, balance.isFinite, equity.isFinite,
              !currency.isEmpty, code == currency, let date = received,
              (0..<120).contains(now.timeIntervalSince(date)) else { return false }
        return complete(positions, positions_state) && complete(pending_orders, pending_orders_state)
    }

    private func complete(_ items: [Item], _ state: String) -> Bool {
        guard items.count <= 750, state == (items.isEmpty ? "CONFIRMED_EMPTY" : "CURRENT") else { return false }
        let ids = items.compactMap(\.id).filter { !$0.isEmpty }
        return Set(ids).count == items.count
    }
}
