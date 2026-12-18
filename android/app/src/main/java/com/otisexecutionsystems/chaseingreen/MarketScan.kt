package com.otisexecutionsystems.chaseingreen

import java.time.Instant

internal data class ScanRow(
    val symbol: String, val price: Double, val observed: Instant, val expires: Instant,
    val fresh: Boolean, val delivery: String, val phase: String?, val rank: Int?,
    val signalAt: Double?, val until: Double?, val relativeVolume: Double?, val momentum: Double?
) {
    fun current(now: Instant) = fresh && delivery != "historical" && observed <= now &&
        now < expires && now < observed.plusSeconds(300)
    fun recent(now: Instant) = current(now) && !phase.isNullOrBlank() && signalAt != null &&
        until != null && signalAt <= now.epochSecond && now.epochSecond < until && until <= signalAt + 60
    fun label(now: Instant) = when {
        delivery == "historical" -> "Historical"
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
