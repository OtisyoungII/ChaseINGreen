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
