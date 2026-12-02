import Foundation

struct MarketRegimeAssessment: Codable {
    let symbol: String?
    let broaderTrend: String?
    let currentRegime: String?
    let entryCondition: String?
    let confidence: Int?
    let timeframeAgreement: String?
    let momentumState: String?
    let structureState: String?
    let volatilityState: String?
    let rangeState: String?
    let breakoutState: String?
    let directionalEfficiency: Double?
    let reasonCodes: [String]?
    let warnings: [String]?
    let updatedAt: String?
    let sourceFreshness: String?
    enum CodingKeys: String, CodingKey {
        case symbol, confidence, warnings
        case broaderTrend = "broader_trend", currentRegime = "current_regime", entryCondition = "entry_condition"
        case timeframeAgreement = "timeframe_agreement", momentumState = "momentum_state", structureState = "structure_state"
        case volatilityState = "volatility_state", rangeState = "range_state", breakoutState = "breakout_state"
        case directionalEfficiency = "directional_efficiency", reasonCodes = "reason_codes"
        case updatedAt = "updated_at", sourceFreshness = "source_freshness"
    }
}

struct MarketTimeframeEvidence: Codable {
    let effectiveTimeframe: String?
    let sourceTimeframe: String?
    let provider: String?
    let dataStatus: String?
    let finality: String?
    let confirmationEligible: Bool?
    let confirmationThrough: String?
    let pathDirection: String?
    let latestChangeDirection: String?
    let provisionalCount: Int?
    let fallbackUsed: Bool?
    enum CodingKeys: String, CodingKey {
        case provider, finality
        case effectiveTimeframe = "effective_timeframe", sourceTimeframe = "source_timeframe"
        case dataStatus = "data_status", confirmationEligible = "confirmation_eligible"
        case confirmationThrough = "confirmation_through", pathDirection = "path_direction"
        case latestChangeDirection = "latest_change_direction", provisionalCount = "provisional_count", fallbackUsed = "fallback_used"
    }
}

struct MarketEvidenceContext: Codable {
    let status: String?
    let confirmed: Bool?
    let confirmationThrough: String?
    let timeframes: [String: MarketTimeframeEvidence]?
    enum CodingKeys: String, CodingKey {
        case status, confirmed, timeframes
        case confirmationThrough = "confirmation_through"
    }
}

struct MarketDecisionSemantics: Codable {
    var mechanics: MarketMechanicsBlock? = nil
    let version: String?
    let directionalThesis: String?
    let directionSource: String?
    let regimeAssessment: MarketRegimeAssessment?
    let entryQuality: String?
    let entryGrade: Int?
    let permissionSource: String?
    let entrySide: String?
    let entryAllowed: Bool?
    let shouldTrade: Bool?
    let shouldWait: Bool?
    let shouldAvoid: Bool?
    let riskScore: Int?
    let evidence: MarketEvidenceContext?
    enum CodingKeys: String, CodingKey {
        case version, evidence, mechanics
        case directionalThesis = "directional_thesis", directionSource = "direction_source"
        case regimeAssessment = "regime_assessment", entryQuality = "entry_quality", entryGrade = "entry_grade"
        case permissionSource = "permission_source", entrySide = "entry_side", entryAllowed = "entry_allowed"
        case shouldTrade = "should_trade", shouldWait = "should_wait", shouldAvoid = "should_avoid", riskScore = "risk_score"
    }
}

