package com.otisexecutionsystems.chaseingreen

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.Instant

class MarketActionPolicyTest {
    private fun opportunity(decision: String? = null, low: Double? = null, high: Double? = null) =
        TradeOpportunity("AAPL", "bullish", "building", decision, "Wait for confirmation", emptyList(),
            null, low, high, null, emptyList(), "wait", null, null, null, null, null)

    @Test fun noBrokerTradeStillHasGeneralMarketState() {
        assertEquals("NO URGENT ACTION", marketActionState(null))
        assertEquals("WAIT / CONFIRMATION NEEDED", marketActionState(opportunity("wait")))
    }

    @Test fun entryZoneDistanceUsesObservedPriceWithoutInventingTarget() {
        val candidate = opportunity("enter", 100.0, 102.0)
        assertEquals("IN ENTRY ZONE", marketActionState(candidate))
        assertEquals(0.0, marketEntryDistance(101.0, candidate)!!, 0.0001)
        assertEquals(3.0, marketEntryDistance(105.0, candidate)!!, 0.0001)
        assertNull(marketEntryDistance(null, candidate))
        assertNull(marketEntryDistance(105.0, opportunity("wait")))
    }

    @Test fun discoveryNeverRanksExpiredOrStaleEvidence() {
        val now = Instant.parse("2026-12-12T12:00:00Z")
        val fresh = ScreenerCandidate("AAPL", "Apple", "ranked", "watch", 72.0, "fresh", "STOCK",
            "LONG", 1, emptyList(), "yahoo", "AAPL", "stock:aapl", "2026-12-12T11:58:00Z",
            "2026-12-12T11:45:00Z")
        assertEquals(true, rankedDiscoveryEvidence(fresh, false, now))
        assertEquals("Provider delay 20 min", fresh.copy(delayMinutes = 20.0).discoveryTiming())
        assertEquals("Delayed observation", fresh.copy(reasons = listOf("DELAYED_SOURCE")).discoveryTiming())
        assertEquals("Reference only · Historical observation",
            fresh.copy(referenceOnly = true, delivery = "historical", delayMinutes = 10.0).discoveryTiming())
        assertEquals("Provider delay unverified", fresh.copy(delayMinutes = Double.NaN).discoveryTiming())
        assertEquals(false, rankedDiscoveryEvidence(fresh, true, now))
        assertEquals(false, rankedDiscoveryEvidence(fresh.copy(observedAt = "2026-12-12T11:54:00Z"), false, now))
        assertEquals(false, rankedDiscoveryEvidence(fresh.copy(score = null), false, now))
    }

    @Test fun preTradeNeverCallsUnconfirmedEvidenceAnEntry() {
        val base = PreTradeContext("AAPL", true, "good", "Market context", null, null, emptyList(),
            75, true, "bullish", null, null, null, emptyList(), emptyList(), "yahoo",
            "bullish", "long", null, false, true)
        assertEquals("NO CONFIRMED ACTION", preTradeAction(base))
        assertEquals("LONG ENTRY WATCH", preTradeAction(base.copy(confirmationThrough = "2026-12-12T11:45:00Z")))
        assertEquals("NEW ENTRY BLOCKED", preTradeAction(base.copy(shouldAvoid = true)))
    }

    @Test fun opportunityReadyRequiresConfirmedAuthoritativeDirection() {
        val candidate = opportunity("ready").copy(readiness = "ready")
        assertEquals("WAIT", opportunityReadiness(candidate))
        assertEquals("READY", opportunityReadiness(candidate.copy(authoritativeDirection = true, confirmation = "confirmed")))
    }

    @Test fun discoverFiltersRetainOriginalSequenceAndRank() {
        val skm = ScreenerCandidate("SKM", null, "ranked", "watch", 50.0, "fresh",
            "STOCK", "LONG", 3, emptyList(), "yahoo", "SKM", "yahoo:SKM", null, null)
        val second = skm.copy(symbol = "SK", rank = 13, score = 68.0)
        val gold = skm.copy(symbol = "GC=F", assetClass = "FUTURE", direction = "SHORT", rank = 9)
        val rows = listOf(skm, gold, second)
        assertEquals(listOf(3,13), filterDiscovery(rows," sk ","STOCK","LONG").map { it.rank })
        assertEquals(listOf(gold), filterDiscovery(rows,"gc=","FUTURE","BOTH"))
        assertEquals(emptyList<ScreenerCandidate>(), filterDiscovery(rows,"SKM","ALL","SHORT"))
        assertEquals(rows, filterDiscovery(rows,"","ALL","BOTH"))
    }

