import Foundation

struct ScreenerInstrument: Decodable, Hashable, Sendable {
    let canonicalId: String
    let symbol: String
    let name: String
    let assetClass: String
    let instrumentType: String
    let provider: String
    let providerSymbol: String
    let venue: String?
    let currency: String
    let contractIdentity: String?
    let identityNote: String?

    // Explicit provider symbols, never display aliases such as NAS100/US30.
    var navigationSymbol: String { provider == "kraken" ? symbol : providerSymbol }
    var supportedNavigation: Bool {
        ["yahoo", "kraken"].contains(provider) && !navigationSymbol.isEmpty && !canonicalId.isEmpty
    }
}

struct ScreenerCandidate: Decodable, Identifiable, Sendable {
    let instrument: ScreenerInstrument
    let rank: Int?
    let score: Double?
    let direction: String
    let state: String
    let reasons: [String]
    let freshness: String
    let executionAuthority: Bool
    let relativePerformance: ScreenerRelativePerformance?
    let activity: ScreenerActivityEvidence?
    let recovery: ScreenerRecoveryEvidence?
    let qualification: String?
    let evaluated: Bool?
    let observation: ScreenerObservation?
    let candleObservedAt: String?
    let scoreComponents: [String: ScreenerScoreComponent]?
    let thesis: ScreenerThesis?
    var id: String { instrument.canonicalId }
    var qualificationLabel: String {
        if let qualification { return qualification.replacingOccurrences(of: "_", with: " ") }
        if freshness == "stale" { return "stale" }
        if score != nil { return "ranked" }
        if reasons.contains("DIRECTION_MIXED") { return "neutral" }
        return "insufficient evidence"
    }
    func isRanked(at date: Date, generationStale: Bool) -> Bool {
        guard !generationStale, freshness == "fresh", score != nil,
              qualification == nil || qualification == "ranked" else { return false }
        if let observation {
            guard let observed = screenerDate(observation.observedAt),
                  (0...300).contains(date.timeIntervalSince(observed)) else { return false }
        }
        if let candleObservedAt {
            guard let closed = screenerDate(candleObservedAt),
                  (0...1800).contains(date.timeIntervalSince(closed)) else { return false }
        }
        return true
    }
    var displayReasons: [String] { displayReasons(stale: false) }
    func displayReasons(stale: Bool) -> [String] {
        if stale {
            return (relativePerformance == nil ? [] : ["Relative performance is stale"])
                + (recovery == nil ? [] : ["Recovery evidence is stale"])
                + ["Market evidence is stale"]
        }
        let technical = stale ? ["Market evidence is stale"] : reasons.map(Self.reasonLabel)
        let riskCodes = Set(["DATA_STALE", "DATA_UNAVAILABLE", "BREAK_FAILED", "EXTENDED_FROM_STRUCTURE"])
        var risk = reasons.filter { riskCodes.contains($0) }.map(Self.reasonLabel)
        let remaining = (stale ? [] : reasons).filter { !riskCodes.contains($0) }.map(Self.reasonLabel)
        var discovery: [String] = []
        if let recovery, let warning = recovery.warning(stale: stale) { risk.append(warning) }
        if let recovery, let reason = recovery.reasonLabel(stale: stale) { discovery.append(reason) }
        if let activity, let reason = activity.reasonLabel(stale: stale) { discovery.append(reason) }
        if let relativePerformance { discovery.append(relativePerformance.reasonLabel(stale: stale)) }
        if activity == nil && recovery == nil && relativePerformance == nil { return Array(technical.prefix(4)) }
        var seen = Set<String>()
        return Array((risk + discovery + remaining).filter { seen.insert($0).inserted }.prefix(4))
    }
    static func reasonLabel(_ code: String) -> String {
        switch code {
        case "LONG_MOMENTUM": "Bullish momentum"
        case "SHORT_MOMENTUM": "Bearish momentum"
        case "LONG_STRUCTURE": "Bullish range structure"
        case "SHORT_STRUCTURE": "Bearish range structure"
        case "BREAKOUT_CONFIRMED": "Closed-candle breakout"
        case "BREAKDOWN_CONFIRMED": "Closed-candle breakdown"
        case "BREAK_FAILED": "Price returned inside broken structure"
        case "EXTENDED_FROM_STRUCTURE": "Extended from structure"
        case "NOT_EVALUATED": "Not evaluated within this scan budget"
        case "PROVIDER_UNAVAILABLE": "Provider evidence unavailable"
        case "CANDLE_STALE": "Closed-candle evidence is stale"
        case "DATA_STALE": "Market evidence is stale"
        case "DATA_UNAVAILABLE": "Market evidence unavailable"
        case "DIRECTION_MIXED": "Directional evidence mixed"
        case "INSUFFICIENT_CLOSED_EVIDENCE": "Insufficient closed-candle evidence"
        default: "Additional evidence unavailable"
        }
    }
}

