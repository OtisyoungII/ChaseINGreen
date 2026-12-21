import Foundation

struct RobinhoodTradeProposal: Decodable, Identifiable {
    let id: String
    let proposal_hash: String
    let account_suffix: String
    let symbol: String
    let side: String
    let quantity: String
    let order_type: String
    let requested_price: String?
    let estimated_notional: String
    let estimated_fee: String
    let market_reference: String
    let maximum_capital_at_risk: String?
    let risk_note: String
    let protection: String
    let blockers: [String]
    let state: String
    let market_at: String
    let expires_at: String
    let reasoning: String
    let execution_authorized: Bool
    let can_confirm: Bool
    let broker_order_id: String?
    let canonical_account_id, connection_id: String?
    let lifecycle: Lifecycle?

    struct Lifecycle: Decodable {
        struct Fill: Decodable {
            let quantity, price, timestamp: String
        }
        struct Timing: Decodable {
            let provider_response, total_fill, total_reconciliation: Double?
        }
        let resolution, actual_fee, average_fill: String?
        let executions: [Fill]?
        let latency_ms: Timing?
    }

    func matches(connection: String, account: String, suffix: String) -> Bool {
        guard let cid = UUID(uuidString: connection), let aid = UUID(uuidString: account),
              UUID(uuidString: id) != nil, !suffix.isEmpty else { return false }
        return UUID(uuidString: connection_id ?? "") == cid
            && UUID(uuidString: canonical_account_id ?? "") == aid && account_suffix == suffix
    }


    func permitsConfirmation(at now: Date) -> Bool {
        guard can_confirm, execution_authorized, blockers.isEmpty, state == "previewed",
              let expires = Self.date(expires_at) else { return false }
        return now < expires && currentQuote(at: now)
    }
    static func date(_ value: String) -> Date? {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: value) ?? ISO8601DateFormatter().date(from: value)
    }
    static func blockerText(_ code: String) -> String {
        switch code {
        case "MANUAL_EXECUTION_DISABLED", "FIRST_LIVE_TEST_NOT_AUTHORIZED": return "Manual submission is unavailable. No order was sent."
        case "INSUFFICIENT_BUYING_POWER": return "Insufficient Robinhood Crypto buying power. Stock holdings are outside this account view."
        case "INSUFFICIENT_CRYPTO_HOLDINGS_NO_SHORTING": return "Not enough available crypto to sell. Short selling is not supported."
        case "PROPOSAL_EXPIRED", "MARKET_EVIDENCE_STALE", "ACCOUNT_EVIDENCE_STALE": return "Evidence expired. Prepare a fresh review before confirming."
        case "ATTACHED_PROTECTION_UNAVAILABLE": return "Attached entry protection is unavailable in this release."
        case "OPEN_ORDER_REQUIRES_RECONCILIATION": return "An existing broker order requires reconciliation."
        case "ALREADY_SUBMITTED_OR_UNRESOLVED": return "Submission already attempted. Check broker readback; never submit again."
        default: return code.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }
}

extension RobinhoodTradeProposal {
    var netEstimate: Decimal? {
        Self.netEstimate(side: side, notional: estimated_notional, fee: estimated_fee)
    }

    static func netEstimate(side: String, notional: String, fee: String) -> Decimal? {
        let locale = Locale(identifier: "en_US_POSIX")
        guard ["BUY", "SELL"].contains(side),
              [notional, fee].allSatisfy({ $0.range(of: #"^[0-9]+(\.[0-9]+)?$"#, options: .regularExpression) != nil }),
              let value = Decimal(string: notional, locale: locale), let cost = Decimal(string: fee, locale: locale),
              value > 0, cost >= 0 else { return nil }
        return side == "BUY" ? value + cost : value - cost
    }

    func currentQuote(at now: Date) -> Bool {
        guard let stamp = Self.date(market_at), let expiry = Self.date(expires_at) else { return false }
        return (0..<15).contains(now.timeIntervalSince(stamp)) && now < expiry
    }
}
