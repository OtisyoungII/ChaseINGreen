package com.otisexecutionsystems.chaseingreen

import java.time.Instant

internal data class ScanRow(
    val symbol: String, val price: Double, val observed: Instant, val expires: Instant,
    val fresh: Boolean, val delivery: String, val phase: String?, val rank: Int?,
    val signalAt: Double?, val until: Double?, val relativeVolume: Double?, val momentum: Double?,
    val venue: String? = null, val evaluated: Instant = observed, val batchExpiry: Instant = expires,
    val volume: Double? = null, val sessionVolume: Double? = null, val source: String? = null,
    val premarket: Boolean = false, val provider: String? = null, val session: String? = null,
    val identity: String = symbol, val product: String? = null,
    val asset: String? = null, val direction: String? = null, val received: Instant? = null,
    val native: String = symbol, val currency: String = "USD", val receiptOnly: Boolean = false,
    val movementAccount: String? = null, val movementConnection: String? = null,
    val basis: String? = null, val midpoint: Boolean = false
) {
    fun current(now: Instant) = fresh && delivery != "historical" && observed <= now &&
        (received == null || observed <= received && received <= now) && now < batchExpiry && now < expires && now < observed.plusSeconds(300)
    fun recent(now: Instant) = current(now) && phase in setOf("WATCH","CONFIRMED") && signalAt != null &&
        until != null && signalAt <= now.epochSecond && now.epochSecond < until && until <= signalAt + 60
    fun label(now: Instant) = when {
        delivery == "historical" -> "Historical"
        delivery == "informational" && current(now) -> "Reference only"
        !current(now) -> "Stale"
        delivery == "delayed" -> "Delayed"
        delivery == "live" && now < observed.plusSeconds(60) -> "Live observation"
        else -> "Delay unknown"
    }
}

internal fun freshBrokerSnapshot(observed: String?, maxAge: Double?, providerFresh: Boolean,
                                 stale: Boolean, now: Instant = Instant.now()): Boolean {
    if (!providerFresh || stale || maxAge == null || !maxAge.isFinite() || maxAge <= 0) return false
    val source = runCatching { Instant.parse(observed ?: return false) }.getOrNull() ?: return false
    val age = java.time.Duration.between(source, now)
    return !age.isNegative && age.seconds + age.nano / 1e9 <= maxAge
}

internal data class ObservationRecord(val row: ScanRow, val latest: Double, val at: Instant, val reason: String)
internal data class ObservationPage(val items: List<ObservationRecord>, val before: Int?, val local: Boolean)

internal fun sessionPage(scans: List<List<ScanRow>>): ObservationPage {
    val latest = scans.firstOrNull().orEmpty().associateBy { it.symbol to it.venue }
    val seen = HashSet<String>()
    val items = scans.asReversed().asSequence().flatMap { batch ->
        batch.filter { it.source != "Founder" && it.current(it.evaluated) }
            .sortedWith(compareByDescending<ScanRow> { it.momentum }.thenBy { it.symbol }).asSequence()
    }.filter { seen.add(it.symbol) }.take(400).map { row ->
        val last = latest[row.symbol to row.venue]?.takeIf { it.observed >= row.observed }
        ObservationRecord(row, last?.price ?: row.price, last?.observed ?: row.observed,
            if (last == null) "Outside latest scan" else "Historical observation")
    }.toList()
    return ObservationPage(items, null, true)
}

internal data class RiskEstimate(val loss: Double, val reward: Double, val ratio: Double)
internal fun estimateRisk(side: String, entry: Double, size: Double, stop: Double, target: Double,
                          multiplier: Double): RiskEstimate? {
    if (listOf(entry, size, stop, target, multiplier).any { !it.isFinite() || it <= 0 }) return null
    val sign = when (side) { "long" -> 1; "short" -> -1; else -> return null }
    val loss = (entry - stop) * sign * size * multiplier
    val reward = (target - entry) * sign * size * multiplier
    if (loss <= 0 || reward <= 0 || !loss.isFinite() || !reward.isFinite() || !(reward/loss).isFinite()) return null
    return RiskEstimate(loss, reward, reward / loss)
}

internal fun verifiedHoldingCount(value: Double?, fresh: Boolean, complete: Boolean): Int? =
    value?.takeIf { fresh && complete && it.isFinite() && it >= 0 &&
        it <= Int.MAX_VALUE.toDouble() && it % 1.0 == 0.0 }?.toInt()
