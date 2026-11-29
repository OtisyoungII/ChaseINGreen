import Foundation

/// Presentation-only computations. All inputs are already revealed, closed OHLC.
enum ReplayChartEvidence {
    static func candles(_ replay: EpisodeReplay, at cursor: Date) -> [MarketCandle] {
        replay.visibleCandles(at: cursor).map {
            MarketCandle(timestamp: $0.end, open: $0.open, high: $0.high, low: $0.low,
                         close: $0.close, candleID: $0.id, finality: "closed", dataStatus: "available",
                         provider: replay.venue, symbol: replay.symbol)
        }
    }
    static func indicators(_ candles: [MarketCandle]) -> ReplayIndicatorSeries {
        let closes = candles.map(\.close)
        var line = [Double?](), signal = [Double?](), histogram = [Double?](), rsi = [Double?]()
        for i in closes.indices {
            let prefix = Array(closes.prefix(i + 1))
            let m = QuantIndicatorEngine.macd(prefix)
            line.append(m?.line); signal.append(m?.signal)
            histogram.append(m.map { $0.line - $0.signal })
            rsi.append(QuantIndicatorEngine.rsi(prefix, period: 14))
        }
        return ReplayIndicatorSeries(macd: line, signal: signal, histogram: histogram, rsi: rsi)
    }
    static func activeLevels(_ frame: ReplayFrame?) -> [String: Double] {
        guard let frame, let quantity = frame.numbers["quantity"], quantity > 0,
              frame.details["status"] != "SIMULATED_CLOSED" else { return [:] }
        return frame.numbers.filter { ["entry", "stop", "target"].contains($0.key) }
    }
    static func candleIndex(at time: Date, candles: [MarketCandle]) -> Int? {
        // Align between-close events with the last actually revealed candle, never a future bar.
        candles.lastIndex { $0.timestamp <= time }
    }
}
struct ReplayIndicatorSeries {
    var macd: [Double?] = [], signal: [Double?] = [], histogram: [Double?] = [], rsi: [Double?] = []
}

extension QuantIndicatorEngine {
    static func heikinAshi(_ source: [MarketCandle]) -> [MarketCandle] {
        var result = [MarketCandle]()
        for candle in source {
            let close = (candle.open + candle.high + candle.low + candle.close) / 4
            let open = result.last.map { ($0.open + $0.close) / 2 } ?? (candle.open + candle.close) / 2
            result.append(MarketCandle(timestamp: candle.timestamp, open: open,
                high: max(candle.high, open, close), low: min(candle.low, open, close), close: close,
                volume: candle.volume, candleID: candle.candleID, bucketStart: candle.bucketStart,
                bucketEnd: candle.bucketEnd, finality: candle.finality, dataStatus: candle.dataStatus,
                provider: candle.provider, symbol: candle.symbol, sourceTimeframe: candle.sourceTimeframe,
                effectiveTimeframe: candle.effectiveTimeframe, volumeKind: candle.volumeKind,
                sessionID: candle.sessionID, confidence: candle.confidence))
        }
        return result
    }
}

/// Display eligibility only; does not change Trading Lab decisions or persistence.
struct EpisodePriceSample: Identifiable {
    let at: Date
    let price: Double
    let segment: Int
    var id: Date { at }
}
enum EpisodeMarketPath {
    // Avoid drawing across unobserved multi-minute intervals. These are sampled
    // segments, never a claim of tick-complete history or interpolated candles.
    static let maximumJoinedGap: TimeInterval = 180
    static func samples(_ frames: [ReplayFrame], through cursor: Date) -> [EpisodePriceSample] {
        var seen = Set<Date>(), result: [EpisodePriceSample] = [], segment = 0
        for frame in frames.filter({ $0.at <= cursor }).sorted(by: { $0.at < $1.at }) {
            guard let price = frame.numbers["mark"], price.isFinite, price > 0,
                  seen.insert(frame.at).inserted else { continue }
            if let previous = result.last, frame.at.timeIntervalSince(previous.at) > maximumJoinedGap { segment += 1 }
            result.append(.init(at: frame.at, price: price, segment: segment))
        }
        return result
    }
    static func supportsSampledPath(_ samples: [EpisodePriceSample]) -> Bool {
        // Sparse material-event prices must not masquerade as continuous history.
        guard samples.count >= 20 else { return false }
        let adjacent = zip(samples, samples.dropFirst()).filter { $0.segment == $1.segment }.count
        return adjacent * 2 >= samples.count - 1
    }
    static func shortAction(_ action: String) -> String {
        switch action {
        case "SIMULATED_FILLED", "ENTRY": return "ENTRY"
        case "SIMULATED_EXIT", "SIMULATED_CLOSED", "EXIT": return "EXIT"
        case "TIGHTEN_PROTECTION", "TIGHTEN PROTECTION", "PROTECTION_UPDATED", "STOP CHANGE": return "STOP"
        case "PARTIALLY_CLOSED", "PARTIAL": return "PARTIAL"
        case "WAIT_FOR_CONFIRMATION": return "WAIT"
        case "THESIS INVALIDATED": return "INVALID"
        default: return action.replacingOccurrences(of: "_", with: " ")
        }
    }
    static func labels(_ markers: [ReplayMarker], in window: ClosedRange<Date>) -> Set<String> {
        let width = max(window.upperBound.timeIntervalSince(window.lowerBound), 1)
        var buckets = Set<Int>(), result = Set<String>()
        let candidates = markers.filter { window.contains($0.at) && $0.price != nil && $0.action != "HOLD" }
            .sorted { a,b in
                let ap = ["ENTRY","EXIT"].contains(shortAction(a.action)) ? 0 : 1
                let bp = ["ENTRY","EXIT"].contains(shortAction(b.action)) ? 0 : 1
                return ap == bp ? a.at < b.at : ap < bp
            }
        for marker in candidates {
            let bucket = min(5, Int(marker.at.timeIntervalSince(window.lowerBound) / width * 6))
            if buckets.insert(bucket).inserted { result.insert(marker.id) }
        }
        return result
    }
    static func localTime(_ raw: String?) -> String {
        guard let date = CandleCloseCountdown.parseISO8601(raw) else { return "UNKNOWN" }
        return date.formatted(.dateTime.month(.abbreviated).day().hour().minute().second())
    }
}
