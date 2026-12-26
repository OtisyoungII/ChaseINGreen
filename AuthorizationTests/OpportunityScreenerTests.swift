import Foundation
import XCTest
@testable import ChaseINGreenAuthorization

final class OpportunityScreenerTests: XCTestCase {
    private func fixture() throws -> ScreenerResponse {
        let url = Bundle.module.url(forResource: "opportunity_screener_contract", withExtension: "json", subdirectory: "Fixtures")!
        return try ScreenerResponse.decode(Data(contentsOf: url))
    }
    func testBackendContractAndTypedNavigation() throws {
        let generation = try XCTUnwrap(try fixture().generation)
        XCTAssertEqual(generation.universeCount, 9)
        XCTAssertEqual(generation.scoringPolicy, "movement-ema-structure-v1")
        let nq = try XCTUnwrap(generation.candidates.first { $0.instrument.symbol == "NQ=F" })
        XCTAssertEqual(nq.instrument.navigationSymbol, "NQ=F")
        XCTAssertEqual(nq.instrument.instrumentType, "continuous_future")
        XCTAssertNotNil(nq.instrument.contractIdentity)
        let dow = try XCTUnwrap(generation.candidates.first { $0.instrument.symbol == "^DJI" })
        XCTAssertEqual(dow.instrument.navigationSymbol, "^DJI")
        XCTAssertEqual(dow.instrument.instrumentType, "cash_index")
        let crypto = try XCTUnwrap(generation.candidates.first { $0.instrument.symbol == "BTC-USD" })
        XCTAssertEqual(crypto.instrument.provider, "kraken")
        XCTAssertEqual(crypto.instrument.navigationSymbol, "BTC-USD")
        XCTAssertEqual(crypto.instrument.providerSymbol, "XXBTZUSD")
        XCTAssertTrue(generation.candidates.allSatisfy { !$0.executionAuthority && $0.instrument.supportedNavigation })
    }
    func testFiltersReasonsAndMissingScores() throws {
        let generation = try XCTUnwrap(try fixture().generation)
        XCTAssertEqual(generation.filtered(asset: "CRYPTO", direction: "BOTH").count, 2)
        XCTAssertTrue(generation.filtered(asset: "ALL", direction: "SHORT").allSatisfy { $0.direction == "SHORT" })
        XCTAssertTrue(generation.candidates.contains { $0.score == nil })
        XCTAssertTrue(generation.candidates.allSatisfy { $0.displayReasons.count <= 4 })
        XCTAssertEqual(ScreenerCandidate.reasonLabel("SHORT_MOMENTUM"), "Bearish momentum")
        XCTAssertEqual(ScreenerCandidate.reasonLabel("UNKNOWN"), "Additional evidence unavailable")
    }
    func testExpiryDoesNotRequireNetworkRefresh() throws {
        let generation = try XCTUnwrap(try fixture().generation)
        XCTAssertFalse(generation.isExpired(at: Date(timeIntervalSince1970: 0)))
        XCTAssertTrue(generation.isExpired(at: Date.distantFuture))
    }
    func testUnavailableGeneration() throws {
        let response = try ScreenerResponse.decode(Data(#"{"status":"unavailable","generation":null}"#.utf8))
        XCTAssertNil(response.generation)
    }
}

final class OpportunityRelativePerformanceTests: XCTestCase {
    private func fixtureData() throws -> Data {
        let url = Bundle.module.url(forResource: "opportunity_relative_performance_contract", withExtension: "json", subdirectory: "Fixtures")!
        return try Data(contentsOf: url)
    }
    private func fixture() throws -> ScreenerGeneration {
        try XCTUnwrap(try ScreenerResponse.decode(fixtureData()).generation)
    }
    func testAdditiveBackendEvidenceAndReplayFields() throws {
        let generation = try fixture()
        let nvda = try XCTUnwrap(generation.candidates.first { $0.instrument.symbol == "NVDA" })
        let evidence = try XCTUnwrap(nvda.relativePerformance)
        XCTAssertEqual(evidence.status, "AVAILABLE")
        XCTAssertEqual(evidence.benchmark?.canonicalId, "yahoo:^GSPC:cash_index")
        XCTAssertEqual(evidence.benchmarkPolicyVersion, "bounded-benchmarks-v1")
        XCTAssertEqual(evidence.calculationVersion, "synchronized-close-return-v1")
        XCTAssertEqual(evidence.alignmentToleranceSeconds, 0)
        XCTAssertEqual(evidence.neutralTolerancePercentagePoints, 0.05)
        XCTAssertEqual(evidence.coverage, "complete")
        XCTAssertEqual(evidence.instrumentWindow?.startAt, evidence.benchmarkWindow?.startAt)
        XCTAssertEqual(evidence.instrumentWindow?.endAt, evidence.benchmarkWindow?.endAt)
        XCTAssertNotNil(evidence.informationAvailableAt)
        XCTAssertNotNil(evidence.expiresAt)
        XCTAssertTrue(nvda.displayReasons.first!.contains("Outperforming S&P 500"))
        XCTAssertTrue(nvda.displayReasons.first!.contains("since first regular 15m close"))
        XCTAssertLessThanOrEqual(nvda.displayReasons.count, 4)
        XCTAssertEqual(nvda.displayReasons(stale: true).first, "Relative performance is stale")
        XCTAssertFalse(nvda.executionAuthority)
    }
    func testCryptoAndUnsupportedFuturesRemainDistinct() throws {
        let generation = try fixture()
        let eth = try XCTUnwrap(generation.candidates.first { $0.instrument.symbol == "ETH-USD" })
        XCTAssertEqual(eth.relativePerformance?.benchmark?.providerSymbol, "XXBTZUSD")
        XCTAssertEqual(eth.relativePerformance?.instrumentWindow?.sessionPolicy, "crypto-utc-rolling-60m-closed-15m-v1")
        XCTAssertTrue(eth.displayReasons.first!.contains("closed 60m · UTC"))
        let nq = try XCTUnwrap(generation.candidates.first { $0.instrument.symbol == "NQ=F" })
        XCTAssertEqual(nq.relativePerformance?.status, "UNAVAILABLE")
        XCTAssertEqual(nq.relativePerformance?.benchmark?.instrumentType, "continuous_future")
        XCTAssertNil(nq.relativePerformance?.relativeReturnPercentagePoints)
        XCTAssertEqual(nq.instrument.navigationSymbol, "NQ=F")
        let oil = try XCTUnwrap(generation.candidates.first { $0.instrument.symbol == "CL=F" })
        XCTAssertEqual(oil.relativePerformance?.status, "NOT_APPLICABLE")
    }
    func testOldResponseHasNoAdditiveEvidenceRequirement() throws {
        let url = Bundle.module.url(forResource: "opportunity_screener_contract", withExtension: "json", subdirectory: "Fixtures")!
        let generation = try XCTUnwrap(try ScreenerResponse.decode(Data(contentsOf: url)).generation)
        XCTAssertTrue(generation.candidates.allSatisfy { $0.relativePerformance == nil })
        XCTAssertTrue(generation.candidates.allSatisfy { $0.displayReasons == Array($0.reasons.prefix(4)).map(ScreenerCandidate.reasonLabel) })
    }
    func testRiskWarningsAreNotDisplacedByRelativeReason() throws {
        var raw = try JSONSerialization.jsonObject(with: fixtureData()) as! [String: Any]
        var gen = raw["generation"] as! [String: Any]
        var candidates = gen["candidates"] as! [[String: Any]]
        candidates[0]["reasons"] = ["LONG_MOMENTUM", "LONG_STRUCTURE", "BREAKOUT_CONFIRMED", "EXTENDED_FROM_STRUCTURE"]
        gen["candidates"] = candidates
        raw["generation"] = gen
        let candidate = try ScreenerResponse.decode(JSONSerialization.data(withJSONObject: raw)).generation!.candidates[0]
        XCTAssertTrue(candidate.displayReasons.contains("Extended from structure"))
        XCTAssertEqual(candidate.displayReasons.count, 4)
    }
    func testStatusAndInterpretationNeverBecomeTradeDirection() throws {
        let raw = try JSONSerialization.jsonObject(with: fixtureData()) as! [String: Any]
        let gen = raw["generation"] as! [String: Any]
        var candidates = gen["candidates"] as! [[String: Any]]
        let index = candidates.firstIndex { ($0["instrument"] as! [String: Any])["symbol"] as? String == "NVDA" }!
        let originalDirection = candidates[index]["direction"] as! String
        let originalScore = candidates[index]["score"] as! Double
        for (status, interpretation, value, expected) in [
            ("AVAILABLE", "UNDERPERFORMING", -1.6, "Underperforming S&P 500"),
            ("AVAILABLE", "NEUTRAL", 0.02, "Tracking S&P 500"),
            ("STALE", "OUTPERFORMING", 1.6, "Relative performance is stale"),
            ("UNAVAILABLE", "OUTPERFORMING", 1.6, "Relative performance unavailable"),
            ("CONFLICTED", "OUTPERFORMING", 1.6, "Relative performance unavailable"),
            ("FUTURE_STATUS", "OUTPERFORMING", 1.6, "Relative performance unavailable")
        ] {
            var changed = raw
            var updatedGen = gen
            var evidence = candidates[index]["relative_performance"] as! [String: Any]
            evidence["status"] = status
            evidence["interpretation"] = interpretation
            evidence["relative_return_percentage_points"] = value
            candidates[index]["relative_performance"] = evidence
            updatedGen["candidates"] = candidates
            changed["generation"] = updatedGen
            let parsed = try ScreenerResponse.decode(JSONSerialization.data(withJSONObject: changed)).generation!.candidates[index]
            XCTAssertTrue(parsed.displayReasons.first!.hasPrefix(expected))
            XCTAssertEqual(parsed.direction, originalDirection)
            XCTAssertEqual(parsed.score, originalScore)
        }
    }
}

final class MarketDiscoveryTests: XCTestCase {
    func testVenueReplay() throws {
        guard let path = ProcessInfo.processInfo.environment["DISCOVER_VENUE_REPLAY"] else {
            throw XCTSkip("Supply a public venue-only market capture")
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        let batch = try MarketScan.decode(data)
        let at = try XCTUnwrap(screenerDate(batch.evaluatedAt))
        let rows = try XCTUnwrap(batch.venueObservations)
        XCTAssertFalse(rows.isEmpty)
        for row in rows {
            var filters = MarketFilters()
            XCTAssertTrue(filters.acceptsVenue(row, at: at))
            XCTAssertFalse(filters.acceptsVenue(row, at: Date(timeIntervalSince1970: row.expires)))
            filters.broker = "robinhood"
            XCTAssertFalse(filters.acceptsVenue(row, at: at))
            filters.broker = row.broker
            filters.asset = "STOCK"
            XCTAssertFalse(filters.acceptsVenue(row, at: at))
        }
    }

    func testPriceAndLiquidityLimits() {
        var f = MarketFilters()
        func matches() -> Bool {
            f.accepts(price: 4, volume: 300, float: nil, move: -2, gapPct: 1, rvol: 1.8, average: 500, pre: false)
        }
        f.minimum = "4"; f.maximum = "4"; f.shares = "300"; f.liquidity = "500"
        f.relative = "1.8"; f.gap = "1"; f.momentum = "-2"
        XCTAssertTrue(matches())
        f.premarket = true
        XCTAssertFalse(matches())
        f.premarket = false; f.floatLimit = "1000000"
        XCTAssertFalse(matches())
        f.floatLimit = ""; f.liquidity = "501"
        XCTAssertFalse(matches())
        f.maximum = "3"
        XCTAssertFalse(f.valid)
        f.maximum = "inf"
        XCTAssertFalse(f.valid)
    }

    func testProviderCapture() throws {
        guard let path = ProcessInfo.processInfo.environment["DISCOVERY_CAPTURE"] else {
            throw XCTSkip("Set DISCOVERY_CAPTURE to a real read-only backend response")
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        let batch = try MarketScan.decode(data)
        let date = try XCTUnwrap(screenerDate(batch.evaluatedAt))
        XCTAssertGreaterThan(batch.candidates.count, 11)
        XCTAssertTrue(batch.candidates.contains(where: \.gold))
        XCTAssertTrue(batch.candidates.contains { $0.instrument.symbol == "SKM" })
        var filter = MarketFilters()
        let movers = batch.ranked(filter, order: .change, ascending: false, now: date, stale: false)
        XCTAssertFalse(movers.isEmpty)
        XCTAssertTrue(movers.allSatisfy { $0.market.source != "Founder" && $0.observation.delivery != "historical" })
        filter.premarket = true; filter.maximum = "20"
        for order in MarketScan.Order.allCases {
            for ascending in [true,false] {
                let items = batch.ranked(filter, order: order, ascending: ascending, now: date, stale: false)
                XCTAssertTrue(items.allSatisfy { $0.premarket && $0.observation.price <= 20 })
                let values = items.compactMap(order.metric)
                XCTAssertEqual(values, ascending ? values.sorted() : values.sorted(by: >))
            }
        }
        XCTAssertTrue(batch.ranked(filter, order: .gap, ascending: false, now: date, stale: true).isEmpty)
        XCTAssertTrue(batch.ranked(filter, order: .gap, ascending: false, now: date.addingTimeInterval(600), stale: false).isEmpty)
        var map = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String:Any])
        var rows = try XCTUnwrap(map["candidates"] as? [[String:Any]])
        let first = try XCTUnwrap(movers.first)
        let index = try XCTUnwrap(batch.candidates.firstIndex { $0.id == first.id })
        rows[index]["freshness"] = "stale"
        map["candidates"] = rows
        let stale = try MarketScan.decode(JSONSerialization.data(withJSONObject: map))
        XCTAssertFalse(stale.ranked(MarketFilters(), order: .gap, ascending: false, now: date, stale: false)
            .contains { $0.id == first.id })
        var relative = MarketFilters()
        relative.relative = "0"
        for row in movers where row.market.completedRegularRvol != nil && row.market.rvol == nil {
            XCTAssertFalse(relative.matches(row))
        }
        if let rankedPath = ProcessInfo.processInfo.environment["DISCOVERY_RANKS"] {
            let snapshot = try ScreenerResponse.decode(Data(contentsOf: URL(fileURLWithPath: rankedPath)))
            let generation = try XCTUnwrap(snapshot.generation)
            XCTAssertGreaterThan(generation.universeCount, 11)
            XCTAssertTrue(generation.candidates.allSatisfy { !$0.executionAuthority })
            XCTAssertTrue(generation.candidates.contains { $0.instrument.symbol == first.instrument.symbol })
        }
        if let detailPath = ProcessInfo.processInfo.environment["DISCOVERY_CONTEXT"] {
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            let detail = try decoder.decode(MarketContextRead.self, from: Data(contentsOf: URL(fileURLWithPath: detailPath)))
            XCTAssertTrue(movers.contains { $0.instrument.symbol == detail.symbol && $0.observation.observedAt == detail.observedAt })
        }
        rows[0]["execution_authority"] = true
        map["candidates"] = rows
        XCTAssertThrowsError(try MarketScan.decode(JSONSerialization.data(withJSONObject: map)))
    }
}

extension OpportunityScreenerTests {
    func testGoldDiscoverAndAccountScope() throws {
        for gold in [true, false] {
            for banned in [true, false] {
                let profile = SessionCapabilityProfile(plan: "gold", isGold: gold, isSecret: false, isAdmin: false, isBanned: banned)
                XCTAssertEqual(profile.canUseMarketDiscovery, gold && !banned)
                XCTAssertFalse(profile.canUseDiscovery)
            }
        }
        let account = UUID(), connection = UUID()
        let data = Data("""
        {"provider":"ibkr","account_id":"\(account)","connection_id":"\(connection)","available":true,
        "execution_authority":false,"execution_eligible":false,"action":"NO_TRADE","received_at":100,"expires":160}
        """.utf8)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let read = try decoder.decode(DiscoverAccountRead.self, from: data)
        let now = Date(timeIntervalSince1970: 120)
        XCTAssertTrue(read.matches(account: account, connection: connection, broker: "ibkr", now: now))
        XCTAssertFalse(read.matches(account: UUID(), connection: connection, broker: "ibkr", now: now))
        XCTAssertFalse(read.matches(account: account, connection: UUID(), broker: "ibkr", now: now))
        XCTAssertFalse(read.matches(account: account, connection: connection, broker: "kraken", now: now))
        XCTAssertFalse(read.matches(account: account, connection: connection, broker: "ibkr", now: now.addingTimeInterval(40)))
    }

    func testServerReceiptAndStrictDeadline() throws {
        let account = UUID(), connection = UUID()
        let data = Data("""
        {"provider":"robinhood","account_id":"\(account)","connection_id":"\(connection)",
         "available":true,"execution_authority":false,"execution_eligible":false,"action":"NO_TRADE",
         "received_at":100,"server_time":100.1,"expires":160}
        """.utf8)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let read = try decoder.decode(DiscoverAccountRead.self, from: data)
        let receipt = Date(timeIntervalSince1970: 100)
        let early = receipt.addingTimeInterval(-0.463)
        XCTAssertEqual(try XCTUnwrap(read.receiptWait(at: early)), 0.463, accuracy: 0.0001)
        XCTAssertNil(read.remaining(at: early, roundTrip: 0.1))
        XCTAssertNil(read.receiptWait(at: receipt.addingTimeInterval(-2.1)))
        XCTAssertEqual(try XCTUnwrap(read.remaining(at: receipt, roundTrip: 0.6)), 59.3, accuracy: 0.001)
        XCTAssertNil(read.remaining(at: receipt, roundTrip: 60))
        XCTAssertNil(read.remaining(at: receipt.addingTimeInterval(60), roundTrip: 0))
        XCTAssertFalse(read.matches(account: account, connection: UUID(), broker: "robinhood", now: receipt))
    }
}

extension OpportunityScreenerTests {
    func testUnqualifiedMovementsAndExactIdentity() throws {
        func quote(_ name: String, _ change: Double?) -> MovementSnapshot.Quote {
            .init(native: name, symbol: name, currency: "USD", product: "spot", provider: "kraken",
                  price: 1, changePct: change, observed: nil, expires: 150, executionAuthority: false)
        }
        let quotes = [quote("C", 2), quote("B", -0.0001), quote("Z", 0), quote("U", nil), quote("A", 1)]
        let payload = MovementSnapshot.Payload(provider: "kraken", candidates: [], instruments: quotes, executionAuthority: false)
        let scan = try MovementSnapshot(payload, source: .kraken)
        XCTAssertEqual(scan.up.map { $0.quote.native }, ["C", "A"])
        XCTAssertEqual(scan.down.map { $0.quote.native }, ["B"])
        XCTAssertEqual(scan.flat.map { $0.quote.native }, ["Z"])
        XCTAssertEqual(scan.unknown.map { $0.quote.native }, ["U"])
        XCTAssertEqual(scan.up.first?.freshness(Date(timeIntervalSince1970: 149)), "Time unknown")
        XCTAssertEqual(scan.up.first?.freshness(Date(timeIntervalSince1970: 150)), "Stale")
        XCTAssertThrowsError(try MovementSnapshot(payload, source: .crypto_com))
        XCTAssertThrowsError(try MovementSnapshot(.init(provider: "kraken", candidates: [],
            instruments: quotes + quotes, executionAuthority: false), source: .kraken))
        XCTAssertThrowsError(try MovementSnapshot(.init(provider: "kraken", candidates: [],
            instruments: quotes, executionAuthority: true), source: .kraken))
    }
}
