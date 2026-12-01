import XCTest
@testable import ChaseINGreenAuthorization

final class IndicatorReplacementSafetyTests: XCTestCase {
    func testRapidHistoryReplacementAndWarmup() {
        for count in [200, 0, 1, 80, 14, 300, 2, 20, 0, 200] {
            let candles = (0..<count).map { i in
                MarketCandle(timestamp: Date(timeIntervalSince1970: Double(i * 60)), open: Double(i + 100), high: Double(i + 102), low: Double(i + 99), close: Double(i + 101), volume: 1)
            }
            let result = QuantIndicatorEngine.calculate(candles)
            for series in [result.ema20, result.bollingerUpper, result.bollingerMiddle, result.bollingerLower, result.vwap] {
                XCTAssertEqual(series.count, count)
                XCTAssertTrue(QuantIndicatorEngine.visibleValues(series, in: 0..<350).allSatisfy(\.isFinite))
            }
            if count < 15 { XCTAssertNil(result.rsi14) }
        }
    }
    func testVisibleRangeExcludesMissingAndNonFiniteValues() {
        XCTAssertEqual(QuantIndicatorEngine.visibleValues([nil, .nan, .infinity, 25], in: -2..<20), [25])
        XCTAssertEqual(QuantIndicatorEngine.visibleValues([], in: 0..<200), [])
    }
    func testEqualLengthReplacementRecalculates() {
        func candles(_ price: Double) -> [MarketCandle] {
            (0..<40).map { MarketCandle(timestamp: Date(timeIntervalSince1970: Double($0)), open: price, high: price + 1, low: price - 1, close: price, volume: 1) }
        }
        XCTAssertNotEqual(QuantIndicatorEngine.calculate(candles(100)).ema20,
                          QuantIndicatorEngine.calculate(candles(200)).ema20)
    }
}
