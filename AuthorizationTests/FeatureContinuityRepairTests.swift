import XCTest
@testable import ChaseINGreenAuthorization

final class FeatureContinuityRepairTests: XCTestCase {
    func testRoomPreservesPortraitAndProvidesScrollableLandscapeExtent() {
        XCTAssertEqual(WorkspaceLayoutPolicy.brokerRoomHeight(availableHeight: 800, expanded: false), 800)
        XCTAssertEqual(WorkspaceLayoutPolicy.brokerRoomHeight(availableHeight: 300, expanded: false), 620)
        XCTAssertEqual(WorkspaceLayoutPolicy.brokerRoomHeight(availableHeight: 300, expanded: true), 300)
        XCTAssertEqual(WorkspaceLayoutPolicy.brokerRoomHeight(availableHeight: .nan, expanded: false), 620)
    }
}
