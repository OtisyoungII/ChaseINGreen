import Foundation

struct RossReview: Decodable {
    struct Pick: Identifiable, Decodable {
        let id, identity, phase, lifecycle, provenance, delivery: String
        let session: String?
        let rank: Int
        let price, expires, source: Double
        let score: Double?
        let fresh, eligible: Bool
        let families, reasons, strategy: [String]
        let capital_required, minimum_reference, risk_limit, entry, protection: String?
        var valid: Bool {
            !eligible && entry == nil && protection == nil && reasons.contains("STOP") &&
            (1...100).contains(rank) && price > 0 && !identity.isEmpty
        }
    }
    struct Latency: Decodable {
        struct Series: Decodable {
            let n: Int
            let p50, p95, p99, maximum: Double?
        }
        struct Rate: Decodable { let n: Int; let fraction: Double? }
        let source: String
        let count: Int
        let milliseconds: [String: Series]
        let slippage_bps: Series
        let rates: [String: Rate]
    }
    let latency: Latency?
    enum Invalid: Error { case rejected }
    let schema, mode: String
    let account_id, connection_id: UUID
    let execution_authorized: Bool
    let as_of: Double
    let rows: [Pick]

    static func checked(_ data: Data, account: UUID, connection: UUID) throws -> Self {
        let result = try JSONDecoder().decode(Self.self, from: data)
        guard result.schema == "oes.ross.auto/1", result.mode == "STOPPED",
              result.account_id == account, result.connection_id == connection,
              !result.execution_authorized, result.rows.count <= 32,
              Set(result.rows.map(\.id)).count == result.rows.count,
              result.rows.allSatisfy(\.valid) else { throw Invalid.rejected }
        return result
    }
}
