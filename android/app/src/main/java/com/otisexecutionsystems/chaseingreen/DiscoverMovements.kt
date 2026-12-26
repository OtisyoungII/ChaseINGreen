package com.otisexecutionsystems.chaseingreen

import java.time.Instant
import java.util.Locale

internal enum class Movement(val title: String, val arrow: String) {
    UP("Going Up", "↑"), FLAT("Neutral", "→"), DOWN("Going Down", "↓")
}

// Only signed change fields from the market response. Never use a trade bias or a rank.
internal fun ScanRow.movement(): Movement? {
    val change = momentum?.takeIf { it.isFinite() } ?: return null
    return when {
        change > 0 -> Movement.UP
        change < 0 -> Movement.DOWN
        else -> Movement.FLAT
    }
}

internal fun ScanRow.reference() = when {
    basis == "previous_observation" -> "From previous observation"
    provider == "kraken" && product == "spot" -> "From UTC open"
    basis == "24h" -> "24h"
    provider == "yahoo" && asset == "STOCK" -> "From last close"
    else -> "Provider change"
}

internal fun ScanRow.percentLabel(): String {
    val value = momentum ?: return "—"
    if (value == 0.0) return "0.00%"
    val sign = if (value > 0) "+" else "−"
    val magnitude = kotlin.math.abs(value)
    return sign + if (magnitude < 0.01) "<0.01%" else String.format(Locale.US, "%.2f%%", magnitude)
}

internal fun ScanRow.usdLabel(): String = java.text.NumberFormat.getCurrencyInstance(Locale.US).apply {
    maximumFractionDigits = if (price >= 1) 2 else 10
}.format(price).let { if (it == "$0.00" && price > 0) "<$0.0000000001" else it }

internal fun ScanRow.category() = when (asset) {
    "STOCK" -> "Stocks"
    "FUTURE" -> "Futures"
    "CRYPTO" -> if (product == "perpetual") "Perpetuals" else "Crypto"
    "ETF" -> "ETFs"
    "FX" -> "FX"
    else -> asset?.lowercase()?.replaceFirstChar(Char::uppercase) ?: "Other"
}

internal fun movementRows(rows: List<ScanRow>, now: Instant) = rows.filter {
    it.current(now) && it.price.isFinite() && it.price > 0 && !it.provider.isNullOrBlank()
}