struct ScreenerGeneration: Decodable, Sendable {
    let generationId: String
    let universeId: String
    let scoringPolicy: String
    let evaluatedAt: String
    let observedAt: String?
    let expiresAt: String
    let status: String
    let universeCount: Int
    let observedCount: Int
    let rankedCount: Int
    let scannedCount: Int?
    let evaluatedCount: Int?
    let displayedCount: Int?
    let unavailableCount: Int?
    let filteredCount: Int?
    let coverageCounts: [String: Int]?
    let candidates: [ScreenerCandidate]
    func isExpired(at date: Date = Date()) -> Bool {
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fractional = parser.date(from: expiresAt)
        parser.formatOptions = [.withInternetDateTime]
        guard let expiry = fractional ?? parser.date(from: expiresAt) else { return true }
        return status == "stale" || date >= expiry
    }
    func filtered(asset: String, direction: String) -> [ScreenerCandidate] {
        candidates.filter { (asset == "ALL" || $0.instrument.assetClass == asset)
            && (direction == "BOTH" || $0.direction == direction) }
    }
}

struct ScreenerResponse: Decodable, Sendable {
    let availability: String?
    let status: String
    let generation: ScreenerGeneration?
    static func decode(_ data: Data) throws -> Self {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(Self.self, from: data)
    }
}


// Optional additive contract; old Phase 1 responses continue decoding unchanged.
struct ScreenerReturnWindow: Decodable, Sendable {
    let instrument: ScreenerInstrument
    let sessionPolicy: String
    let sessionId: String
    let sessionStart: String
    let sessionEnd: String
    let startAt: String
    let endAt: String
    let startPrice: Double
    let endPrice: Double
    let observedAt: String
    let retrievedAt: String
    let informationAvailableAt: String
    let expiresAt: String
    let source: String
    let sampleCount: Int
    let expectedCount: Int
    let limitations: [String]
}

struct ScreenerRelativePerformance: Decodable, Sendable {
    let schemaVersion: String
    let benchmarkPolicyVersion: String
    let calculationVersion: String
    let status: String
    let reason: String
    let benchmark: ScreenerInstrument?
    let instrumentWindow: ScreenerReturnWindow?
    let benchmarkWindow: ScreenerReturnWindow?
    let instrumentReturnPct: Double?
    let benchmarkReturnPct: Double?
    let relativeReturnPercentagePoints: Double?
    let interpretation: String?
    let alignmentToleranceSeconds: Int
    let neutralTolerancePercentagePoints: Double
    let informationAvailableAt: String?
    let expiresAt: String?
    let coverage: String
    let limitations: [String]

    func reasonLabel(stale: Bool) -> String {
        if stale || status == "STALE" { return "Relative performance is stale" }
        if status == "NOT_APPLICABLE" { return "No comparison benchmark defined" }
        guard schemaVersion == "relative-performance-v1", status == "AVAILABLE", coverage == "complete",
              let benchmark, let value = relativeReturnPercentagePoints, value.isFinite,
              let window = instrumentWindow, let other = benchmarkWindow,
              window.startAt == other.startAt, window.endAt == other.endAt,
              window.sessionPolicy == other.sessionPolicy else {
            return "Relative performance unavailable"
        }
        let basis: String
        switch window.sessionPolicy {
        case "us-regular-first-15m-close-v1": basis = "since first regular 15m close"
        case "crypto-utc-rolling-60m-closed-15m-v1": basis = "over closed 60m · UTC"
        default: return "Relative performance unavailable"
        }
        let name = benchmark.providerSymbol == "^GSPC" ? "S&P 500" : benchmark.symbol
        let amount = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), abs(value))
        switch interpretation {
        case "OUTPERFORMING" where value > neutralTolerancePercentagePoints:
            return "Outperforming \(name) by \(amount)pp \(basis)"
        case "UNDERPERFORMING" where value < -neutralTolerancePercentagePoints:
            return "Underperforming \(name) by \(amount)pp \(basis)"
        case "NEUTRAL" where abs(value) <= neutralTolerancePercentagePoints + 1e-12:
            return "Tracking \(name) within 0.05pp \(basis)"
        default: return "Relative performance unavailable"
        }
    }
}


