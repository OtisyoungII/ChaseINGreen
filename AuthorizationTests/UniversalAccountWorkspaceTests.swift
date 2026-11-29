import Foundation
import XCTest
@testable import ChaseINGreenAuthorization

final class UniversalAccountWorkspaceTests: XCTestCase {
    func testArbitraryAccountsAreNotPersonalBusinessSlots() {
        let ids = (0..<9).map { "account-\($0)" } // five business, two personal, prop and manual
        XCTAssertEqual(WorkspaceAccountPolicy.uniqueIndices(ids: ids, verifiedKeys: Array(repeating: nil, count: 9)).count, 9)
        XCTAssertEqual(WorkspaceAccountPolicy.group(" Chicken Little "), "Chicken Little")
    }
    func testOnlyVerifiedIdentityDeduplicatesNeverBalancesOrNames() {
        XCTAssertEqual(WorkspaceAccountPolicy.uniqueIndices(ids: ["adapter-a", "adapter-b", "distinct"], verifiedKeys: ["native-proof", "native-proof", nil]), [0, 2])
        XCTAssertEqual(WorkspaceAccountPolicy.uniqueIndices(ids: ["equal-balances-a", "equal-balances-b"], verifiedKeys: [nil, nil]), [0, 1])
    }
    func testPassedDoesNotMeanUnusableAndStaleDoesNotMeanArchived() {
        for status in ["active", "passed", "disconnected"] {
            XCTAssertTrue(WorkspaceAccountPolicy.visible(filter: .active, active: true, status: status, participation: "available", manual: false, connected: true))
        }
        for status in ["archived", "expired", "closed"] {
            XCTAssertTrue(WorkspaceAccountPolicy.visible(filter: .archived, active: true, status: status, participation: "active", manual: false, connected: true))
        }
        XCTAssertFalse(WorkspaceAccountPolicy.visible(filter: .active, active: true, status: "active", participation: "ignored", manual: false, connected: true))
        XCTAssertTrue(WorkspaceAccountPolicy.visible(filter: .active, active: true, status: "active", participation: "active", manual: true, connected: false))
        XCTAssertFalse(WorkspaceAccountPolicy.visible(filter: .active, active: true, status: "active", participation: "active", manual: false, connected: false))
        XCTAssertTrue(WorkspaceAccountPolicy.visible(filter: .all, active: true, status: "active", participation: "active", manual: false, connected: false))
    }
    func testGroupsSurviveReloadButNeverCrossOwners() {
        let suite = "workspace-tests-\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        WorkspaceAccountGroups.save(["a":"Chicken Little", "b":"Five businesses"], owner: "owner-a", defaults: defaults)
        XCTAssertEqual(WorkspaceAccountGroups.read(owner: "owner-a", defaults: defaults)["a"], "Chicken Little")
        XCTAssertTrue(WorkspaceAccountGroups.read(owner: "owner-b", defaults: defaults).isEmpty)
    }
}
