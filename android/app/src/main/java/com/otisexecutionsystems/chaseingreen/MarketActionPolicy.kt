package com.otisexecutionsystems.chaseingreen

import java.time.Duration
import java.time.Instant

/** Mirrors the general-market fallback in Apple's TradeHomeMarketActionCard. */
internal fun marketActionState(opportunity: TradeOpportunity?): String {
    val decision = opportunity?.decision.orEmpty().lowercase()
    val entry = opportunity?.entryType.orEmpty().lowercase()
    return when {
        decision.contains("enter") || entry.contains("entry") -> "IN ENTRY ZONE"
        entry.contains("approach") || decision.contains("ready") -> "APPROACHING ENTRY"
        decision.contains("wait") || opportunity?.waitingFor?.isNotEmpty() == true -> "WAIT / CONFIRMATION NEEDED"
        decision.contains("avoid") || decision.contains("invalid") -> "THESIS INVALIDATED"
        opportunity != null -> "CONTINUATION WATCH"
        else -> "NO URGENT ACTION"
    }
}

internal fun marketEntryDistance(price: Double?, opportunity: TradeOpportunity?): Double? {
    if (price == null || !price.isFinite() || opportunity == null) return null
    val low = opportunity.entryLow
    val high = opportunity.entryHigh
    val target = if (low != null && high != null) price.coerceIn(low, high)
        else opportunity.entryTrigger ?: low ?: high
    return target?.takeIf(Double::isFinite)?.let { price - it }
}

internal fun rankedDiscoveryEvidence(candidate: ScreenerCandidate, generationExpired: Boolean,
    now: Instant = Instant.now()): Boolean {
    if (generationExpired || candidate.freshness != "fresh" || candidate.score == null ||
        candidate.qualification !in setOf(null, "ranked")) return false
    fun recent(value: String?, seconds: Long): Boolean {
        if (value == null) return true
        val observed = runCatching { Instant.parse(value) }.getOrNull() ?: return false
        val age = Duration.between(observed, now).seconds
        return age in 0..seconds
    }
    return recent(candidate.observedAt, 300) && recent(candidate.candleObservedAt, 1800)
}

/** Conservative projection of Apple's MarketDecisionPresentationPolicy.preTrade. */
internal fun preTradeAction(context: PreTradeContext): String {
    if (context.shouldAvoid) return "NEW ENTRY BLOCKED"
    if (!context.canEnter) return "WAIT"
    val confirmedAt = context.confirmationThrough?.let { runCatching { Instant.parse(it) }.getOrNull() }
    if (!context.evidenceAvailable || !context.closedEvidenceConfirmed || confirmedAt == null) return "NO CONFIRMED ACTION"
    return when (context.entrySide?.lowercase() ?: context.setupBias?.lowercase()) {
        "long", "buy", "bullish" -> "LONG ENTRY WATCH"
        "short", "sell", "bearish" -> "SHORT ENTRY WATCH"
        else -> "NO CONFIRMED ACTION"
    }
}

internal fun opportunityReadiness(opportunity: TradeOpportunity): String = when (opportunity.readiness?.lowercase()) {
    "no_trade" -> "NO TRADE"
    "ready" -> if (opportunity.authoritativeDirection && opportunity.confirmation == "confirmed") "READY" else "WAIT"
    else -> "WAIT"
}