struct ScreenerActivityEvidence: Decodable, Sendable {
    let instrument: ScreenerInstrument
    let calculationVersion: String
    let status: String
    let reason: String
    let sessionPolicy: String?
    let volumeUnit: String?
    let source: String?
    let sampleCount: Int
    let expectedSampleCount: Int
    let currentCumulativeVolume: Double?
    let historicalMedianCumulativeVolume: Double?
    let rvol: Double?
    let participation: String?
    let cutoffAt: String?
    let observedAt: String?
    let retrievedAt: String?
    let informationAvailableAt: String?
    let expiresAt: String?
    let coverage: String
    let liquidityStatus: String
    let limitations: [String]

    func reasonLabel(stale: Bool) -> String? {
        guard !stale, calculationVersion == "same-cutoff-median-volume-v1", status == "AVAILABLE",
              coverage == "complete", sampleCount == 20, expectedSampleCount == 20,
              let rvol, rvol.isFinite, rvol >= 0 else { return nil }
        let value = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), rvol)
        switch sessionPolicy {
        case "us-provider-regular-15m-volume-v1": return "Volume \(value)× same-time median · regular session"
        case "kraken-UTC-day-closed-60m-volume-v1": return "Kraken volume \(value)× same-time median · closed UTC hour"
        default: return nil
        }
    }
}

struct ScreenerRecoveryEvidence: Decodable, Sendable {
    let instrument: ScreenerInstrument
    let calculationVersion: String
    let status: String
    let reason: String
    let state: String?
    let qualifies: Bool
    let drawdownLookback: Int
    let minimumObservations: Int
    let baseLookback: Int
    let emaPeriod: Int
    let drawdownThresholdPct: Double
    let observedAt: String?
    let retrievedAt: String?
    let informationAvailableAt: String?
    let expiresAt: String?
    let source: String?
    let baseOriginAt: String?
    let priorDrawdownPct: Double?
    let supportLevel: Double?
    let invalidationLevel: Double?
    let reclaimLevel: Double?
    let emaValue: Double?
    let higherLow: Bool
    let failedBreakdown: Bool
    let momentumImproving: Bool
    let relativeTurn: Bool
    let participationElevated: Bool
    let limitations: [String]

    func warning(stale: Bool) -> String? {
        if stale || status == "STALE" { return "Recovery evidence is stale" }
        guard status == "AVAILABLE", calculationVersion == "closed-daily-recovery-v1" else { return nil }
        if reason == "CURRENT_PRICE_BELOW_INVALIDATION" { return "Recovery paused · current price below support" }
        if reason == "CURRENT_PRICE_EXTENDED" { return "Recovery extended at current price" }
        if state == "INVALIDATED" { return "Recovery invalidated · defining structure failed" }
        if state == "EXTENDED" { return "Recovery extended · not an early recovery candidate" }
        return nil
    }
    func reasonLabel(stale: Bool) -> String? {
        guard !stale, status == "AVAILABLE", calculationVersion == "closed-daily-recovery-v1", qualifies else { return nil }
        switch state {
        case "RECLAIMING": return "Recovery reclaim confirmed on closed daily bar"
        case "RECOVERING": return "Recovery structure improving · closed daily evidence"
        default: return nil
        }
    }
}

// The snapshot is immutable and contains no account or execution authority.
struct DiscoverSnapshot: Sendable {
    let generationId: String
    let evaluatedAt: String
    let expiresAt: String
    let candidate: ScreenerCandidate
    init(generation: ScreenerGeneration, candidate: ScreenerCandidate) {
        generationId = generation.generationId
        evaluatedAt = generation.evaluatedAt
        expiresAt = generation.expiresAt
        self.candidate = candidate
    }
}
struct ScreenerObservation: Decodable, Sendable {
    let price: Double
    let previousPrice: Double?
    let volume: Double?
    let observedAt: String?
    let retrievedAt: String
    let movementBasis: String
}
struct ScreenerScoreComponent: Decodable, Sendable {
    let contribution: Double
    let maximum: Double
    let measuredValue: Double
    let unit: String
}
struct ScreenerThesis: Decodable, Sendable {
    let whyThis: String
    let whyNow: String
    let confirmation: String
    let invalidation: String
    let timingRisk: String
}
func screenerDate(_ string: String?) -> Date? {
    guard let string else { return nil }
    return (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(string))
        ?? (try? Date.ISO8601FormatStyle().parse(string))
}

