import Foundation
import XCTest
@testable import ChaseINGreenAuthorization

final class IBKRPositionAccuracyTests: XCTestCase {
    func testNativeAccountsNeverMergeSameInstrument() {
        func matches(_ native: String, _ canonical: String?, connection: String = "connection-a", provider: String = "ibkr") -> Bool {
            BrokerPositionPresentation.belongs(positionProvider: provider, accountProvider: "ibkr",
                positionCanonicalID: canonical, accountCanonicalID: "canonical-a",
                positionNativeID: native, accountNativeID: "native-a",
                positionConnectionID: connection, accountConnectionID: "connection-a")
        }
        XCTAssertTrue(matches("native-a", "canonical-a"))
        XCTAssertTrue(matches("native-a", nil))
        XCTAssertFalse(matches("native-b", nil))
        XCTAssertFalse(matches("native-a", "canonical-b")) // no fallback over conflicting canonical ID
        XCTAssertFalse(matches("native-a", "canonical-a", connection: "connection-b"))
        XCTAssertFalse(matches("native-a", "canonical-a", provider: "kraken"))
    }

    func testStockBalanceDoesNotBecomeDerivativeTrade() {
        XCTAssertTrue(BrokerPositionPresentation.isEquityHolding(provider: "ibkr", assetClass: "STK"))
        XCTAssertTrue(BrokerPositionPresentation.isEquityHolding(provider: "IBKR", assetClass: "ETF"))
        XCTAssertFalse(BrokerPositionPresentation.isEquityHolding(provider: "ibkr", assetClass: "FUT"))
        XCTAssertFalse(BrokerPositionPresentation.isEquityHolding(provider: "ibkr", assetClass: nil))
        XCTAssertFalse(BrokerPositionPresentation.isEquityHolding(provider: "matchtrader", assetClass: "STK"))
    }

    func testDisplayAliasWinsAndAccountSuffixDisambiguates() {
        XCTAssertEqual(BrokerPositionPresentation.ibkrAccountLabel(alias: "Savings", nativeID: "U10001111", classification: "INDIVIDUAL"), "Savings · …1111 · INDIVIDUAL")
        XCTAssertEqual(BrokerPositionPresentation.ibkrAccountLabel(alias: nil, nativeID: "U10002222", classification: nil), "IBKR account · …2222")
        XCTAssertNotEqual(BrokerPositionPresentation.ibkrAccountLabel(alias: "Trading", nativeID: "U10001111", classification: nil),
                          BrokerPositionPresentation.ibkrAccountLabel(alias: "Trading", nativeID: "U10002222", classification: nil))
    }

    func testRetainedBrokerValuesDecodeWithoutManufacturingMissingFacts() throws {
        let json = #"{"provider":"ibkr","market_value":31.42,"net_pnl":0.51,"observed_at":"2026-11-19T12:44:44Z","forced_stale":true}"#
        let value = try JSONDecoder().decode(AcceptedValuation.self, from: Data(json.utf8))
        XCTAssertEqual(value.marketValue, 31.42)
        XCTAssertEqual(value.netPnl, 0.51)
        XCTAssertNil(value.price)
        XCTAssertEqual(value.observedAt, "2026-11-19T12:44:44Z")
        let missing = try JSONDecoder().decode(AcceptedValuation.self, from: Data("{}".utf8))
        XCTAssertNil(missing.marketValue)
        XCTAssertNil(missing.netPnl)
    }

    @MainActor func testFailedAccountRefreshCannotMasqueradeAsSuccessfulRead() async throws {
        enum Failure: Error { case unavailable }
        let store = RetainedSnapshotStore<String>()
        _ = try await store.load("owner-a", allowRetainedOnFailure: false) { "observed-old" }
        do {
            _ = try await store.load("owner-a", force: true, allowRetainedOnFailure: false) { throw Failure.unavailable }
            XCTFail("A failed refresh must not return a successful cached result")
        } catch Failure.unavailable { }
        XCTAssertEqual(store.cached("owner-a"), "observed-old") // retained for honest offline presentation
        XCTAssertNil(store.cached("owner-b"))
        let fresh = try await store.load("owner-a", force: true, allowRetainedOnFailure: false) { "observed-new" }
        XCTAssertEqual(fresh, "observed-new")
        store.clear()
        XCTAssertNil(store.cached("owner-a"))
    }
}
