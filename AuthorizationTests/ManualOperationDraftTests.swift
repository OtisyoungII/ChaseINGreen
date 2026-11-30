import XCTest
@testable import ChaseINGreenAuthorization

final class ManualOperationDraftTests: XCTestCase {
    func testExecutablePercentagesUseActualQuantity() {
        let total = Decimal(string: "0.05")!, step = Decimal(string: "0.01")!
        for (preset, quantity, percent) in [(25, "0.01", 20), (50, "0.03", 60), (75, "0.04", 80)] {
            let result = ManualPartialCloseDraft.quantity(total: total, minimum: step, step: step, preset: preset)
            XCTAssertEqual(result, Decimal(string: quantity))
            XCTAssertEqual(ManualPartialCloseDraft.percent(quantity: result!, total: total), Decimal(percent))
        }
    }
    func testRejectsFullCloseAndUnexecutableRemainder() {
        XCTAssertNil(ManualPartialCloseDraft.quantity(total: 1, minimum: 1, step: 1, preset: 50))
        XCTAssertNil(ManualPartialCloseDraft.quantity(total: Decimal(string: "0.055")!, minimum: Decimal(string: "0.01")!, step: Decimal(string: "0.01")!, preset: 50))
        XCTAssertNil(ManualPartialCloseDraft.quantity(total: 1, minimum: 0, step: 0, preset: 50))
        XCTAssertNil(ManualPartialCloseDraft.percent(quantity: 1, total: 1))
    }
}