// Owned by the chart view. Replacement and disappearance cancel every child
// request; callers also guard publication against cancellation/generation IDs.
@MainActor final class DiscoverRequestLifetime {
    private var tasks: [Task<Void, Never>] = []
    func add(_ task: Task<Void, Never>) { tasks.append(task) }
    func cancel() {
        tasks.forEach { $0.cancel() }
        tasks.removeAll()
    }
    var count: Int { tasks.count }
}

struct MarketScan: Decodable, Sendable {
    struct Venue: Decodable, Identifiable, Sendable {
        let id, broker, venue, product, native, currency, symbol, asset, session: String
        let direction, quote, action, state: String
        let executionAuthority: Bool
        let price, observed, expires: Double
        let changePct, volume24H, relativePp, relativeUntil: Double?
        let benchmark: String?
        var valid: Bool {
            broker == "kraken" && venue == broker && product == "spot" && asset == "CRYPTO"
                && currency == "USD" && session == "24h" && !native.isEmpty && !symbol.isEmpty
                && id == broker + ":" + native + ":" + product && price > 0 && observed > 0
                && expires > observed && expires - observed <= 300.001
                && !executionAuthority && action == "NO_TRADE" && quote == "informational"
        }
    }
    struct Catalog: Decodable, Sendable {
        let provider: String
        let count, freshTickers, withoutVerifiedQuote: Int?
        let receivedAt, expires: Double?
        let executionAuthority: Bool

        func count(at date: Date, for source: String) -> Int? {
            guard !executionAuthority, provider == source, let count, count > 0,
                  let receivedAt, let expires, expires - receivedAt <= 300.001,
                  receivedAt <= date.timeIntervalSince1970, date.timeIntervalSince1970 < expires else { return nil }
            return count
        }
    }
    var krakenCatalog: Catalog? = nil
    var venueCatalog: Catalog? = nil
    var venueObservations: [Venue]? = nil

    struct Row: Decodable, Identifiable, Sendable {
        let instrument: Instrument
        let observation: Observation
        let freshness: String?
        var market: Market
        let executionAuthority: Bool
        var id: String { instrument.canonicalId }
        var premarket: Bool { observation.session == "PRE" }
        var gold: Bool {
            ["GC=F", "MGC=F", "XAUUSD", "XAU/USD"].contains(instrument.symbol)
                && ["FUTURE","FX","COMMODITY"].contains(instrument.assetClass)
        }
        func delivery(at now: Date, expired: Bool) -> String {
            if observation.delivery == "historical" { return "Historical" }
            guard freshness == "fresh", let source = screenerDate(observation.observedAt), source <= now,
                  let cutoff = screenerDate(market.staleAt), cutoff > now, !expired else { return "Stale" }
            if observation.delivery == "delayed" { return "Delayed" }
            if observation.delivery == "live" && now.timeIntervalSince(source) < 60 { return "Live observation" }
            return "Delay unknown"
        }
    }
    struct Instrument: Decodable, Sendable {
        let canonicalId, symbol, provider, assetClass, currency: String
        let venue, contractIdentity: String?
    }
    struct Observation: Decodable, Sendable {
        let price: Double
        let session, observedAt, delivery: String
    }
    struct Insight: Decodable, Sendable {
        let version, direction, phase, reason, risk: String
        let rank: Int?
    }
    struct Market: Decodable, Sendable {
        let oes: Insight?
        let source: String
        let phase: String?
        let families: [String]?
        let signalAt, signalUntil, signalPrice: Double?
        let signalRank: Int?
        let name, staleAt: String?
        let gap, volume, avg, float, dailyRatio, low, high, momentumPct: Double?
        let sessionVolume, completedRegularRvol: Double?
        let completedRegularCutoff: String?
        var rvol: Double?
    }
    private(set) var candidates: [Row]
    let missing: [String]
    let news: Bool
    let expiresAt, evaluatedAt: String
    var valid: Bool {
        let rows = venueObservations ?? []
        guard rows.count <= 16, rows.allSatisfy({ $0.valid }),
              Set(rows.map(\.id)).count == rows.count else { return false }
        let hasCatalog = krakenCatalog?.count(at: Date(), for: "kraken") != nil ||
            venueCatalog?.count(at: Date(), for: "crypto_com") != nil
        return (!candidates.isEmpty || ((!rows.isEmpty || hasCatalog) && missing.contains("broad_market"))) && candidates.count <= 256 && Set(candidates.map(\.id)).count == candidates.count &&
        candidates.allSatisfy { !$0.executionAuthority && $0.instrument.provider == "yahoo" && $0.instrument.currency == "USD" &&
            $0.id == "yahoo:" + $0.instrument.symbol && !$0.instrument.symbol.isEmpty && $0.observation.price > 0 }
    }
}

