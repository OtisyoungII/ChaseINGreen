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

    struct Evidence: Decodable {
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
                  e.connection_id == a.connection_id else { throw Issue.mismatch }
        } else if r.retained_evidence != nil { throw Issue.mismatch }
        return r
    }
}
