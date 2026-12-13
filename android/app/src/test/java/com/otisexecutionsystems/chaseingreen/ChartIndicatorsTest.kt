package com.otisexecutionsystems.chaseingreen

import org.junit.Assert.*
import org.junit.Test

class ChartIndicatorsTest {
    @Test fun warmupAndMissingVolumeNeverCreateIndicatorEvidence() {
        val short = (1..10).map(Int::toDouble)
        assertTrue(ChartIndicators.ema(short, 20).all { it == null })
        assertNull(ChartIndicators.rsi(short))
        assertNull(ChartIndicators.macd(short))
        assertTrue(ChartIndicators.bollinger(short).upper.all { it == null })
        assertTrue(ChartIndicators.vwap(short.map { MarketCandle(null, it) }).all { it == null })
    }

    @Test fun completeFlatSeriesHasKnownClassicalValues() {
        val flat = List(40) { 100.0 }
        assertEquals(100.0, ChartIndicators.ema(flat, 20).last()!!, 1e-9)
        assertEquals(100.0, ChartIndicators.bollinger(flat).upper.last()!!, 1e-9)
        assertEquals(50.0, ChartIndicators.rsi(flat)!!, 1e-9)
        assertEquals(0.0, ChartIndicators.macd(flat)!!.histogram, 1e-9)
    }

    @Test fun vwapRequiresOneClosedTradedVolumeSession() {
        val rows = listOf(
            MarketCandle("a", 10.0, 10.0, 11.0, 9.0, volume = 2.0, volumeKind = "traded_volume", sessionId = "s", finality = "closed"),
            MarketCandle("b", 20.0, 20.0, 21.0, 19.0, volume = 1.0, volumeKind = "traded_volume", sessionId = "s", finality = "closed"))
        assertEquals(40.0 / 3.0, ChartIndicators.vwap(rows).last()!!, 1e-9)
        assertTrue(ChartIndicators.vwap(rows + rows.last().copy(sessionId = "other")).all { it == null })
    }

    @Test fun heikinAshiUsesOnlyCompleteOhlc() {
        assertNull(ChartIndicators.heikinAshi(listOf(MarketCandle("a", 10.0))))
        val source = listOf(MarketCandle("a", 12.0, 10.0, 14.0, 9.0))
        val result = ChartIndicators.heikinAshi(source)!!
        assertEquals(11.25, result.single().close, 1e-9)
        assertEquals(11.0, result.single().open!!, 1e-9)
    }
}