extension MarketScan.Row {
    var insight: MarketScan.Insight? {
        guard let value = market.oes, value.version == "oes.discover/1" else { return nil }
        return value
    }
    var bias: String {
        if let value = insight?.direction { return value }
        guard let change = market.momentumPct, change.isFinite, change != 0 else { return "NEUTRAL" }
        return change > 0 ? "LONG" : "SHORT"
    }
    var exactStock: Bool {
        instrument.assetClass == "STOCK" && instrument.provider == "yahoo" &&
        instrument.currency == "USD" && instrument.canonicalId == "yahoo:" + instrument.symbol &&
        instrument.venue?.isEmpty == false && instrument.contractIdentity == nil && !executionAuthority
    }
    var explanation: String {
        if let insight { return insight.reason + " · " + insight.risk }
        let move = bias == "LONG" ? "Rising" : bias == "SHORT" ? "Falling" : "Flat or unclear"
        let reference = observation.session == "REGULAR" ? "previous close" : "regular close"
        return move + " vs " + reference + " · setup unconfirmed"
    }
}

struct MarketFilters: Equatable {
    var broker = "ALL"
    var asset = "ALL"

    func acceptsVenue(_ row: MarketScan.Venue, at now: Date) -> Bool {
        row.valid && row.observed <= now.timeIntervalSince1970 && now.timeIntervalSince1970 < row.expires
            && (broker == "ALL" || broker == row.broker) && (asset == "ALL" || asset == row.asset)
            && (direction == "BOTH" || direction == row.direction)
            && (session == "ALL" || session == row.session)
            && accepts(price: row.price, volume: nil, float: nil, move: row.changePct,
                       gapPct: nil, rvol: nil, average: nil, pre: false)
    }

    var direction = "BOTH"
    var session = "ALL"
    var minimum = "", maximum = "", shares = "", floatLimit = "", momentum = "", gap = "", relative = ""
    var liquidity = ""
    var premarket = false
    var fields: [String] { [minimum, maximum, shares, floatLimit, momentum, gap, relative, liquidity] }
    var valid: Bool {
        for (i, value) in fields.enumerated() where !value.isEmpty {
            guard let n = Double(value), n.isFinite, i == 4 || i == 5 || n >= 0 else { return false }
        }
        return (Double(minimum) ?? 0) <= (Double(maximum) ?? .infinity)
    }
    func accepts(price: Double?, volume: Double?, float: Double?, move: Double?, gapPct: Double?, rvol: Double?, average: Double?, pre: Bool) -> Bool {
        guard valid, !premarket || pre else { return false }
        let values = [price,price,volume,float,move,gapPct,rvol,average]
        for (i, field) in fields.enumerated() where !field.isEmpty {
            guard let n = Double(field), let value = values[i], value.isFinite else { return false }
            if (i == 1 || i == 3) ? value > n : value < n { return false }
        }
        return true
    }
    func matches(_ row: MarketScan.Row) -> Bool {
        let m = row.market
        guard broker == "ALL", asset == "ALL" || asset == row.instrument.assetClass,
              direction == "BOTH" || direction == row.bias,
              session == "ALL" || session == row.observation.session else { return false }
        return accepts(price: row.observation.price, volume: m.volume, float: m.float,
                       move: m.momentumPct, gapPct: m.gap, rvol: m.rvol, average: m.avg, pre: row.premarket)
    }
}

struct MarketContextRead: Decodable, Sendable {
    struct News: Decodable, Sendable { let at, headline, source: String }
    let symbol, observedAt: String
    let rvol, momentum, high, low: Double?
    let end, confirmation, invalidation, participation: String?
    let structureAt, breakout, direction, pullback, primary: String?
    let origin, adverseExtreme: Double?
    let reasons: [String]?
    let news: [News]?
}

