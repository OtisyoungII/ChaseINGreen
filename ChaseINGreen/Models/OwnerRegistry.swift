import Foundation

struct OwnerRegistry: Decodable {
    struct Connection: Decodable, Identifiable {
        let id: UUID
        let provider: String
        let ownership, status, last_sync: String?
        let execution_authorized: Bool
        struct Agent: Decodable {
            let last_seen_at, observed_at: String?
            let authenticated, stale, session_usable: Bool?
        }
        let agent: Agent?
    }

    struct Account: Decodable, Identifiable, Equatable {
        let id: UUID
        let connection_id: UUID?
        let broker: String
        let mode, suffix, participation: String?
        let execution_authorized: Bool
    }

    struct Amount: Decodable {
        let text: String
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let s = try? c.decode(String.self) {
                text = s
            } else {
                text = try c.decode(Decimal.self).description
            }
        }
    }

    struct HoldingRow: Decodable {
        let asset, pricing, permission: String
        let total, available, reserved, average_cost, value, price, pnl, currency, side, unit: String?
        let actions: [String: String]
        let execution_authorized: Bool
        static let labels = ["HOLD", "ADD", "REDUCE", "EXIT", "PROTECT"]
        var valid: Bool {
            !execution_authorized && Set(actions.keys) == Set(Self.labels)
                && actions.values.allSatisfy { !$0.isEmpty }
        }
    }

    struct Evidence: Decodable {
        let inventory: [HoldingRow]?
        let inventory_complete: Bool?
        let account_id, connection_id: UUID
        let source: String
        let provider_at, received_at, orders_at: String?
        let stale: Bool?
        let positions, pending_orders, retained_closed_records, retained_executions: Int?
        let balance, equity, available: Amount?
        let summary: [String: Amount?]?
        struct Asset: Decodable {
            let asset: String?
            let available, total: Amount?
        }
        let balances: [Asset]?
    }

    let schema, mode: String
    let execution_authorized: Bool
    let connections: [Connection]
    let accounts: [Account]
    let retained_evidence: Evidence?

    enum Issue: Error { case mismatch }

    func connection(for account: Account) -> Connection? {
        connections.first { $0.id == account.connection_id }
    }

    static func decode(_ data: Data, selected: Account?) throws -> Self {
        let r = try JSONDecoder().decode(Self.self, from: data)
        guard r.schema == "oes.owner.registry.v1", r.mode == "STOPPED",
              !r.execution_authorized,
              Set(r.connections.map(\.id)).count == r.connections.count,
              Set(r.accounts.map(\.id)).count == r.accounts.count,
              r.connections.allSatisfy({ !$0.execution_authorized }),
              r.accounts.allSatisfy({ !$0.execution_authorized && ($0.suffix?.count ?? 0) <= 3 &&
                  ($0.connection_id == nil || r.connection(for: $0) != nil) })
        else { throw Issue.mismatch }
        if let a = selected {
            guard r.accounts.contains(a), let e = r.retained_evidence,
                  e.source == "RETAINED_ONLY", e.account_id == a.id,
                  e.connection_id == a.connection_id, e.inventory?.allSatisfy(\.valid) != false else { throw Issue.mismatch }
        } else if r.retained_evidence != nil { throw Issue.mismatch }
        return r
    }
}

extension OwnerRegistry {
    var krakenPairs: [[String: [UUID]]] {
        let candidates = accounts.filter { $0.broker == "kraken" && !$0.execution_authorized }
        func scoped(_ scope: String) -> [[UUID]] {
            candidates.compactMap { a in
                guard let c = connection(for: a), c.provider == "kraken", c.ownership == scope,
                      !c.execution_authorized else { return nil }
                return [a.id, c.id]
            }
        }
        let personal = scoped("personal")
        guard personal.count == 1 else { return [] }
        return scoped("business").map { ["personal": personal[0], "business": $0] }
    }
}

struct KrakenCapitalReview: Decodable {
    struct Holding: Decodable { let available, held: String? }
    struct Market: Decodable {
        let quantity, debit, friction, taker_pct: String
        let execution_authorized: Bool
    }
    struct Activity: Decodable {
        let rows, transfers, conversions: Int
        let deposits_net: [String: String]
    }
    let schema, mode, allocation, received_at: String
    let bindings: [String: [UUID]]
    let same_account, same_key, execution_authorized: Bool
    let holdings: [String: Holding]?
    let funds_at: String?
    let open_orders, margin_positions: Int?
    let markets: [String: Market]
    let activity: Activity?
    let reconciliation: [String: String]?
    struct Attention: Decodable {
        let state, qualification, direction, setup, min_base, spread_bps: String
        let score: Double?
        let margin_listed: Bool?
        let execution_authorized: Bool
    }
    struct Portfolio: Decodable {
        let holdings: [String: Holding]
        let inventory: [OwnerRegistry.HoldingRow]?
        let scope, funds_at, allocation: String
        let account_binding: [UUID]
        let open_orders, margin_positions: Int?
        let margin: [String: String]?
        let execution_authorized, borrowing_authorized: Bool
        let attention: [String: Attention]
        let markets: [String: Market]
        let activity: Activity?
        let reconciliation: [String: String]?
    }
    let portfolios: [String: Portfolio]?
    let excluded: [String]?
    let permissions: [[String]]

    static func checked(_ data: Data, expected: [String: [UUID]]) throws -> Self {
        let r = try JSONDecoder().decode(Self.self, from: data)
        guard r.permissions.count == 2, r.schema == "oes.kraken.review.v1", r.mode == "STOPPED", !r.execution_authorized,
              r.allocation == "0", r.bindings == expected, Set(expected.keys) == ["business","personal"],
              expected.values.allSatisfy({ $0.count == 2 }), Set(expected.values.flatMap { $0 }).count == 4,
              !r.same_key || r.same_account,
              r.markets.values.allSatisfy({ !$0.execution_authorized }),
              (r.same_account && r.same_key) || (r.holdings == nil && r.markets.isEmpty && r.activity == nil)
        else { throw OwnerRegistry.Issue.mismatch }
        if let portfolios = r.portfolios {
            let excluded = Set(r.excluded ?? [])
            guard Set(portfolios.keys).isDisjoint(with: excluded),
                  Set(portfolios.keys).union(excluded) == Set(expected.keys),
                  !r.same_account || portfolios["business"] == nil,
                  portfolios.allSatisfy({ key, p in
                      p.scope == key && p.account_binding == expected[key] &&
                      !p.execution_authorized && !p.borrowing_authorized && p.allocation == "0"
                      && p.inventory?.allSatisfy(\.valid) != false
                      && p.attention.values.allSatisfy({ !$0.execution_authorized })
                      && p.markets.values.allSatisfy({ !$0.execution_authorized })
                  }) else { throw OwnerRegistry.Issue.mismatch }
        }
        return r
    }
}
