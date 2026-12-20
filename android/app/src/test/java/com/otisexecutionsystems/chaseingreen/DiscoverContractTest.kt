package com.otisexecutionsystems.chaseingreen

import java.time.Instant
import org.json.JSONObject
import org.json.JSONArray
import org.junit.Assert.*
import org.junit.Test

class DiscoverContractTest {
    private val at = Instant.ofEpochSecond(1000)
    private val aid = "00000000-0000-0000-0000-000000000001"
    private val cid = "00000000-0000-0000-0000-000000000002"
    private val row = BrokerAccount(aid,"robinhood","A","connected","fresh",aid,null,null,"active",
        null,null,null,"USD", connectionId=cid, owner="fixture")
    private val binding = discoverBinding(listOf(row), row.key(), "fixture")!!
    private fun summary() = JSONObject("""{"provider":"crypto_com","scope":"public_exchange","count":1,
        "received_at":900,"expires":1200,"execution_authority":false}""")
    private fun venue() = JSONObject("""{"id":"kraken:X:spot","native":"X","broker":"kraken","venue":"kraken",
        "product":"spot","asset":"CRYPTO","currency":"USD","session":"24h","symbol":"BTC/USD",
        "price":10,"direction":"LONG","quote":"informational","observed":995,"expires":1100,
        "execution_authority":false,"action":"NO_TRADE"}""")
    private fun batch() = JSONObject().put("evaluated_at",at.toString()).put("expires_at",at.plusSeconds(180).toString())
        .put("missing",JSONArray().put("broad_market")).put("candidates",JSONArray())
        .put("venue_observations",JSONArray().put(venue())).put("venue_catalog",summary())
    private fun ticker() = JSONObject("""{"bid":"1.05","ask":"1.07","observed":990,"received":997,
        "expires":1005,"executable":false}""")
    private fun page(tick: JSONObject) = summary().put("offset",0).put("quotes_received_at",997)
        .put("instruments", JSONArray().put(JSONObject().put("native","X").put("product","SPOT")
            .put("currency","USD").put("quotes_received_at",997).put("quote_status","verified").put("ticker",tick)))
    private val source = VenueSummary("crypto_com",1,900.0,1200.0,null)
    private fun parse(t: JSONObject) = decodePage(page(t), source,0,null,1000.0).rows.single().quote
    private fun account() = JSONObject().put("provider","robinhood").put("account_id",aid)
        .put("connection_id",cid).put("execution_eligible",false).put("execution_authority",false)
        .put("available",true).put("action","NO_TRADE").put("received_at",997).put("expires",1057)
        .put("catalog",JSONArray().put(JSONObject().put("native","X")))
        .put("market_data",JSONArray().put(ticker().put("native","X")))
    private fun rejects(block: () -> Unit) = assertTrue(runCatching(block).isFailure)

    @Test fun venueOnlyBatchAndCatalogOnlyAreValid() {
        val result = ChaseApi().decodeMarket(batch(),at)
        assertEquals("kraken",result.rows.single().provider)
        assertEquals("crypto_com",result.catalogs.single().provider)
        assertTrue(ChaseApi().decodeMarket(batch().put("venue_observations",JSONArray()),at).rows.isEmpty())
        assertFalse(result.rows.single().current(Instant.ofEpochSecond(1100)))
        assertFalse(result.catalogs.single().current(1200.0))
    }

    @Test fun venueSnapshotWithoutBroadTimestampsUsesEarliestEvidenceDeadline() {
        val data = batch().apply { remove("expires_at"); remove("evaluated_at") }
        val result = ChaseApi().decodeMarket(data, at)
        assertEquals(Instant.ofEpochSecond(1100), result.expires)
        assertEquals("kraken", result.rows.single().provider)
        data.remove("venue_observations")
        assertEquals(Instant.ofEpochSecond(1200), ChaseApi().decodeMarket(data, at).expires)
        rejects { ChaseApi().decodeMarket(data, Instant.ofEpochSecond(1200)) }
    }

    @Test fun noBooleanFutureOrConflictingObservation() {
        for (entry in listOf(venue().put("price",true),venue().put("observed",1001),
            venue().put("expires",1000),venue().put("action","BUY"),venue().put("execution_authority",true))) {
            assertTrue(ChaseApi().decodeMarket(batch().put("venue_observations",JSONArray().put(entry)),at).rows.isEmpty())
        }
        val data = batch()
        data.getJSONArray("venue_observations").put(venue().put("price",11))
        assertTrue(ChaseApi().decodeMarket(data,at).rows.isEmpty())
    }

    @Test fun quoteAgeIsIndependentOfCatalogAndReceipt() {
        val q = parse(ticker())!!
        assertTrue(q.current(1004.99))
        assertFalse(q.current(1005.0))
        for (tick in listOf(ticker().put("ask",false),ticker().put("bid",true),ticker().put("bid","NaN"),
            ticker().put("bid",0),ticker().put("bid",2),ticker().put("observed",998),ticker().put("received",996),
            ticker().put("expires",1200),ticker().put("expires",1000),ticker().put("executable",true))) assertNull(parse(tick))
    }

    @Test fun pagesCannotMixSnapshots() {
        val first = decodePage(page(ticker()),source,0,null,1000.0)
        rejects { decodePage(page(ticker()).put("received_at",901),source,0,first,1000.0) }
        rejects { decodePage(page(ticker()).put("quotes_received_at",998),source,0,first,1000.0) }
        rejects { decodePage(page(ticker()),source,1,first,1000.0) }
        val kraken = VenueSummary("kraken",101,900.0,1200.0,null)
        assertTrue(kraken.path(100).endsWith("provider=kraken&offset=100&limit=100"))
        val last = summary().put("provider","kraken").put("scope","public_usd_spot").put("count",101)
            .put("offset",100).put("instruments",JSONArray().put(JSONObject("""{"native":"A","symbol":"A/USD","executable":false}""")))
        assertEquals("A",decodePage(last,kraken,100,null,1000.0).rows.single().native)
    }

    @Test fun rejectWrongOwnerOrConnectionAndUnknownCountsStayUnknown() {
        assertNull(discoverBinding(listOf(row),row.key(),"other"))
        assertNull(discoverBinding(listOf(row,row),row.key(),"fixture"))
        assertNull(discoverBinding(listOf(row),row.key().copy(connection=aid),"fixture"))
        assertNull(discoverBinding(listOf(row.copy(isActive=false)),row.key(),"fixture"))
        assertNull(discoverBinding(listOf(row),null,"fixture"))
        assertTrue(binding.path.endsWith("account_id=$aid&connection_id=$cid"))
        val value = decodeAccount(account(),binding,1000.0)
        assertNull(value.holdings)
        assertNull(value.instruments)
        assertEquals(1,value.quotes.size)
        for (bad in listOf(account().put("provider","kraken"),account().put("account_id",cid),
            account().put("connection_id",aid),account().put("available",false),account().put("action","BUY"),
            account().put("execution_eligible",true),account().put("execution_authority",true),
            account().put("received_at",1001),account().put("expires",1000))) rejects { decodeAccount(bad,binding,1000.0) }
        val data = account()
        data.getJSONArray("market_data").put(ticker().put("native","X").put("bid","1.04"))
        assertTrue(decodeAccount(data,binding,1000.0).quotes.isEmpty())
    }
}