    @Test fun staleOrPartialHoldingsCannotAssertFlatExposure() {
        assertEquals(0, verifiedHoldingCount(0.0, true, true))
        assertEquals(3, verifiedHoldingCount(3.0, true, true))
        assertNull(verifiedHoldingCount(0.0, false, true))
        assertNull(verifiedHoldingCount(0.0, true, false))
        listOf(null, -1.0, Double.NaN, 0.5, 3e10).forEach {
            assertNull(verifiedHoldingCount(it, true, true))
        }
    }

    @Test fun quoteResumptionCannotRenewExpiredHoldingEvidence() {
        val observed = Instant.parse("2026-12-25T00:00:00Z")
        val now = observed.plusSeconds(121)
        val row = ScanRow("SKM", 1.0, now, now.plusSeconds(60), true, "live",
            null, null, null, null, null, null)
        assertEquals(true, row.current(now))
        assertEquals(false, row.recent(now))
        assertEquals(false, freshBrokerSnapshot(observed.toString(), 120.0, true, false, now))
        assertEquals(false, row.copy(batchExpiry = now).current(now))
        assertEquals(false, row.copy(delivery = "historical").current(now))
    }

    @Test fun venueAndSessionFiltersKeepServerIdentityAndRanks() {
        val a = ScreenerCandidate("BTC", null, "ranked", null, 80.0, "fresh", "CRYPTO",
            "LONG", 7, emptyList(), "kraken", "XXBTZUSD", "kraken:XXBTZUSD:spot", null, null, session="24h")
        val b = a.copy(provider="robinhood", canonicalId="robinhood:BTC-USD:spot", rank=9)
        val c = a.copy(provider="ibkr", session="OVERNIGHT", assetClass="FUTURE", rank=11)
        val rows = listOf(a,b,c)
        assertEquals(listOf(b), filterDiscovery(rows, "btc", "CRYPTO", "LONG", "Robinhood", "Continuous"))
        assertEquals(listOf(a,b), filterDiscovery(rows, "", "ALL", "BOTH", "ALL", "Continuous"))
        assertEquals(listOf(c), filterDiscovery(rows, "", "FUTURE", "BOTH", "IBKR", "Overnight"))
        assertEquals(false, matchesSource("yahoo", null, "IBKR", "ALL"))
        assertEquals(false, matchesSource("kraken", null, "Kraken", "Continuous"))
    }

    @Test fun holdingCountsExpireAndDoNotFollowUserSwitches() {
        val t = Instant.parse("2026-12-20T19:49:00Z")
        val row = BrokerAccount("one", "kraken", "Account", "connected", "fresh",
            null, null, null, null, null, null, null, "USD", owner="owner",
            connectionId="02345678-1234-4234-8234-123456789abc", snapshotAt=t.toString(),
            maxAgeSeconds=60.0, snapshotFresh=true, positionsCount=2)
        assertEquals(2, row.discoveryCount("owner", t))
        assertNull(row.discoveryCount("other", t))
        assertNull(row.discoveryCount("owner", t.plusSeconds(61)))
        assertNull(row.copy(stale=true).discoveryCount("owner", t))
    }

    @Test fun laterProvidersRemainVisibleWhenMoversAreUnavailable() {
        assertEquals(41, discoveryIndices(41).count())
        assertEquals(256, discoveryIndices(10000).count())
        assertEquals(0, discoveryIndices(0).count())
        assertEquals("No current movers · View 2 ranked setups", emptyMoversLabel(false, 2, false))
        assertEquals("Market movers unavailable", emptyMoversLabel(false, 0, false))
        assertEquals("No current observations for these filters", emptyMoversLabel(false, 0, true))
    }

    @Test fun incompleteAndExpiredResearchCannotAppearRanked() {
        val now = Instant.parse("2026-12-20T21:20:00Z")
        val r = ScreenerCandidate("BTC", null, "ranked", null, 80.0, "fresh", "CRYPTO",
            "LONG", 7, emptyList(), "kraken", "XXBTZUSD", "kraken:XXBTZUSD:spot",
            now.minusSeconds(299).toString(), null, session="24h")
        assertNull(r.discoveryExclusion(false, now))
        assertEquals("Observation expired", r.discoveryExclusion(false, now.plusSeconds(1)))
        assertEquals("Observation time unavailable", r.copy(observedAt=null).discoveryExclusion(false, now))
        assertEquals("Provider unavailable", r.copy(qualification="provider_unavailable").discoveryExclusion(false, now))
        for (row in listOf(r.copy(rank=null), r.copy(score=Double.NaN), r.copy(qualification=null),
            r.copy(delivery="historical"), r.copy(observedAt=now.plusMillis(1).toString()),
            r.copy(candleObservedAt=now.minusSeconds(1800).toString()))) {
            assertEquals(false, rankedDiscoveryEvidence(row, false, now))
        }
    }
}
