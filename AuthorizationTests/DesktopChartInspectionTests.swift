import XCTest
@testable import ChaseINGreenAuthorization

final class DesktopChartInspectionTests: XCTestCase {
    func testInspectionUsesExistingVisibleCandlesAtBothEdgesAndMiddle() {
        XCTAssertEqual(ChartInspectionPolicy.localIndex(x: 12, plotStart: 12, plotWidth: 100, count: 11), 0)
        XCTAssertEqual(ChartInspectionPolicy.localIndex(x: 62, plotStart: 12, plotWidth: 100, count: 11), 5)
        XCTAssertEqual(ChartInspectionPolicy.localIndex(x: 112, plotStart: 12, plotWidth: 100, count: 11), 10)
    }
    func testAxesAndMissingDataCannotInventInspection() {
        for x in [11.0, 113.0, .nan, .infinity] {
            XCTAssertNil(ChartInspectionPolicy.localIndex(x: x, plotStart: 12, plotWidth: 100, count: 11))
        }
        XCTAssertNil(ChartInspectionPolicy.localIndex(x: 12, plotStart: 12, plotWidth: 100, count: 0))
        XCTAssertNil(ChartInspectionPolicy.localIndex(x: 12, plotStart: 12, plotWidth: 0, count: 11))
        XCTAssertEqual(ChartInspectionPolicy.localIndex(x: 62, plotStart: 12, plotWidth: 100, count: 1), 0)
    }
    func testInspectionAfterPanAndZoomPreservesSourceIndex() {
        var view = ChartViewport()
        view.pan(candles: 20, loadedCount: 200)
        view.zoom(scale: 2, loadedCount: 200)
        let range = view.range(loadedCount: 200)
        let local = ChartInspectionPolicy.localIndex(x: 112, plotStart: 12, plotWidth: 100, count: range.count)!
        XCTAssertEqual(range.lowerBound + local, range.upperBound - 1)
        XCTAssertLessThan(range.upperBound, 200)
    }
}
