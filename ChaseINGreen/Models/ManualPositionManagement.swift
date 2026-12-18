import Foundation

/// Manual management never derives authority from an account selection or role alone.
enum ManualPositionManagementPolicy {
    static func authorized(action: String, grants: [String]?) -> Bool {
        guard let grants else { return false }
        if action == "AMEND_PROTECTION" { return grants.contains("STOP_LOSS") && grants.contains("TAKE_PROFIT") }
        return grants.contains(action)
    }

    static func nativePositionID(externalID: String?, account: UUID, connection: UUID) -> String? {
        let prefix = "match_trader:\(connection.uuidString.lowercased()):\(account.uuidString.lowercased()):"
        guard let externalID, externalID.lowercased().hasPrefix(prefix), externalID.count > prefix.count else { return nil }
        return String(externalID.dropFirst(prefix.count))
    }

    static func blockerDescription(_ code: String) -> String {
        switch code {
        case "LIVE_MANAGEMENT_NOT_ACTIVATED": return "ChaseINGreen has disabled manual position management."
        case "ACCOUNT_TRADE_AUTHORIZATION_NOT_GRANTED": return "ChaseINGreen has no current manual approval for this account."
        case "ACTION_PROVIDER_QUALIFICATION_MISSING": return "ChaseINGreen has no current permission record for this action."
        case "CHASE_PROTECTED_ACCOUNT_READ_ONLY": return "ChaseINGreen protects this account as read-only."
        case "QUALIFICATION_CREDENTIAL_MISMATCH": return "Recorded operation qualification does not match this connection."
        case "PROVIDER_TRADING_ACCESS_UNAVAILABLE": return "Current account trading access could not be confirmed."
        case "PROVIDER_CLOSE_ONLY_RESTRICTION": return "Match-Trader reports close-only access."
        case "SCOPED_MANUAL_AUTHORIZATION_UNAVAILABLE": return "The saved ChaseINGreen approval does not cover this action."
        case "OPERATION_NOT_ACTIVATED_PENDING_QUALIFICATION": return "ChaseINGreen has disabled this operation."
        default: return code
        }
    }
    static func permits(_ profile: SessionCapabilityProfile?) -> Bool {
        BrokerRoomAccessPolicy.permits(profile)
    }
    static func accepts(account: UUID, connection: UUID, responseAccount: String, responseConnection: String,
                        generation: UInt64, currentGeneration: UInt64) -> Bool {
        UUID(uuidString: responseAccount) == account && UUID(uuidString: responseConnection) == connection
            && generation == currentGeneration
    }
}

enum ManualManagementAction: String, CaseIterable, Identifiable {
    case protection = "AMEND_PROTECTION"
    case stop = "STOP_LOSS", target = "TAKE_PROFIT", breakEven = "BREAK_EVEN"
    case partial = "PARTIAL_CLOSE", close = "CLOSE_POSITION", cancel = "CANCEL_PENDING"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .protection: "Manage Stop Loss and Take Profit"
        case .stop: "Manage Stop Loss"
        case .target: "Manage Take Profit"
        case .breakEven: "Move Stop to Entry (before costs)"
        case .partial: "Reduce Exposure / Partial Close"
        case .close: "Close Position"
        case .cancel: "Cancel Pending Order"
        }
    }
    var needsValue: Bool { [.protection, .stop, .target, .partial].contains(self) }
}

struct ManagementNumber: Decodable {
    let text: String
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let string = try? container.decode(String.self) { text = string }
        else { text = NSDecimalNumber(decimal: try container.decode(Decimal.self)).stringValue }
    }
}
struct ManualBrokerTarget: Decodable, Identifiable {
    let id: String
    let symbol: String
    let side: String
    let volume: ManagementNumber
    let openPrice: ManagementNumber?
    let slPrice: ManagementNumber?
    let tpPrice: ManagementNumber?
    let currentPrice: ManagementNumber?
    let profit: ManagementNumber?
    let netProfit: ManagementNumber?
}
struct ManualVerificationInstrument: Decodable {
    let symbol: String
    let volumeMin: ManagementNumber?
    let volumeStep: ManagementNumber?
}
struct ManualManagementContext: Decodable {
    let economics: ManualVerificationInstrument?
    let native_account: String
    let canonical_account: String
    let connection: String
    let observed_at: String
    let currency: String?
    let summary: ManualAccountSummary?
    let positions: [ManualBrokerTarget]
    let pending: [ManualBrokerTarget]
    let actions: [String: Bool]
    let disabled_reason: String?
    let action_blockers: [String: [String]]?
    let unresolved: [ManualManagementPreview]
}
struct ManualBrokerReceipt: Decodable {
    let http_status: Int?
    let error_code: String?
    let message: String
    let automatic_retry: Bool
}

