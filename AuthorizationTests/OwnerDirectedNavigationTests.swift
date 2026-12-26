import XCTest
@testable import ChaseINGreenAuthorization

final class OwnerDirectedNavigationTests: XCTestCase {
    private func source(_ name: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("ChaseINGreen/Views/" + name), encoding: .utf8)
    }
    func testPublicDestinationsDoNotRouteToRetiredInternalWorkspace() throws {
        for name in ["DashboardView.swift", "AdminAutoTraderView.swift", "BatCave/BrokerRoomView.swift"] {
            let text = try source(name)
            XCTAssertFalse(text.contains("TradingWorkspaceView("), name)
            XCTAssertFalse(text.contains("BrokerRoomWorkspaceDestination("), name)
            XCTAssertFalse(text.contains("Choose an eligible account, instrument and timeframe"), name)
        }
    }
    func testExistingChartAndExactManagementRemainReachable() throws {
        let home = try source("DashboardView.swift")
        XCTAssertTrue(home.contains("MarketDetailView(requestSymbol: trade.brokerInstrumentContext?.canonicalSymbol"))
        XCTAssertTrue(home.contains("ManualPositionManagementView(account: account, connection: connection"))
        let room = try source("BatCave/BrokerRoomView.swift")
        XCTAssertTrue(room.contains("broker-account-provider-sync"))
        XCTAssertTrue(room.contains("await syncAccount(account, provider: item.rawValue)"))
        XCTAssertTrue(room.contains("BrokerTradingSurface("))
    }
    func testOfficialEditorInterceptsLegacyTransport() throws {
        let editor = try source("BatCave/AquaTradeActivityPanel.swift")
        let guardPosition = try XCTUnwrap(editor.range(of: "if let officialReview {"))
        let legacy = try XCTUnwrap(editor.range(of: "let response = try await APIService.shared.manageMatchTraderPosition(", range: guardPosition.upperBound..<editor.endIndex))
        XCTAssertTrue(editor[guardPosition.lowerBound..<legacy.lowerBound].contains("return // Official accounts must never reach legacy session mutation transport."))
    }
}

extension OwnerDirectedNavigationTests {
    func testDiscoverRoutesThroughTheOfficialTicket() throws {
        let home = try source("DashboardView.swift")
        let discovery = try source("MarketDiscoveryView.swift")
        let chart = try source("MarketDetailView.swift")
        let ticket = try source("BatCave/NewTradeButton.swift")
        XCTAssertTrue(home.contains("Tab(\"Discover\""))
        XCTAssertTrue(home.components(separatedBy: .whitespacesAndNewlines).joined().contains("MarketDiscoveryView(accessToken:accessToken"))
        XCTAssertTrue(discovery.contains("MarketDetailView(requestSymbol: q.symbol"))
        XCTAssertTrue(discovery.contains("tradeSymbol: q.symbol"))
        XCTAssertTrue(discovery.contains("accountKey: stockAccount?.id.uuidString"))
        XCTAssertTrue(chart.contains("NewTradeButton(accessToken: accessToken, accountID: accountKey.flatMap(UUID.init(uuidString:)), symbol: tradeSymbol)"))
        XCTAssertTrue(ticket.contains("ManualPositionManagementPolicy.permits"))
        XCTAssertTrue(ticket.contains("TicketCatalogPolicy.permits(request: initialSymbol"))
        XCTAssertTrue(ticket.contains("OfficialManualTicketScope(accountID: account.id, connectionID: connection)"))
        XCTAssertTrue(discovery.contains("discoveryRow: row, discoveryAccount: stockAccount"))
        XCTAssertTrue(discovery.contains("providerPair: q.native, canonicalSymbol: q.symbol"))
        XCTAssertTrue(discovery.contains("TradingWorkspaceView(accessToken: accessToken, symbol: q.symbol, broker: q.provider"))
        XCTAssertFalse(discovery.contains("ManualPositionManagementView("))
        XCTAssertTrue(home.contains("ManualPositionManagementView(account: account, connection: connection"))
        for text in [home, discovery, try source("BatCave/RossCards.swift")] {
            XCTAssertNil(text.range(of: "(?i)Ross (Scanner|Cameron|V2)|localhost|127\\.0\\.0\\.1", options: .regularExpression))
        }
    }

    func testTicketRequiresExactUniqueInstrument() {
        let accepts = TicketCatalogPolicy.permits
        XCTAssertTrue(accepts("SKM", "SKM", ["SKM", "SKM.US"]))
        XCTAssertFalse(accepts("SKM", "SKM", ["SKM", "SKM"]))
        XCTAssertFalse(accepts("SKM", "SKM", ["SKM.US"]))
        XCTAssertFalse(accepts("GC=F", "XAUUSD", ["XAUUSD"]))
        XCTAssertFalse(accepts("SKM", "SKM", []))
        XCTAssertTrue(accepts(nil, "XAUUSD", ["XAUUSD"]))
    }

    func testExitReviewRequiresExactScopeAndObservedCheckpoint() throws {
        let account = UUID(), connection = UUID()
        let mark: [String: Any] = ["observed": 105.3, "price": 1.0]
        let row: [String: Any] = ["account_id": account.uuidString, "connection_id": connection.uuidString,
            "intent_id": UUID().uuidString, "side": "SELL", "symbol": "TEST", "exit_price": 2,
            "state": "REENTRY_WATCH", "closed": 100, "samples": ["5": mark, "15": mark]]
        var payload: [String: Any] = ["account_id": account.uuidString, "connection_id": connection.uuidString,
            "schema": "oes.ross.auto/1", "mode": "STOPPED", "execution_authorized": false,
            "as_of": 110, "exit_reviews": [row], "rows": []]
        func check(_ id: UUID) throws -> RossReview {
            try RossReview.checked(JSONSerialization.data(withJSONObject: payload), account: id, connection: connection)
        }
        let entry = try XCTUnwrap(check(account).exit_reviews?.first)
        XCTAssertEqual(entry.price(5, now: Date(timeIntervalSince1970: 106)), 1)
        XCTAssertNil(entry.price(5, now: Date(timeIntervalSince1970: 105)))
        XCTAssertNil(entry.price(15, now: Date(timeIntervalSince1970: 120)))
        XCTAssertThrowsError(try check(UUID()))
        payload["execution_authorized"] = true
        XCTAssertThrowsError(try check(account))
    }
}

extension OwnerDirectedNavigationTests {
    func testScopedCatalogRequiresAllThreeIdentitiesAndSuccess() {
        let a = UUID(), c = UUID()
        func matches(_ account: UUID?, _ connection: UUID?, _ native: String?, _ ok: Bool?) -> Bool {
            TicketCatalogPolicy.matches(native: "test", account: a, connection: c,
                receivedNative: native, receivedAccount: account, receivedConnection: connection, success: ok)
        }
        XCTAssertTrue(matches(a,c,"test",true))
        XCTAssertFalse(matches(nil,c,"test",true))
        XCTAssertFalse(matches(a,nil,"test",true))
        XCTAssertFalse(matches(c,a,"test",true))
        XCTAssertFalse(matches(a,c,"other",true))
        XCTAssertFalse(matches(a,c,"test",nil))
        XCTAssertFalse(matches(a,c,"test",false))
    }
}
