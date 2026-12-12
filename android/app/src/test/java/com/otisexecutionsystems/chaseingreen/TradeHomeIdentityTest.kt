package com.otisexecutionsystems.chaseingreen

import org.junit.Assert.assertEquals
import org.junit.Test

class TradeHomeIdentityTest {
    private fun trade(account: String, connection: String) = OpenTrade(
        id = "example", symbol = "NVDA", direction = "long", quantity = 1.0,
        account = "Same display name", unrealizedPnl = null, freshness = "stale", markedAt = null,
        brokerConfirmed = true, currency = "USD", provider = "ibkr", connectionId = connection,
        canonicalAccountId = null, accountGroupKey = null, brokerAccountId = account,
        activitySubtype = null, activeEligible = true, openState = "open",
        sourceMode = "broker", entrySource = "broker_position_snapshot",
        externalPositionId = "ibkr:$connection:position:4815747", providerPair = "4815747",
        entryPrice = 100.0, currentPrice = null, stopLoss = null, takeProfit = null)

    @Test fun accountLabelsNeverExposeFullNativeIds() {
        assertEquals("Otis ••••1967", safeAccountLabel("Otis U26581967"))
        assertEquals("Account ••••7960", safeAccountLabel("Account 317960"))
        assertEquals("Manual account", safeAccountLabel("Manual account"))
    }

    @Test fun appleMarketPresetsResolveBeforeGeneralMarketRequest() {
        assertEquals("NQ=F", resolveMarketSymbol("nq"))
        assertEquals("GC=F", resolveMarketSymbol("Gold"))
        assertEquals("BTC-USD", resolveMarketSymbol("BTCUSD"))
        assertEquals("AAPL", resolveMarketSymbol("aapl"))
    }

    @Test fun brokerGroupsUseStableIdentityNotDisplayName() {
        val personal = trade("U21161141", "personal-connection")
        val business = trade("U26581967", "business-connection")
        assertEquals(true, brokerAccountGroupIdentity(personal) != brokerAccountGroupIdentity(business))
        assertEquals(true, showsPositionSnapshot(personal))
        assertEquals(false, showsPositionSnapshot(personal.copy(externalPositionId = "ibkr:wrong:position:4815747")))
    }
}