struct ManualBrokerReadback: Decodable {
    var pending_verified, fill_verified, stop_verified: Bool?
    var evidenceSummary: String {
        if state == "FILL_OUTSIDE_APPROVED_LIMITS" || state == "FILL_VERIFIED_OUTSIDE_REVIEW_RANGE" {
            return "Fill outside approved limits. Review the position and protection now. Do not resubmit."
        }
        if verified && state == "PENDING_VERIFIED" && pending_verified == true && fill_verified != true {
            return "Pending order verified. Fill and protection unconfirmed."
        }
        if state == "PENDING_VERIFIED" {
            return "Pending status lacks independent confirmation. This is not a confirmed fill. Reconcile the original order."
        }
        if verified && fill_verified == true && pending_verified != true && state.hasPrefix("FILL_") {
            return stop_verified == true ? "Broker fill and stop verified." : "Broker fill verified. Stop unconfirmed."
        }
        return "Readback incomplete. Reconcile the original order before any new review. Do not resubmit."
    }
    let state: String
    let verified: Bool
}

struct ManualManagementPreview: Decodable, Identifiable {
    var id: String { intent_id }
    let intent_id: String
    let evidence_hash: String
    let account_id: String
    let connection_id: String
    let native_account_id: String
    let action: String
    let target_id: String
    let before: ManualBrokerTarget
    let changes: [String: ManagementNumber]
    let expires_at: String
    let observed_at: String
    let state: String
    let verified: Bool
    let broker_response: ManualBrokerReceipt?
    var outcomeMessage: String {
        if verified { return "Broker state independently reconciled." }
        if state == "rejected" { return (broker_response?.message ?? "Broker rejected this operation.") + " Resolve the reason before reviewing a new action. Nothing will be retried automatically." }
        return (broker_response?.message ?? "Unresolved broker result.") + " Check broker readback; do not resubmit."
    }
}

struct ManualManagementIntentStatus: Decodable {
    let intent: ManualManagementPreview
    let submission_attempted: Bool
    let confirmation_expired: Bool
    let can_review_new: Bool

    var safelyUnsubmitted: Bool {
        can_review_new && confirmation_expired && !submission_attempted
            && ["previewed", "expired"].contains(intent.state)
    }
}

struct OfficialManualTicketScope {
    let accountID: UUID
    let connectionID: UUID
}
struct OfficialManualTicketPreview: Decodable {
    let native_account_id, symbol, side, quantity, order_type: String
    let bid, ask, spread, entry_basis, stop_distance, observed_at, evidence_hash: String
    let state: String
    let can_submit: Bool
    let blockers: [String]
    let can_prepare: Bool?
    let execution_policy: String?
    let warnings: [String]?
    let account_protection: ManualAccountProtection?
    let confirmation_limits: ManualConfirmationLimits?
}

struct ManualConfirmationLimits: Decodable {
    let minimum_price, maximum_price: String
    let maximum_loss, maximum_margin, maximum_combined_risk: String?
    let fill_price_guaranteed: Bool
}

struct ManualAccountProtection: Decodable {
    let currency: String?
    let result: String
    let reasons: [String]
    let combined_risk, existing_risk, modeled_loss, required_margin: String?
    let free_margin, effective_leverage, drawdown_floor, daily_remaining_capacity: String?
    let daily_rule, rule_type, remaining_capacity: String?
}

