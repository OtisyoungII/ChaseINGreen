package com.otisexecutionsystems.chaseingreen

import java.time.Instant
import org.junit.Assert.*
import org.junit.Test

class ReleaseContractTest {
    private val now = Instant.ofEpochSecond(1000)
    private val row = ScanRow("A", 10.0, now.minusSeconds(4), now.plusSeconds(60), true,
        "live", "WATCH", 1, 996.0, 1056.0, 1.2, null)

    @Test fun productionIdentity() {
        assertEquals("com.otisexecutionsystems.chaseingreen", BuildConfig.APPLICATION_ID)
        assertEquals("https://api.otisexecutionsystems.com/chaseingreen", BuildConfig.API_BASE)
        assertEquals("chaseingreen_gold", BuildConfig.GOLD_PRODUCT_ID)
    }
    @Test fun staleBrokerValues() {
        val observed = now.minusSeconds(120).toString()
        assertTrue(freshBrokerSnapshot(observed, 120.0, true, false, now))
        assertFalse(freshBrokerSnapshot(observed, 120.0, true, false, now.plusMillis(1)))
        assertFalse(freshBrokerSnapshot(observed, 120.0, false, false, now))
        assertFalse(freshBrokerSnapshot(observed, 120.0, true, true, now))
        assertFalse(freshBrokerSnapshot(now.plusSeconds(1).toString(), 120.0, true, false, now))
    }
    @Test fun signalExpiry() {
        assertTrue(row.recent(now))
        assertFalse(row.recent(now.plusSeconds(56)))
        assertFalse(row.copy(until = 1057.0).recent(now))
        assertFalse(row.copy(signalAt = 1001.0).recent(now))
    }
    @Test fun staleOrFuture() {
        assertFalse(row.copy(expires = now).recent(now))
        assertFalse(row.copy(observed = now.plusSeconds(1)).recent(now))
        assertFalse(row.copy(delivery = "historical").recent(now))
        assertFalse(row.copy(fresh = false).recent(now))
        assertEquals("Delayed", row.copy(delivery = "delayed").label(now))
        assertEquals("Delay unknown", row.copy(observed = now.minusSeconds(60)).label(now))
    }
    @Test fun bothDirections() {
        val expected = RiskEstimate(20.0, 40.0, 2.0)
        assertEquals(expected, estimateRisk("long", 10.0, 2.0, 9.0, 12.0, 10.0))
        assertEquals(expected, estimateRisk("short", 10.0, 2.0, 11.0, 8.0, 10.0))
    }
    @Test fun invalidLevelsOrSize() {
        assertNull(estimateRisk("short", 10.0, 2.0, 9.0, 8.0, 10.0))
        assertNull(estimateRisk("long", 10.0, Double.NaN, 9.0, 12.0, 1.0))
        assertNull(estimateRisk("long", 10.0, 2.0, 9.0, 12.0, 0.0))
    }

    @Test fun historyPreservesDetectionAndVenue() {
        val first = row.copy(venue = "X")
        val latest = first.copy(price = 12.0, observed = now)
        val record = sessionPage(listOf(listOf(latest), listOf(first))).items.single()
        assertEquals(first, record.row)
        assertEquals(12.0, record.latest, 0.0)
        val other = latest.copy(venue = "Y")
        assertEquals(10.0, sessionPage(listOf(listOf(other), listOf(first))).items.single().latest, 0.0)
    }

    @Test fun historyExcludesExpiredAndFounder() {
        assertTrue(sessionPage(listOf(listOf(row.copy(source = "Founder"), row.copy(fresh = false),
            row.copy(delivery = "historical")))).items.isEmpty())
    }

    @Test fun historyHasBoundedMemory() {
        val pages = (0..7).map { batch -> (0..200).map { row.copy(symbol = "$batch-$it") } }
        assertEquals(400, sessionPage(pages).items.size)
    }

    @Test fun sizingRejectsInvalidStops() {
        assertTrue(validPlan("buy", 10.0, 9.0))
        assertTrue(validPlan("sell", 10.0, 11.0))
        assertFalse(validPlan("buy", 10.0, 10.0))
        assertFalse(validPlan("sell", 10.0, Double.POSITIVE_INFINITY))
    }
}
