package com.otisexecutionsystems.chaseingreen

import java.time.Instant
import org.junit.Assert.*
import org.junit.Test

class DiscoverMovementsTest {
    private val now = Instant.parse("2026-12-21T12:00:00Z")
    private val row = ScanRow("TEST", 0.000013, now, now.plusSeconds(15), true, "informational",
        null, null, null, null, null, 1.0, provider="kraken", product="spot", direction="SHORT", source="Founder")
    @Test fun signOnlyAndMissingIsNotFlat() {
        assertEquals(Movement.UP, row.movement())
        assertEquals(Movement.FLAT, row.copy(momentum=-0.0).movement())
        assertEquals(Movement.DOWN, row.copy(momentum=-0.0004).movement())
        assertNull(row.copy(momentum=null).movement())
        assertNull(row.copy(momentum=Double.NaN).movement())
        assertEquals("$0.000013", row.usdLabel())
    }
    @Test fun keepOrderWithoutResearchOrAccountRequirements() {
        val second = row.copy(symbol="TEST2", momentum=22.0, delivery="delayed")
        val expired = row.copy(expires=now)
        assertEquals(listOf(row,second),movementRows(listOf(row,expired,second,row.copy(observed=now.plusSeconds(1))),now))
        assertTrue(movementRows(listOf(row), now.plusSeconds(15)).isEmpty())
    }

    @Test fun exactIdentityExpiryAndMissingChange() {
        val raw = org.json.JSONObject("""{"provider":"kraken","execution_authority":false,"instruments":[
            {"provider":"kraken","native":"XXBTZUSD","symbol":"BTC/USD","product":"spot","currency":"USD",
             "received":1000,"expires":1030,"price":20,"change_pct":null,"execution_authority":false}]}""")
        fun decode(at: Long = 1001) = decodeMovements(raw,"kraken",Instant.ofEpochSecond(at)).prices
        val row = decode().single()
        assertTrue(row.receiptOnly)
        assertEquals("XXBTZUSD",row.native)
        assertNull(row.movement())
        assertTrue(decode(999).isEmpty())
        assertTrue(decode(1030).isEmpty())
        val item = raw.getJSONArray("instruments").getJSONObject(0)
        item.put("provider","yahoo")
        assertTrue(decode().isEmpty())
        item.put("provider","kraken").put("product","perpetual")
        assertTrue(decode().isEmpty())
        item.put("product","spot")
        raw.getJSONArray("instruments").put(item)
        assertTrue(decode().isEmpty())
    }

    @Test fun exchangePercentIsAlreadySignedAndCurrencyIsNative() {
        val raw = org.json.JSONObject("""{"provider":"crypto_com","execution_authority":false,"instruments":[
            {"provider":"crypto_com","native":"BTC_USDT","symbol":"BTC_USDT","product":"CCY_PAIR","currency":"USDT",
             "observed":1000,"expires":1015,"price":20,"change_pct":-0.23,"execution_authority":false}]}""")
        val row = decodeMovements(raw,"crypto_com",Instant.ofEpochSecond(1001)).prices.single()
        assertEquals("20 USDT",row.priceLabel())
        assertEquals("−0.23%",row.percentLabel())
        assertTrue(row.matchesSide("Short"))
        assertFalse(row.matchesSide("Long"))
        assertTrue(row.copy(momentum=0.0).matchesSide("Both"))
        assertFalse(row.copy(momentum=0.0).matchesSide("Short"))
        assertEquals(7,movementProviders.map(::marketSource).distinct().size)
    }

    @Test fun expiredIbkrKeepsOnlyTheExactContractAndBinding() {
        val raw = org.json.JSONObject("""{"provider":"ibkr","execution_authority":false,"instruments":[
            {"provider":"ibkr","native":"123","symbol":"TEST","product":"OPT","currency":"USD",
             "account_id":"one","connection_id":"two","observed":1000,"expires":1015,
             "price":5,"change_pct":1.2,"execution_authority":false}]}""")
        val catalog = decodeMovements(raw,"ibkr",Instant.ofEpochSecond(1015))
        assertTrue(catalog.prices.isEmpty())
        assertEquals(MovementInstrument("ibkr","123","TEST","OPT","USD","one","two"), catalog.unpriced.single())
        raw.getJSONArray("instruments").getJSONObject(0).remove("connection_id")
        assertTrue(decodeMovements(raw,"ibkr",Instant.ofEpochSecond(1015)).unpriced.isEmpty())
    }

    @Test fun missingPriceCannotBecomeANeutralQuote() {
        val body = org.json.JSONObject("""{"provider":"robinhood","execution_authority":false,"instruments":[
            {"provider":"robinhood","native":"TEST-USD","symbol":"TEST-USD","product":"spot","currency":"USD",
             "price":null,"observed":null,"expires":null,"change_pct":0,"execution_authority":false}]}""")
        val catalog = decodeMovements(body,"robinhood",now)
        assertEquals("TEST-USD",catalog.unpriced.single().native)
        assertTrue(catalog.prices.isEmpty())
    }
}
