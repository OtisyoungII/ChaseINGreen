package com.otisexecutionsystems.chaseingreen

import java.util.UUID
import kotlin.math.abs

/** Local preparation only. No provider order or Chase execution request is exposed by this model. */
internal data class OfficialOrderDraft(
    val accountId: String?, val connectionId: String?, val connectionMode: String?,
    val symbol: String, val side: String, val orderType: String, val quantity: Double?,
    val activationPrice: Double?, val stopLoss: Double?, val takeProfit: Double?,
    val maxPriceMovement: Double?, val maxLoss: Double?, val maxMargin: Double?
)

internal data class OfficialTicketEvidence(
    val accountId: String, val connectionId: String, val symbol: String,
    val bid: Double, val ask: Double, val receivedAtEpochMs: Long,
    val minimumVolume: Double, val volumeStep: Double,
    val accountCurrency: String, val equity: Double?, val modeledLoss: Double?, val requiredMargin: Double?
)

internal object OfficialOrderReview {
    /** A review artifact only. It is never serialized as a provider order. */
    fun fixturePreview(draft: OfficialOrderDraft, evidence: OfficialTicketEvidence,
                       admin: Boolean, nowEpochMs: Long): String? {
        if (blockers(draft, evidence, admin, nowEpochMs).isNotEmpty()) return null
        val sidePrice = if (draft.side == "BUY") evidence.ask else evidence.bid
        return "${draft.side} ${draft.quantity} ${draft.symbol} · ${draft.orderType} · " +
            "reference ${sidePrice} ${evidence.accountCurrency} · " +
            "stop ${draft.stopLoss ?: "none"} · target ${draft.takeProfit ?: "none"} · " +
            "modeled loss ${evidence.modeledLoss} · margin ${evidence.requiredMargin}"
    }

    fun blockers(draft: OfficialOrderDraft, evidence: OfficialTicketEvidence?, admin: Boolean,
                 nowEpochMs: Long): List<String> {
        val errors = mutableListOf<String>()
        if (!admin) errors += "Owner administration required"
        if (draft.accountId?.let { runCatching { UUID.fromString(it) }.isSuccess } != true ||
            draft.connectionId?.let { runCatching { UUID.fromString(it) }.isSuccess } != true ||
            draft.connectionMode != "official_trader_api") errors += "Exact official account connection required"
        if (!draft.symbol.matches(Regex("[A-Za-z0-9._-]{1,32}")) || draft.side !in setOf("BUY", "SELL") ||
            draft.orderType !in setOf("MARKET", "LIMIT", "STOP")) errors += "Supported instrument, side and order type required"
        if (draft.quantity == null || !draft.quantity.isFinite() || draft.quantity <= 0) errors += "Valid quantity required"
        if (draft.orderType != "MARKET" && (draft.activationPrice == null || !draft.activationPrice.isFinite() || draft.activationPrice <= 0))
            errors += "Pending order activation price required"
        if (draft.stopLoss != null && (!draft.stopLoss.isFinite() || draft.stopLoss <= 0)) errors += "Valid stop required"
        if (draft.takeProfit != null && (!draft.takeProfit.isFinite() || draft.takeProfit <= 0)) errors += "Valid target required"
        if (draft.maxPriceMovement == null || !draft.maxPriceMovement.isFinite() || draft.maxPriceMovement < 0 ||
            draft.maxLoss == null || !draft.maxLoss.isFinite() || draft.maxLoss <= 0 ||
            draft.maxMargin == null || !draft.maxMargin.isFinite() || draft.maxMargin <= 0)
            errors += "Explicit confirmation tolerances required"
        if (evidence == null) { errors += "Fresh broker quote, instrument and account risk evidence required"; return errors }
        if (evidence.accountId != draft.accountId || evidence.connectionId != draft.connectionId ||
            !evidence.symbol.equals(draft.symbol, true)) errors += "Evidence scope does not match the selected account and instrument"
        if (nowEpochMs < evidence.receivedAtEpochMs || nowEpochMs - evidence.receivedAtEpochMs > 15_000)
            errors += "Broker quote is stale"
        if (!evidence.bid.isFinite() || !evidence.ask.isFinite() || evidence.bid <= 0 || evidence.ask < evidence.bid)
            errors += "Broker bid/ask unavailable"
        if (evidence.minimumVolume <= 0 || evidence.volumeStep <= 0 ||
            draft.quantity != null && (draft.quantity < evidence.minimumVolume ||
                abs(draft.quantity / evidence.volumeStep - kotlin.math.round(draft.quantity / evidence.volumeStep)) > 1e-7))
            errors += "Quantity violates broker minimum or increment"
        if (evidence.accountCurrency.isBlank() || evidence.equity == null || evidence.equity <= 0 ||
            evidence.modeledLoss == null || evidence.requiredMargin == null ||
            draft.maxLoss != null && evidence.modeledLoss > draft.maxLoss ||
            draft.maxMargin != null && evidence.requiredMargin > draft.maxMargin)
            errors += "Account risk or margin evidence is insufficient"
        return errors
    }
}