struct ManualManagementQualification: Decodable {
    let qualified: Bool
    let execution_authorized: Bool
    let account_id: String
    let connection_id: String
    let target_id: String
    let action: String
    let blockers: [String]
}

/// Historical percentage/P&L arithmetic with explicit evidence prerequisites.
enum AquaProtectionDraftPolicy {
    static func normalizedPrice(_ text: String, precision: Int?) -> String? {
        guard let precision, (0...12).contains(precision),
              !text.contains(","), let number = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")),
              number > 0, !number.isNaN else { return nil }
        var source = number, rounded = Decimal()
        NSDecimalRound(&rounded, &source, precision, .plain)
        guard rounded > 0 else { return nil }
        return NSDecimalNumber(decimal: rounded).stringValue
    }
    static func price(current: Double?, side: String?, percent: Double, stop: Bool, fresh: Bool) -> Double? {
        guard fresh, let current, current.isFinite, current > 0, percent.isFinite, percent > 0,
              let side, ["BUY", "SELL", "LONG", "SHORT"].contains(side.uppercased()) else { return nil }
        let buy = ["BUY", "LONG"].contains(side.uppercased())
        let direction = stop ? (buy ? -1.0 : 1.0) : (buy ? 1.0 : -1.0)
        let result = current * (1 + direction * percent / 100)
        return result.isFinite && result > 0 ? result : nil
    }
    static func estimatedPL(current: Double?, entry: Double?, profit: Double?, proposed: Double, fresh: Bool) -> Double? {
        guard fresh, let current, let entry, let profit,
              [current, entry, profit, proposed].allSatisfy({ $0.isFinite }), abs(current-entry) > 0.000001 else { return nil }
        let value = profit / (current-entry) * (proposed-entry)
        return value.isFinite ? value : nil
    }
    static func observationDate(_ text: String) -> Date? {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: text) ?? ISO8601DateFormatter().date(from: text)
    }
}

struct ManualAccountSummary: Decodable {
    let freeFunds: ManagementNumber?
    let balance: ManagementNumber?
    let equity: ManagementNumber?
}
extension AquaProtectionDraftPolicy {
    static func percent(current: Double?, proposed: Double?, side: String?, stop: Bool, fresh: Bool) -> Double? {
        guard fresh, let current, let proposed, current.isFinite, proposed.isFinite, current > 0, proposed > 0,
              let side, ["BUY", "SELL", "LONG", "SHORT"].contains(side.uppercased()) else { return nil }
        let buy = ["BUY", "LONG"].contains(side.uppercased())
        let direction = stop ? (buy ? -1.0 : 1.0) : (buy ? 1.0 : -1.0)
        return (proposed / current - 1) * 100 / direction
    }
    static func accountImpact(equity: Double?, currentPL: Double?, proposedPL: Double?) -> Double? {
        guard let equity, let currentPL, let proposedPL,
            [equity, currentPL, proposedPL].allSatisfy({ $0.isFinite }) else { return nil }
        return equity - currentPL + proposedPL
    }
}

struct OfficialManualOrderStatus: Decodable {
    let intent: OfficialManualOrderIntent
    let submission_attempted, confirmation_expired, can_review_new: Bool
    var safeToReviewNew: Bool {
        can_review_new && (intent.state == "rejected" ||
            (!submission_attempted && confirmation_expired && ["previewed", "expired"].contains(intent.state)))
    }
}

struct OfficialManualOrderIntent: Decodable, Identifiable {
    var id: String { intent_id }
    let intent_id, evidence_hash, account_id, connection_id, native_account_id, expires_at, state: String
    let verified, automatic_retry, can_confirm: Bool
    let ticket: OfficialManualTicketPreview
    let broker_response: ManualBrokerReceipt?
    let result: ManualBrokerReadback?
    var outcomeMessage: String {
        if let result, verified || result.state == "FILL_OUTSIDE_APPROVED_LIMITS" || result.state == "FILL_VERIFIED_OUTSIDE_REVIEW_RANGE" {
            return result.evidenceSummary
        }
        if state == "rejected" { return (broker_response?.message ?? "Broker rejected this operation.") + " Resolve the reason before reviewing a new action. Nothing will be retried automatically." }
        return (broker_response?.message ?? "Submission/readback unresolved.") + " Check broker readback; do not resubmit."
    }
}

