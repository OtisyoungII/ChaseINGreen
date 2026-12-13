package com.otisexecutionsystems.chaseingreen

import kotlin.math.abs
import kotlin.math.pow
import kotlin.math.sqrt

/** Local presentation calculations mirror Apple's QuantIndicatorEngine. No execution authority. */
internal object ChartIndicators {
    data class Bands(val upper: List<Double?>, val middle: List<Double?>, val lower: List<Double?>)
    data class Macd(val line: Double, val signal: Double, val histogram: Double)

    fun ema(values: List<Double>, period: Int): List<Double?> {
        if (period <= 0 || values.isEmpty() || values.any { !it.isFinite() }) return List(values.size) { null }
        val alpha = 2.0 / (period + 1)
        var current = values.first()
        return values.mapIndexed { index, value ->
            if (index > 0) current = alpha * value + (1 - alpha) * current
            current.takeIf { index + 1 >= period && it.isFinite() }
        }
    }

    fun bollinger(values: List<Double>, period: Int = 20): Bands {
        val upper = MutableList<Double?>(values.size) { null }
        val middle = MutableList<Double?>(values.size) { null }
        val lower = MutableList<Double?>(values.size) { null }
        if (period <= 0 || values.size < period) return Bands(upper, middle, lower)
        for (end in period - 1 until values.size) {
            val window = values.subList(end - period + 1, end + 1)
            if (window.any { !it.isFinite() }) continue
            val mean = window.average()
            val variance = window.sumOf { (it - mean).pow(2) } / period
            val width = 2 * sqrt(variance)
            if (mean.isFinite() && width.isFinite()) {
                middle[end] = mean; upper[end] = mean + width; lower[end] = mean - width
            }
        }
        return Bands(upper, middle, lower)
    }

    fun rsi(values: List<Double>, period: Int = 14): Double? {
        if (period <= 0 || values.size < period + 1 || values.any { !it.isFinite() }) return null
        var gain = (values[1] - values[0]).coerceAtLeast(0.0)
        var loss = (values[0] - values[1]).coerceAtLeast(0.0)
        val alpha = 1.0 / period
        for (index in 2 until values.size) {
            val change = values[index] - values[index - 1]
            gain = alpha * change.coerceAtLeast(0.0) + (1 - alpha) * gain
            loss = alpha * (-change).coerceAtLeast(0.0) + (1 - alpha) * loss
        }
        return if (loss == 0.0) { if (gain == 0.0) 50.0 else 100.0 }
        else (100 - 100 / (1 + gain / loss)).takeIf { it.isFinite() }
    }

    private fun rawEma(values: List<Double>, period: Int): List<Double> {
        if (values.isEmpty()) return emptyList()
        val alpha = 2.0 / (period + 1)
        var current = values.first()
        return values.mapIndexed { index, value ->
            if (index > 0) current = alpha * value + (1 - alpha) * current
            current
        }
    }

    fun macd(values: List<Double>): Macd? {
        if (values.size < 35 || values.any { !it.isFinite() }) return null
        val line = rawEma(values, 12).zip(rawEma(values, 26)) { fast, slow -> fast - slow }
        val last = line.last()
        val signal = rawEma(line, 9).last()
        return Macd(last, signal, last - signal).takeIf { it.line.isFinite() && it.signal.isFinite() }
    }

    fun vwap(candles: List<MarketCandle>): List<Double?> {
        if (candles.isEmpty() || candles.any {
            it.finality != "closed" || it.volumeKind != "traded_volume" ||
                it.sessionId.isNullOrBlank() || it.volume == null || !it.volume.isFinite() || it.volume < 0 ||
                it.high == null || it.low == null || !it.high.isFinite() || !it.low.isFinite()
        } || candles.mapNotNull { it.sessionId }.distinct().size != 1) return List(candles.size) { null }
        var weighted = 0.0; var volume = 0.0
        return candles.map { candle ->
            val amount = candle.volume!!
            weighted += ((candle.high!! + candle.low!! + candle.close) / 3) * amount
            volume += amount
            (weighted / volume).takeIf { volume > 0 && it.isFinite() }
        }
    }

    fun heikinAshi(source: List<MarketCandle>): List<MarketCandle>? {
        if (source.any { it.open == null || it.high == null || it.low == null ||
                !it.open.isFinite() || !it.high.isFinite() || !it.low.isFinite() || !it.close.isFinite() }) return null
        val result = ArrayList<MarketCandle>(source.size)
        for (candle in source) {
            val close = (candle.open!! + candle.high!! + candle.low!! + candle.close) / 4
            val open = result.lastOrNull()?.let { (it.open!! + it.close) / 2 } ?: (candle.open + candle.close) / 2
            result += candle.copy(open = open, high = maxOf(candle.high, open, close),
                low = minOf(candle.low, open, close), close = close)
        }
        return result
    }
}
