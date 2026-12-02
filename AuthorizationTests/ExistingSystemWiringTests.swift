import Foundation
import XCTest

/// These are source-wiring guards, not a substitute for device acceptance.
final class ExistingSystemWiringTests: XCTestCase {
    private func dashboard() throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("ChaseINGreen/Views/DashboardView.swift"), encoding: .utf8)
    }
    func testManualPreTradeRefreshUsesExistingScopedPath() throws {
        let source = try dashboard()
        let start = try XCTUnwrap(source.range(of: "private func loadPreTradeContext()"))
        let end = try XCTUnwrap(source.range(of: "private var isMatchTraderBroker", range: start.upperBound..<source.endIndex))
        let body = String(source[start.lowerBound..<end.lowerBound])
        XCTAssertTrue(body.contains("await loadPreTradeContextValue(for: requestedSymbol)"))
        XCTAssertFalse(body.contains("broker: nil"))
        XCTAssertTrue(body.contains("requestID == symbolRequestID"))
    }
    func testBothAnalysesRetainAccountConnectionAndNativeInstrument() throws {
        let source = try dashboard()
        for (name, next) in [("loadPreTradeContextValue", "loadTradeOpportunityValue"), ("loadTradeOpportunityValue", "loadTradeOpportunity")] {
            let start = try XCTUnwrap(source.range(of: "private func \(name)("))
            let end = try XCTUnwrap(source.range(of: "\n    private ", range: start.upperBound..<source.endIndex))
            let body = String(source[start.lowerBound..<end.lowerBound])
            XCTAssertTrue(body.contains("context.accountId ??"), next)
            XCTAssertTrue(body.contains("context.connectionID ??"), next)
            XCTAssertTrue(body.contains("context.instrumentID ?? symbol.tradeSymbol"), next)
            XCTAssertTrue(body.contains("accountKey: context.accountId"), next)
            XCTAssertTrue(body.contains("providerSymbol: context.instrumentID"), next)
        }
    }
    func testForegroundAlertResultsCannotCrossSessionChange() throws {
        let source = try dashboard()
        let start = try XCTUnwrap(source.range(of: "private func refreshOpenTradeNotifications()"))
        let end = try XCTUnwrap(source.range(of: "private func brokerSessionOpen", range: start.upperBound..<source.endIndex))
        let body = String(source[start.lowerBound..<end.lowerBound])
        XCTAssertEqual(body.components(separatedBy: "AuthSessionCoordinator.shared.sessionGeneration == sessionGeneration").count - 1, 2)
    }
}