/// Presentation only. This policy never authorizes broker execution.
struct MarketDecisionPresentationPolicy {
    enum Direction: String { case bullish, bearish, mixed, unknown }
    struct Presentation {
        let direction: Direction
        let action: String
        let entryQuality: String
        let regime: String
        let entryCondition: String
        let evidenceStatus: String
        let confirmationThrough: String?
        let entryConfirmed: Bool
    }
    static func direction(_ value: String?) -> Direction {
        switch value?.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) {
        case "bullish", "long", "buy", "up", "call": return .bullish
        case "bearish", "short", "sell", "down", "put": return .bearish
        case "mixed", "neutral", "sideways": return .mixed
        default: return .unknown
        }
    }
    static func preTrade(_ value: PreTradeContextResponse) -> Presentation {
        project(value.marketSemantics, legacyDirection: value.directionSignal,
                quality: value.setupQuality, allowed: value.canEnter, trade: nil,
                wait: !value.canEnter, avoid: nil, side: value.setupBias, requiresPlan: false,
                analyticalDirection: value.directionEvidence.map { $0.evidenceConfirmed == true ? ($0.direction ?? "unknown") : "unknown" })
    }
    static func traderOS(_ value: TraderOSResponse?) -> Presentation {
        project(value?.marketSemantics,
                legacyDirection: value?.marketState?.regimeAssessment?.broaderTrend ?? value?.marketState?.trendDirection,
                quality: nil, allowed: value?.decision?.entryAllowed, trade: value?.executionPlan?.shouldTrade,
                wait: value?.decision?.shouldWait, avoid: value?.decision?.shouldAvoid,
                side: value?.executionPlan?.side, requiresPlan: true,
                legacyRegime: value?.marketState?.regimeAssessment)
    }
    private static func validTimestamp(_ value: String?) -> Bool {
        guard let value else { return false }
        let formatter = ISO8601DateFormatter()
        if formatter.date(from: value) != nil { return true }
        formatter.formatOptions.insert(.withFractionalSeconds)
        return formatter.date(from: value) != nil
    }
    private static func project(_ semantics: MarketDecisionSemantics?, legacyDirection: String?,
                                quality: String?, allowed: Bool?, trade: Bool?, wait: Bool?, avoid: Bool?,
                                side: String?, requiresPlan: Bool, legacyRegime: MarketRegimeAssessment? = nil, analyticalDirection: String? = nil) -> Presentation {
        let s = semantics?.version == "market_semantics_v1" ? semantics : nil
        let thesis = direction(analyticalDirection ?? s?.directionalThesis ?? legacyDirection)
        let evidence = s?.evidence
        let mechanics = s?.mechanics?.version == "market_mechanics_v1" ? s?.mechanics : nil
        let frames = mechanics?.timeframes ?? []
        let confirmed = mechanics != nil
            ? !frames.isEmpty && frames.allSatisfy { $0.quality == "available" && $0.finality == "closed" && validTimestamp($0.candle_close) }
            : evidence?.confirmed == true && evidence?.status == "available" && validTimestamp(evidence?.confirmationThrough)
        let sideDirection = direction(side)
        let conflict = (requiresPlan && allowed != nil && trade != nil && allowed != trade)
            || (s?.entryAllowed != nil && s?.entryAllowed != allowed)
            || (requiresPlan && s?.shouldTrade != nil && s?.shouldTrade != trade)
            || (s?.entrySide != nil && direction(s?.entrySide) != sideDirection)
            || (allowed == true && (wait == true || avoid == true || s?.shouldWait == true || s?.shouldAvoid == true))
        var action = "WAIT"
        var entryConfirmed = false
        let mechanicsBlocked = mechanics != nil && (sideDirection == .bullish
            ? mechanics?.long_permission != true : mechanics?.short_permission != true)
        if mechanicsBlocked { action = "WAIT — " + CustomerPresentation.entrySafety(mechanics?.entry_safety) }
        else if conflict { action = "WAIT — DECISION / PLAN CONFLICT" }
        else if avoid == true || s?.shouldAvoid == true { action = "NEW ENTRY BLOCKED" }
        else if allowed == true && (!requiresPlan || trade == true) {
            if !confirmed { action = "NO CONFIRMED ACTION" }
            else if sideDirection == .bullish { action = "LONG ENTRY WATCH"; entryConfirmed = true }
            else if sideDirection == .bearish { action = "SHORT ENTRY WATCH"; entryConfirmed = true }
            else { action = "NO CONFIRMED ACTION" }
        } else if allowed == nil { action = "NO CONFIRMED ACTION" }
        return Presentation(direction: thesis, action: action,
                            entryQuality: CustomerPresentation.entryCondition(s?.entryQuality ?? quality),
                            regime: CustomerPresentation.regime(s?.regimeAssessment?.currentRegime ?? legacyRegime?.currentRegime),
                            entryCondition: CustomerPresentation.entryCondition(s?.regimeAssessment?.entryCondition ?? legacyRegime?.entryCondition),
                            evidenceStatus: CustomerPresentation.dataQuality(mechanics?.confidence?.data_quality ?? evidence?.status),
                            confirmationThrough: mechanics == nil ? evidence?.confirmationThrough : nil,
                            entryConfirmed: entryConfirmed)
    }
}

/// Structural evidence is advisory; it never grants entry or execution permission.
struct DirectionalEvidence: Codable {
    let direction: String?
    let strength: String?
    let phase: String?
    let evidenceConfirmed: Bool?
    let currentPressure: String?
    let asOf: String?
    enum CodingKeys: String, CodingKey {
        case direction, strength, phase
        case evidenceConfirmed = "evidence_confirmed", currentPressure = "current_pressure", asOf = "as_of"
    }
    var title: String {
        guard evidenceConfirmed == true else { return "UNAVAILABLE" }
        switch direction { case "up": return "UP · Bullish"; case "down": return "DOWN · Bearish"
        case "sideways": return "SIDEWAYS · Mixed structure"; default: return "UNAVAILABLE" }
    }
    var symbol: String {
        guard evidenceConfirmed == true else { return "questionmark.circle" }
        switch direction { case "up": return "arrow.up.circle.fill"; case "down": return "arrow.down.circle.fill"
        case "sideways": return "arrow.left.and.right.circle.fill"; default: return "questionmark.circle" }
    }
}
