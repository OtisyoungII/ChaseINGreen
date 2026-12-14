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
    let exit_reviews: [RossExitReview]?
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
              result.rows.allSatisfy(\.valid), (result.exit_reviews?.count ?? 0) <= 32,
              Set(result.exit_reviews?.map(\.intent_id) ?? []).count == (result.exit_reviews?.count ?? 0),
              result.exit_reviews?.allSatisfy({ $0.account_id == account && $0.connection_id == connection &&
                  $0.exit_price > 0 && ["BUY","SELL"].contains($0.side) && $0.samples.count <= 8 &&
                  $0.closed > 0 && $0.closed <= result.as_of }) != false else { throw Invalid.rejected }
        return result
    }
}

struct RossExitReview: Decodable {
    struct Mark: Decodable {
        let observed: Double
        let price: Double
    }
    let account_id, connection_id, intent_id: UUID
    let side: String
    let exit_price: Double
    let symbol, state: String
    let closed: Double
    let invalidated, improved: Bool?
    let remaining_risk: String?
    let expires: Double?
    let samples: [String: Mark]
    static let checkpoints = [1, 5, 15, 30, 60, 180, 300, 900]
    func price(_ seconds: Int, now: Date) -> Double? {
        guard Self.checkpoints.contains(seconds), let m = samples[String(seconds)],
              m.price > 0, m.observed <= now.timeIntervalSince1970,
              (0..<1).contains(m.observed - closed - Double(seconds)) else { return nil }
        return m.price
    }
}
