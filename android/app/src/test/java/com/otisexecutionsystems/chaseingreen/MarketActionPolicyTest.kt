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
}
