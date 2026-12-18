package com.otisexecutionsystems.chaseingreen

import java.util.UUID

/** Mirrors TradePresentationPolicy.brokerAccountGroupIdentity in the Apple application. */
internal fun brokerAccountGroupIdentity(trade: OpenTrade): String {
    trade.canonicalAccountId?.let { candidate ->
        runCatching { UUID.fromString(candidate) }.getOrNull()?.let { return "account|${it.toString().lowercase()}" }
    }
    val provider = trade.provider.trim().lowercase()
    if (provider == "ibkr") {
        val account = sequenceOf(trade.canonicalAccountId, trade.brokerAccountId, trade.accountGroupKey)
            .filterNotNull().firstOrNull { it.isNotBlank() } ?: "ungrouped"
        return "ibkr|${trade.connectionId.orEmpty().lowercase()}|${account.lowercase()}"
    }
    val identity = sequenceOf(trade.connectionId, trade.canonicalAccountId,
        trade.accountGroupKey, trade.brokerAccountId)
        .filterNotNull().map(String::trim).firstOrNull { it.isNotBlank() } ?: "ungrouped"
    return "$provider|${identity.lowercase()}"
}

internal fun matchedBrokerAccount(trade: OpenTrade, accounts: List<BrokerAccount>): BrokerAccount? =
    accounts.singleOrNull { account ->
        (trade.connectionId == null || account.connectionId == trade.connectionId) &&
            (trade.canonicalAccountId?.let { id ->
                account.id.equals(id, true) || account.canonicalId?.equals(id, true) == true
            } ?: (account.id.equals(trade.brokerAccountId, true) ||
                account.accountId != null && account.accountId == trade.brokerAccountId &&
                trade.connectionId != null))
    }

/** Mirrors the Apple position-snapshot display gate; stale data remains displayable, not executable. */
internal fun showsPositionSnapshot(trade: OpenTrade): Boolean {
    if (trade.sourceMode == "manual") return true
    if (trade.provider.lowercase() != "ibkr") return trade.activeEligible ||
        (trade.provider.lowercase() == "kraken" && trade.brokerConfirmed)
    val connection = trade.connectionId ?: return false
    val account = trade.canonicalAccountId ?: trade.brokerAccountId ?: return false
    val instrument = trade.providerPair ?: return false
    val external = trade.externalPositionId ?: return false
    return trade.entrySource == "broker_position_snapshot" && trade.brokerConfirmed &&
        account.isNotBlank() && external.startsWith("ibkr:$connection:") && external.endsWith(":$instrument")
}
