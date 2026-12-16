import XCTest
@testable import ChaseINGreenAuthorization

final class BrokerRoomContextTests: XCTestCase {
    func testRemovedExplicitAccountNeverFallsBackToSoleOtherAccount() {
        let a = UUID(), b = UUID()
        XCTAssertNil(BrokerRoomEvidencePolicy.retainedSelection(a, available: [b]))
        XCTAssertNil(BrokerRoomContextPolicy.selection(a, available: [b], requiresChoice: true))
        XCTAssertNil(BrokerRoomContextPolicy.selection(nil, available: [b], requiresChoice: true))
    }
    func testUnscopedSoleAccountStillSelected() {
        let a = UUID()
        XCTAssertEqual(BrokerRoomContextPolicy.selection(nil, available: [a], requiresChoice: false), a)
        XCTAssertNil(BrokerRoomContextPolicy.selection(nil, available: [a, UUID()], requiresChoice: false))
    }
    func testRetainedSelectionsAreIndependentOfRosterOrder() {
        let a = UUID(), b = UUID()
        XCTAssertEqual(BrokerRoomContextPolicy.selection(a, available: [b, a], requiresChoice: true), a)
        XCTAssertEqual(BrokerRoomContextPolicy.selection(b, available: [a, b], requiresChoice: true), b)
    }
    func testExactOwnerAndProviderRequired() {
        func allowed(_ owner: String, _ provider: String) -> Bool {
            BrokerRoomContextPolicy.eligible(owner: owner, expectedOwner: "owner-a", provider: provider,
                expectedProvider: "aqua", active: true, status: "active", participation: "active")
        }
        XCTAssertTrue(allowed("owner-a", "match_trader"))
        XCTAssertFalse(allowed("owner-b", "match_trader"))
        XCTAssertFalse(allowed("owner-a", "kraken"))
    }
    func testRevocationAndParticipationExcludeAccount() {
        for status in ["revoked", "deleted", "closed", "disabled", "disconnected", "unresolved", "expired", "failed", "historical", "ignored"] {
            XCTAssertFalse(BrokerRoomContextPolicy.eligible(owner: "a", expectedOwner: "a", provider: "ibkr", expectedProvider: "ibkr", active: true, status: status, participation: "active"))
        }
        XCTAssertFalse(BrokerRoomContextPolicy.eligible(owner: "a", expectedOwner: "a", provider: "ibkr", expectedProvider: "ibkr", active: false, status: "active", participation: "active"))
        XCTAssertFalse(BrokerRoomContextPolicy.eligible(owner: "a", expectedOwner: "a", provider: "ibkr", expectedProvider: "ibkr", active: true, status: "active", participation: "ignored"))
    }
    func testExplicitKrakenRouteCannotUseSavedOrSoleDifferentConnection() {
        let result = KrakenConnectionSelectionPolicy.resolve(eligibleConnectionIDs: ["b"], requestedConnectionID: "a", storedConnectionID: "b", explicitSelection: true)
        XCTAssertNil(result.selectedConnectionID)
        XCTAssertTrue(result.requestedSelectionRejected)
        XCTAssertNil(KrakenConnectionSelectionPolicy.resolve(eligibleConnectionIDs: ["b"], requestedConnectionID: nil, storedConnectionID: "b", explicitSelection: true).selectedConnectionID)
    }
    func testUnscopedKrakenRestorationPreserved() {
        XCTAssertEqual(KrakenConnectionSelectionPolicy.resolve(eligibleConnectionIDs: ["b"], requestedConnectionID: nil, storedConnectionID: "b").selectedConnectionID, "b")
    }
    func testExplicitKrakenConnectionWinsOverSavedSelection() {
        XCTAssertEqual(KrakenConnectionSelectionPolicy.resolve(eligibleConnectionIDs: ["a", "b"], requestedConnectionID: "a", storedConnectionID: "b", explicitSelection: true).selectedConnectionID, "a")
    }
    func testRouteIdentitySeparatesAccountConnectionInstrumentAndTimeframe() {
        let a = UUID(), b = UUID()
        func route(_ account: UUID, _ frame: String) -> BrokerRoomWorkspaceRoute {
            .init(owner: "owner", provider: "kraken", accountID: account, connectionID: "connection", nativeAccountID: "native", instrumentID: "XXBTZUSD", timeframe: frame)
        }
        XCTAssertNotEqual(route(a, "15m"), route(b, "15m"))
        XCTAssertNotEqual(route(a, "15m"), route(a, "1h"))
        XCTAssertEqual(route(a, "15m").connectionID, "connection")
        XCTAssertEqual(route(a, "15m").accountID, a)
    }
    func testMarketSelectionDoesNotChangeAccountAuthority() {
        let id = UUID()
        let route = BrokerRoomWorkspaceRoute(owner: "owner", provider: "aqua", accountID: id,
            connectionID: "connection", nativeAccountID: "317960", instrumentID: "BTCUSD", timeframe: "15m")
        XCTAssertTrue(BrokerRoomContextPolicy.matchesAccount(route: route, selectedProvider: "match_trader", selectedID: id.uuidString))
        XCTAssertFalse(BrokerRoomContextPolicy.matchesAccount(route: route, selectedProvider: "aqua", selectedID: UUID().uuidString))
        XCTAssertFalse(BrokerRoomContextPolicy.matchesAccount(route: route, selectedProvider: "kraken", selectedID: id.uuidString))
        XCTAssertFalse(BrokerRoomContextPolicy.matchesAccount(route: route, selectedProvider: "aqua", selectedID: nil))
    }

}

extension BrokerRoomContextTests {
    func testAquaSelectionRequiresSameBinding() {
        let id = UUID(), connection = UUID().uuidString
        let a = AquaSelection.Identity(id: id, connection: connection, number: "323286")
        let b = AquaSelection.Identity(id: UUID(), connection: connection, number: "323285")
        let changed = AquaSelection.Identity(id: id, connection: UUID().uuidString, number: a.number)
        let rebound = AquaSelection.Identity(id: id, connection: connection, number: b.number)
        XCTAssertEqual(AquaSelection.resolve(a.fingerprint, in: [b,a]), id)
        for roster in [[b], [changed], [rebound], [a,a], [a,rebound], []] {
            XCTAssertNil(AquaSelection.resolve(a.fingerprint, in: roster))
        }
        XCTAssertNil(AquaSelection.resolve(nil, in: [a]))
        XCTAssertNil(AquaSelection.Identity(id: id, connection: nil, number: a.number).fingerprint)
    }
}

extension BrokerRoomContextTests {
    func testAquaHistoryIsNotActive() {
        for status in ["Failed", " PASSED ", "archived", "revoked", "terminated"] {
            XCTAssertTrue(AquaSelection.historical(status))
        }
        XCTAssertFalse(AquaSelection.historical("Active"))
    }
}