extension MarketScan {
    mutating func apply(_ read: MarketContextRead, to id: String, at date: Date) {
        guard let i = candidates.firstIndex(where: { $0.id == id }),
              let ratio = read.rvol, ratio.isFinite, ratio >= 0,
              read.participation == "SAME_CUTOFF_20_SESSION_MEDIAN",
              candidates[i].instrument.symbol == read.symbol,
              candidates[i].observation.observedAt == read.observedAt,
              candidates[i].observation.session == "REGULAR",
              (screenerDate(expiresAt) ?? .distantPast) > date,
              !["Stale", "Historical"].contains(candidates[i].delivery(at: date, expired: false)) else { return }
        candidates[i].market.rvol = ratio
    }
    enum Order: String, CaseIterable {
        case focus = "OES priority"
        case change = "Change", gap = "Gap", volume = "Regular volume", average = "Avg volume"
        case price = "Price", float = "Float", relative = "RVOL"
        func metric(_ row: Row) -> Double? {
            switch self {
            case .focus:
                if let rank = row.insight?.rank, rank > 0 { -Double(rank) }
                else { nil }
            case .price: row.observation.price
            case .gap: row.market.gap
            case .volume: row.market.volume
            case .average: row.market.avg
            case .change: row.market.momentumPct
            case .relative: row.market.rvol
            case .float: row.market.float
            }
        }
    }
    func ranked(_ filters: MarketFilters, order: Order, ascending: Bool, now: Date, stale: Bool) -> [Row] {
        guard !stale, (screenerDate(expiresAt) ?? .distantPast) > now else { return [] }
        return candidates.filter {
            $0.market.source != "Founder" && filters.matches($0) &&
                !["Historical","Stale"].contains($0.delivery(at: now, expired: false))
        }.sorted { a,b in
            let x = order.metric(a), y = order.metric(b)
            if order == .focus, x == nil, y == nil {
                let aMove = abs(a.market.momentumPct ?? 0), bMove = abs(b.market.momentumPct ?? 0)
                if aMove != bMove { return ascending ? aMove < bMove : aMove > bMove }
            }
            if x == y { return a.id < b.id }
            guard let x else { return false }
            guard let y else { return true }
            return ascending ? x < y : x > y
        }
    }
    static func decode(_ data: Data) throws -> Self {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let value = try decoder.decode(Self.self, from: data)
        guard value.valid else { throw URLError(.cannotParseResponse) }
        return value
    }
}

enum DiscoverReceiptClock {
    static func wait(for stamp: Double?, at now: Date) -> Double? {
        guard let stamp else { return nil }
        let delta = stamp - now.timeIntervalSince1970
        guard delta.isFinite, delta <= 2 else { return nil }
        return max(0, delta)
    }
}

struct DiscoverAccountRead: Decodable {
    let accountId, connectionId: UUID
    let provider, action: String
    let available, executionEligible, executionAuthority: Bool
    let receivedAt, expires, serverTime: Double?
    let holdingsCount, instrumentCount: Int?

    // Charge the full round trip to server time. A slow handset must not extend
    // the server deadline. Older responses can wait briefly for the local clock.
    func remaining(at now: Date, roundTrip: Double) -> Double? {
        guard let receivedAt, let expires, receivedAt.isFinite, expires.isFinite,
              expires > receivedAt, expires - receivedAt <= 60.001,
              roundTrip.isFinite, roundTrip >= 0 else { return nil }
        let local = now.timeIntervalSince1970
        var upper = local
        if let serverTime {
            guard serverTime.isFinite, serverTime >= receivedAt,
                  serverTime <= local + 2, local <= serverTime + roundTrip + 2 else { return nil }
            upper = max(local, serverTime + roundTrip)
        }
        guard receivedAt <= local, upper < expires else { return nil }
        return expires - upper
    }

    func receiptWait(at now: Date) -> Double? {
        DiscoverReceiptClock.wait(for: receivedAt, at: now)
    }

    func matches(account: UUID, connection: UUID, broker: String, now: Date) -> Bool {
        guard available, accountId == account, connectionId == connection, broker == provider,
              ["ibkr", "kraken", "robinhood"].contains(provider), !executionAuthority, !executionEligible,
              action == "NO_TRADE", let receivedAt, let expires, expires - receivedAt <= 60.001,
              receivedAt <= now.timeIntervalSince1970, now.timeIntervalSince1970 < expires else { return false }
        return (holdingsCount ?? 0) >= 0 && (instrumentCount ?? 0) >= 0
    }
}