struct OfficialManualSizeCalculation: Decodable {
    let quantity, mode, modeled_loss, required_margin: String
    let account_id, connection_id: UUID
    let execution_authorized: Bool
    let ticket: OfficialManualTicketPreview
}

/// Saved owner-scoped selection only; no credentials, risk evidence or activation state.
struct InactiveCopyDraft: Codable {
    let master: UUID
    let followers: [UUID]
    let mode, quantity: String
    let savedAt: Date
    var connections: [String: String] = [:]
    var excludedMasterPositions: [String] = []
    static func connectionFingerprint(connection: String?, revision: Int?) -> String? {
        guard let connection, UUID(uuidString: connection) != nil, let revision else { return nil }
        return connection.lowercased() + ":" + String(revision)
    }
    func isEligible(roster: Set<UUID>) -> Bool {
        !followers.isEmpty && Set(followers).count == followers.count && !followers.contains(master)
            && roster.contains(master) && Set(followers).isSubset(of: roster)
            && ["DIRECT", "INTELLIGENT"].contains(mode)
    }
    func matchesConnections(_ current: [String: String]) -> Bool {
        let ids = Set(([master] + followers).map { $0.uuidString })
        return !connections.isEmpty && Set(connections.keys) == ids && connections == current
    }
}

enum CopyReadVerificationPolicy {
    static func isFresh(_ text: String, now: Date = Date()) -> Bool {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fractional = formatter.date(from: text)
        formatter.formatOptions = [.withInternetDateTime]
        guard let date = fractional ?? formatter.date(from: text) else { return false }
        return (0..<20).contains(now.timeIntervalSince(date))
    }
}

/// Display presets are quantity-first. Authorization and executable constraints
/// are independently revalidated by the server; these values are only drafts.
enum ManualPartialCloseDraft {
    static func quantity(total: Decimal, minimum: Decimal, step: Decimal, preset: Int) -> Decimal? {
        guard total > 0, minimum > 0, step > 0, (1..<100).contains(preset) else { return nil }
        var units = total * Decimal(preset) / 100 / step
        var rounded = Decimal()
        NSDecimalRound(&rounded, &units, 0, .plain)
        let quantity = rounded * step, remaining = total - quantity
        guard quantity >= minimum, quantity < total, remaining >= minimum else { return nil }
        var remainingUnits = remaining / step, integral = Decimal()
        NSDecimalRound(&integral, &remainingUnits, 0, .down)
        guard integral == remainingUnits else { return nil }
        return quantity
    }
    static func percent(quantity: Decimal, total: Decimal) -> Decimal? {
        guard total > 0, quantity > 0, quantity < total else { return nil }
        return quantity / total * 100
    }
}


/// Only an explicit PRE-SUBMISSION admission response may resume review.
/// Never retry confirmations, timeouts, generic 429s, or ambiguous mutations.
enum ManualReviewAdmissionRecovery {
    static func delay(for error: Error, attempt: Int, waited: Double) -> Double? {
        let failure = error as NSError
        guard attempt < 3, failure.domain == "APIService", failure.code == 429,
              failure.userInfo["manual_review_retry"] as? String == "admission-only",
              let seconds = failure.userInfo["retry_after_seconds"] as? Double,
              seconds.isFinite, seconds > 0, seconds <= 90, waited + seconds <= 90 else { return nil }
        return seconds
    }

    static func review<T>(operation: () async throws -> T,
                          waiting: (Double) async -> Void = { _ in },
                          sleep: (Double) async throws -> Void = {
                              try await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000))
                          }) async throws -> T {
        var attempt = 0
        var waited = 0.0
        while true {
            try Task.checkCancellation()
            do { return try await operation() }
            catch {
                guard let seconds = delay(for: error, attempt: attempt, waited: waited) else { throw error }
                attempt += 1; waited += seconds
                await waiting(seconds)
                try await sleep(seconds)
            }
        }
    }
}
