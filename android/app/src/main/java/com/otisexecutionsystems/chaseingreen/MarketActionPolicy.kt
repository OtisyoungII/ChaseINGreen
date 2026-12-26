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
    now: Instant = Instant.now()) = candidate.discoveryExclusion(generationExpired, now) == null

internal fun ScreenerCandidate.discoveryExclusion(generationExpired: Boolean, now: Instant): String? {
    if (generationExpired) return "Research snapshot expired"
    if (qualification == "provider_unavailable") return "Provider unavailable"
    if (freshness != "fresh" || delivery == "historical") return "Current observation unavailable"
    val observed = runCatching { Instant.parse(observedAt) }.getOrNull()
        ?: return "Observation time unavailable"
    if (observed > now) return "Observation time is ahead of device time"
    if (Duration.between(observed, now) >= Duration.ofSeconds(300)) return "Observation expired"
    if (candleObservedAt != null) {
        val candle = runCatching { Instant.parse(candleObservedAt) }.getOrNull()
            ?: return "Invalid candle time"
        if (candle > now || Duration.between(candle, now) >= Duration.ofSeconds(1800))
            return "Candle outside the freshness window"
    }
    if (qualification != "ranked") return qualification?.replace('_', ' ') ?: "Qualification unavailable"
    if (rank == null || rank <= 0 || score == null || !score.isFinite() || score !in 0.0..100.0)
        return "Server ranking incomplete"
    return null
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


/** Filter the original server sequence without rescoring or renumbering. */
internal fun filterDiscovery(rows: List<ScreenerCandidate>, query: String, asset: String,
                             direction: String, broker: String = "ALL",
                             session: String = "ALL"): List<ScreenerCandidate> {
    val symbol = query.trim()
    return rows.filter {
        it.symbol.contains(symbol, ignoreCase = true) &&
            (asset == "ALL" || it.assetClass == asset) &&
            (direction == "BOTH" || it.direction == direction) &&
            matchesSource(it.provider, it.session, broker, session)
    }
}

/** A recently received observation may still be delayed at the venue. */
internal fun ScreenerCandidate.discoveryTiming(): String {
    val minutes = delayMinutes?.takeIf { it.isFinite() && it > 0 }
    val timing = when {
        delivery == "historical" -> "Historical observation"
        minutes != null -> "Provider delay " + minutes.toString().removeSuffix(".0") + " min"
        delivery == "delayed" || "DELAYED_SOURCE" in reasons -> "Delayed observation"
        else -> "Provider delay unverified"
    }
    return if (referenceOnly || "CONTINUOUS_REFERENCE_ONLY" in reasons) "Reference only · $timing" else timing
}


internal fun marketSource(provider: String?) = when (provider?.lowercase()) {
    "interactive_brokers", "ibkr" -> "IBKR"
    "kraken" -> "Kraken"
    "crypto_com" -> "Crypto.com"
    "coinbase" -> "Coinbase"
    "aqua_perps" -> "Aqua Perps"
    "match_trader" -> "Match-Trader"
    "robinhood" -> "Robinhood"
    "yahoo" -> "Yahoo"
    else -> "Other"
}

internal fun marketSession(value: String?) = when (value?.uppercase()) {
    "24H", "24_7", "CONTINUOUS_24_7" -> "Continuous"
    "REGULAR" -> "Regular"
    "PRE", "PREMARKET" -> "Premarket"
    "POST", "POSTMARKET" -> "After hours"
    "EXTENDED_23_5", "EXTENDED" -> "Extended"
    "OVERNIGHT" -> "Overnight"
    "WEEKEND" -> "Weekend"
    "CLOSED" -> "Closed"
    else -> "Unknown"
}

internal fun matchesSource(provider: String?, phase: String?, broker: String, session: String) =
    (broker == "ALL" || marketSource(provider) == broker) &&
        (session == "ALL" || marketSession(phase) == session)

internal fun BrokerAccount.discoveryCount(subject: String?, now: Instant): Int? {
    if (subject.isNullOrBlank() || owner != subject || !inWorkspace() || !validId(connectionId) ||
        sourceMode.equals("manual", true) || !freshBrokerSnapshot(snapshotAt, maxAgeSeconds,
            snapshotFresh, stale, now)) return null
    return positionsCount?.takeIf { it >= 0 }
}

// Preserve server order across sources. Bound decoding and disclose partial batches.
internal const val DISCOVER_ROW_LIMIT = 256
internal fun discoveryIndices(count: Int) = 0 until minOf(count, DISCOVER_ROW_LIMIT)

internal fun emptyMoversLabel(loading: Boolean, matchingRanks: Int, hasScan: Boolean) = when {
    matchingRanks > 0 -> "No current movers · View $matchingRanks ranked setups"
    loading -> "Loading…"
    !hasScan -> "Market movers unavailable"
    else -> "No current observations for these filters"
}