enum DiscoverSource: String, CaseIterable, Sendable {
    case kraken, coinbase, crypto_com, ibkr, robinhood, match_trader, aqua_perps, yahoo
    static let providers: [Self] = [.ibkr, .robinhood, .crypto_com, .match_trader, .aqua_perps, .kraken, .coinbase]
    var isPublicMarket: Bool { self == .kraken || self == .coinbase || self == .crypto_com }
    var title: String {
        switch self {
        case .ibkr: "IBKR"
        case .robinhood: "Robinhood"
        case .match_trader: "Match-Trader"
        case .aqua_perps: "Aqua Perps"
        case .coinbase: "Coinbase"
        case .yahoo: "Yahoo Finance"
        case .kraken: "Kraken"
        case .crypto_com: "Crypto.com"
        }
    }
}

struct MovementSnapshot: Sendable {
    struct Quote: Decodable, Sendable {
        let native, symbol, currency, product, provider: String
        let price, changePct, observed, expires: Double?
        let executionAuthority: Bool
        var accountId, connectionId: UUID?
        var delivery, basis: String?
    }
    struct Payload: Decodable {
        let provider: String
        let candidates: [MarketScan.Row]
        let instruments: [Quote]
        let executionAuthority: Bool
    }
    struct Item: Identifiable, Sendable {
        let quote: Quote
        let stock: MarketScan.Row?
        var id: String { quote.provider + ":" + quote.product + ":" + quote.native }
        func freshness(_ now: Date) -> String? {
            guard quote.price != nil else { return nil }
            if let stock {
                let label = stock.delivery(at: now, expired: false)
                return label == "Live observation" ? nil : label
            }
            guard let end = quote.expires, end > now.timeIntervalSince1970 else { return "Stale" }
            guard let time = quote.observed else { return "Time unknown" }
            guard time <= now.timeIntervalSince1970 else { return "Time unknown" }
            switch quote.delivery {
            case "midpoint": return "Mid"
            case "delayed": return "Delayed"
            case "snapshot": return "Snapshot"
            default: return nil
            }
        }
    }
    var up = [Item](), flat = [Item](), down = [Item](), unknown = [Item]()
    init(_ data: Payload, source: DiscoverSource) throws {
        guard !data.executionAuthority, data.provider == source.rawValue,
              data.candidates.count + data.instruments.count <= 8192,
              source == .yahoo ? data.instruments.isEmpty : data.candidates.isEmpty else {
            throw URLError(.cannotParseResponse)
        }
        var seen = Set<String>()
        for r in data.candidates where !r.executionAuthority && r.instrument.provider == "yahoo"
            && r.instrument.currency == "USD" && r.id == "yahoo:" + r.instrument.symbol {
            let i = r.instrument
            let q = Quote(native: i.symbol, symbol: i.symbol, currency: i.currency, product: i.assetClass,
                provider: i.provider, price: r.observation.price, changePct: r.market.momentumPct,
                observed: nil, expires: nil, executionAuthority: false)
            try append(Item(quote: q, stock: r), source, &seen)
        }
        for q in data.instruments { try append(Item(quote: q, stock: nil), source, &seen) }
    }
    private mutating func append(_ item: Item, _ source: DiscoverSource, _ seen: inout Set<String>) throws {
        let q = item.quote
        guard q.provider == source.rawValue, !q.executionAuthority, !q.native.isEmpty, !q.symbol.isEmpty,
              !q.product.isEmpty, !q.currency.isEmpty, seen.insert(item.id).inserted,
              q.price.map({ $0.isFinite && $0 > 0 }) ?? true,
              (q.accountId == nil) == (q.connectionId == nil),
              !source.isPublicMarket || q.accountId == nil,
              ![DiscoverSource.coinbase, .robinhood].contains(source) || q.product == "spot",
              source != .ibkr || (q.native.allSatisfy({ $0.isASCII && $0.isNumber }) && q.native.count <= 20),
              source != .kraken || (q.currency == "USD" && q.product == "spot") else {
            throw URLError(.cannotParseResponse)
        }
        guard q.price != nil, let pct = q.changePct, pct.isFinite else { unknown.append(item); return }
        if pct > 0 { up.append(item) } else if pct < 0 { down.append(item) } else { flat.append(item) }
    }
}
