package com.otisexecutionsystems.chaseingreen

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import android.util.Base64
import android.net.Uri
import java.net.HttpURLConnection
import java.net.URL

internal class Unauthorized : Exception()
internal class AccessDenied : Exception()
internal class ApiStatus(val code: Int) : IllegalStateException("ChaseINGreen API returned HTTP $code")

/** Decoded only for local consistency checks; the backend verifies the token signature. */
internal fun tokenAudienceMatches(accessToken: String): Boolean = runCatching {
    val payload = accessToken.split('.').getOrNull(1) ?: return false
    val claims = JSONObject(String(Base64.decode(payload, Base64.URL_SAFE or Base64.NO_WRAP)))
    val audience = claims.opt("aud")
    when (audience) {
        is String -> audience == BuildConfig.AUTH_AUDIENCE
        is JSONArray -> (0 until audience.length()).any { audience.optString(it) == BuildConfig.AUTH_AUDIENCE }
        else -> false
    }
}.getOrDefault(false)

/** Owner-scoped AWS requests. Redirects are disabled for bearer-authenticated traffic. */
internal class ChaseApi {
    private suspend fun request(path: String, accessToken: String, method: String, body: String? = null): String = withContext(Dispatchers.IO) {
        require(path.startsWith("/") && !path.startsWith("//"))
        val connection = URL(BuildConfig.API_BASE + path).openConnection() as HttpURLConnection
        try {
            connection.instanceFollowRedirects = false
            connection.requestMethod = method
            connection.connectTimeout = 10_000
            connection.readTimeout = if (path.startsWith("/opportunity-screener")) 45_000 else 25_000
            connection.setRequestProperty("Authorization", "Bearer $accessToken")
            connection.setRequestProperty("Accept", "application/json")
            if (path == "/pre-trade/context" || path == "/trade-opportunities/analyze")
                connection.setRequestProperty("X-CIG-Market-Evidence", "2")
            if (body != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.bufferedWriter().use { it.write(body) }
            }
            when (connection.responseCode) {
                in 200..299 -> connection.inputStream.bufferedReader().use { it.readText() }
                401 -> throw Unauthorized()
                403 -> throw AccessDenied()
                else -> throw ApiStatus(connection.responseCode)
            }
        } finally { connection.disconnect() }
    }

    private suspend fun get(path: String, accessToken: String) = request(path, accessToken, "GET")

    suspend fun me(token: String): Customer {
        val json = JSONObject(get("/me", token))
        return Customer(json.text("user_id"), json.text("email"), json.optString("plan", "free"),
            json.optBoolean("is_gold"), json.optBoolean("is_banned"), json.optBoolean("is_admin"),
            json.optBoolean("is_secret"))
    }

    suspend fun health(token: String): String = JSONObject(get("/health", token)).text("status") ?: "unavailable"

    suspend fun tradeStats(token: String): TradeStats {
        val json = JSONObject(get("/trade-stats/summary", token))
        return TradeStats(json.optInt("total_closed_trades"), json.optInt("winning_trades"),
            json.optDoubleOrNull("win_rate"), json.optDoubleOrNull("total_net_pnl"),
            json.optDoubleOrNull("total_realized_pnl"), json.text("currency"),
            json.optBoolean("monetary_totals_comparable"), json.optInt("unconfirmed_closed_trades"),
            json.optDoubleOrNull("total_gross_pnl"), json.optDoubleOrNull("total_supported_costs"),
            json.optDoubleOrNull("avg_win"), json.optDoubleOrNull("avg_loss"))
    }

    suspend fun tradingCalendar(token: String, start: String?, end: String?, accountKey: String? = null): TradingCalendar {
        val query = buildList {
            add("timezone=${Uri.encode(java.time.ZoneId.systemDefault().id)}")
            start?.let { add("start_date=$it") }
            end?.let { add("end_date=$it") }
            accountKey?.let { add("account_key=${Uri.encode(it)}") }
        }.joinToString("&")
        val json = JSONObject(get("/trading-calendar?$query", token))
        val rows = json.optJSONArray("days") ?: JSONArray()
        val summary = json.optJSONObject("summary")
        return TradingCalendar(summary?.optInt("total_days"),
            (0 until rows.length()).mapNotNull { index ->
                val item = rows.optJSONObject(index) ?: return@mapNotNull null
                TradingDay(item.text("trade_date") ?: return@mapNotNull null,
                    item.text("summary"), item.text("calendar_tone"),
                    item.optDoubleOrNull("total_pnl"), item.text("currency"),
                    item.optInt("total_trades"), item.optInt("winning_trades"), item.optInt("losing_trades"),
                    item.optInt("unconfirmed_pnl_trades"), item.optBoolean("monetary_totals_comparable", true))
            }, summary?.optInt("green_days"), summary?.optInt("red_days"), summary?.optInt("flat_days"),
            summary?.optDoubleOrNull("total_pnl"), summary?.optDoubleOrNull("average_daily_pnl"),
            summary?.optDoubleOrNull("win_rate"), summary?.text("currency"),
            summary?.optBoolean("monetary_totals_comparable", false) ?: false,
            summary?.optInt("total_trades"), summary?.optInt("unconfirmed_pnl_count"))
    }

    suspend fun tradingCalendarDay(token: String, date: String, accountKey: String? = null): TradingCalendarDayDetail {
        require(date.matches(Regex("\\d{4}-\\d{2}-\\d{2}")))
        val accountQuery = accountKey?.let { "&account_key=${Uri.encode(it)}" }.orEmpty()
        val json = JSONObject(get("/trading-calendar/day/$date?timezone=${Uri.encode(java.time.ZoneId.systemDefault().id)}$accountQuery", token))
        val day = json.optJSONObject("day")
        val trades = json.optJSONArray("trades") ?: JSONArray()
        val fills = json.optJSONArray("broker_executions") ?: JSONArray()
        return TradingCalendarDayDetail(date, day?.text("summary"), day?.optInt("total_trades"),
            day?.optDoubleOrNull("total_pnl"), day?.text("currency"),
            day?.optBoolean("monetary_totals_comparable", false) ?: false,
            day?.optDoubleOrNull("win_rate"),
            (0 until minOf(trades.length(), 100)).mapNotNull { index ->
                val item = trades.optJSONObject(index) ?: return@mapNotNull null
                CalendarTrade(item.text("symbol") ?: "Unknown symbol", item.text("direction"),
                    item.optDoubleOrNull("realized_pnl") ?: item.optDoubleOrNull("pnl"),
                    item.text("currency"), item.text("status"))
            }, fills.length())
    }

    suspend fun playAccountId(token: String): String =
        JSONObject(request("/me/google-play-subscription/context", token, "GET"))
            .getString("obfuscated_account_id")

    suspend fun syncPlayPurchase(token: String, purchaseToken: String): Boolean {
        val body = JSONObject().put("purchase_token", purchaseToken).toString()
        return JSONObject(request("/me/google-play-subscription/sync", token, "POST", body))
            .optBoolean("success", false)
    }

    suspend fun deleteAccount(token: String): Boolean =
        JSONObject(request("/me", token, "DELETE")).optBoolean("account_deleted", false)

    suspend fun portfolio(token: String): Portfolio {
        val json = JSONObject(get("/portfolio", token))
        val accounts = json.optJSONArray("accounts") ?: JSONArray()
        return Portfolio(json.optDoubleOrNull("total_equity"), json.optDoubleOrNull("total_cash"),
            json.optDoubleOrNull("total_daily_pnl"), json.optString("summary", ""),
            (0 until accounts.length()).map { index ->
                val item = accounts.getJSONObject(index)
                Account(item.optString("broker", "Broker"), item.optString("account_id", ""),
                    item.text("account_name"), item.optDoubleOrNull("equity"),
                    item.optString("account_group", ""), item.optBoolean("stale"),
                    item.optBoolean("connected"), item.optString("risk_tone", "unknown"),
                    item.optDoubleOrNull("available_funds"), item.optDoubleOrNull("buying_power"))
            }, json.optString("portfolio_tone", "unknown"),
            json.optJSONArray("warnings")?.strings() ?: emptyList(),
            json.optJSONArray("actions")?.strings() ?: emptyList())
    }

    suspend fun watchlists(token: String): List<Watchlist> {
        val array = JSONArray(get("/watchlists", token))
        return (0 until array.length()).map { index ->
            val item = array.getJSONObject(index)
            val symbols = item.optJSONArray("symbols") ?: JSONArray()
            Watchlist(item.optString("id"), item.optString("title", "Watchlist"),
                (0 until symbols.length()).map { symbols.optString(it) })
        }
    }

    suspend fun readAqua(token: String, row: BrokerAccount, subject: String): AquaSnapshot {
        val claims = JSONObject(String(Base64.decode(token.split(".")[1], Base64.URL_SAFE or Base64.NO_WRAP)))
        require(tokenAudienceMatches(token) && claims.getString("sub") == subject && row.aquaEligible(subject))
        val body = JSONObject().put("broker", "Aqua Funding").put("account_id", row.number)
            .put("canonical_account_id", row.id).put("connection_id", row.connectionId)
            .put("symbols", JSONArray()).put("include_empty_accounts", false)
        return decodeAqua(JSONObject(request("/match-trader/positions", token, "POST", body.toString())), row, subject)
    }

    suspend fun addManual(token: String, id: String, broker: String, label: String, balance: Double) {
        require(broker.isNotBlank() && label.isNotBlank() && balance.isFinite())
        val body = JSONObject().put("creation_id", id).put("broker", broker.trim())
            .put("account_name", label.trim()).put("balance", balance).put("currency", "USD")
        val saved = JSONObject(request("/broker-accounts/manual-sync", token, "POST", body.toString()))
        check(saved.text("id") == id)
    }

    suspend fun participation(token: String, id: String, state: String) {
        require(java.util.UUID.fromString(id).toString() == id && state in listOf("active", "available", "ignored"))
        request("/broker-accounts/$id/participation", token, "PATCH",
            JSONObject().put("participation_state", state).toString())
    }

    suspend fun brokerAccounts(token: String, includeInactive: Boolean = false): List<BrokerAccount> {
        val array = JSONArray(get("/broker-accounts?include_inactive=$includeInactive", token))
        return (0 until array.length()).map { index ->
            val item = array.getJSONObject(index)
            val state = item.optJSONObject("broker_current_state")
            val sync = item.text("last_successful_sync") ?: state?.text("snapshot_received_at")
            val current = freshBrokerSnapshot(sync, state?.optDoubleOrNull("snapshot_max_age_seconds"),
                state?.optBoolean("snapshot_fresh") == true, item.optBoolean("stale"))
            val capacity = state?.optJSONObject("account_capacity")?.takeIf {
                val stamp = instantOf(state.text("snapshot_received_at"))
                current && stamp != null && state.limits()?.current(stamp, item.text("currency"), java.time.Instant.now()) == true
            }
            val count = state?.optDoubleOrNull("current_holding_count")?.takeIf {
                current && state.optBoolean("membership_complete") && it >= 0 && it % 1 == 0.0
            } ?: item.optDoubleOrNull("positions_count")?.takeIf { it >= 0 && it % 1 == 0.0 }
            BrokerAccount(item.optString("id"), item.optString("broker", "Broker"),
                item.text("account_name") ?: item.text("account_number") ?: "Account",
                item.text("connection_status") ?: "Unknown",
                item.text("data_state") ?: "Unknown", item.text("canonical_account_id"),
                capacity?.optDoubleOrNull("equity") ?: item.optDoubleOrNull("equity"),
                item.text("account_type") ?: item.text("broker_account_type"),
                item.text("account_status"), item.optDoubleOrNull("daily_drawdown_limit"),
                item.optDoubleOrNull("daily_drawdown_remaining"), sync,
                item.text("currency"), item.text("account_id"), item.text("display_name"),
                item.text("provider_account_name"), item.optBoolean("is_active", true),
                item.text("participation_state"), item.text("source_mode"), item.text("account_mode"),
                item.text("ownership_type"), item.text("funding_type"), item.optBoolean("stale") || (state != null && !current),
                item.text("last_manual_update_at"), item.text("broker_connection_id"),
                count?.toInt(), item.text("connection_mode"),
                capacity?.optDoubleOrNull("balance") ?: item.optDoubleOrNull("balance"),
                item.optDoubleOrNull("cash_balance"), state?.optDoubleOrNull("current_account_value")?.takeIf { current },
                state?.optDoubleOrNull("pending_orders_count")?.takeIf {
                    current && state.optBoolean("pending_orders_complete") && it >= 0 && it % 1 == 0.0
                }?.toInt(), item.optDoubleOrNull("broker_reported_equity")?.takeIf { current },
                item.optDoubleOrNull("buying_power"), item.text("user_id"), item.text("account_number"),
                state?.text("snapshot_received_at"), state?.limits(), item.text("workspace_state"),
                item.text("verified_identity_key"))
        }
    }

    suspend fun openTrades(token: String): List<OpenTrade> {
        val rows = JSONArray(get("/trades/open", token))
        return (0 until minOf(rows.length(), 100)).mapNotNull { index ->
            val item = rows.optJSONObject(index) ?: return@mapNotNull null
            OpenTrade(item.text("id") ?: return@mapNotNull null,
                item.text("symbol") ?: return@mapNotNull null,
                item.text("direction") ?: "unknown", item.optDoubleOrNull("quantity"),
                item.text("broker_account_name") ?: item.text("account_display_name"),
                item.optDoubleOrNull("current_unrealized_pnl") ?: item.optDoubleOrNull("open_pnl"),
                item.text("broker_freshness"), item.text("mark_at"), item.optBoolean("broker_confirmed"),
                item.text("currency"), item.text("provider") ?: item.text("platform") ?: "unknown",
                item.text("connection_id"), item.text("canonical_account_id"),
                item.text("account_group_key"), item.text("broker_account_id"),
                item.text("activity_subtype"), item.optBoolean("active_eligible", true),
                item.text("open_state"), item.text("source_mode"), item.text("entry_source"),
                item.text("external_position_id"), item.text("provider_pair"),
                item.optDoubleOrNull("entry_price"), item.optDoubleOrNull("current_price"),
                item.optDoubleOrNull("stop_loss"), item.optDoubleOrNull("take_profit"), item.optDoubleOrNull("available_quantity"))
        }
    }

    suspend fun adminSummary(token: String): AdminSummary {
        val json = JSONObject(get("/admin/dashboard", token))
        val users = json.optJSONObject("users")
        val trades = json.optJSONObject("trades")
        return AdminSummary(users?.optInt("total"), users?.optInt("gold"),
            trades?.optInt("open"), trades?.optInt("closed"))
    }

    suspend fun autoTraderSnapshot(token: String): AutoTraderSnapshot {
        val json = JSONObject(get("/admin/auto-trader/snapshot", token))
        return AutoTraderSnapshot(json.text("generated_at"), json.text("mode"),
            json.text("blocker"), json.optBoolean("trading_enabled"),
            json.text("risk_status"), json.text("recovery"))
    }

    suspend fun scan(token: String): List<ScanRow> {
        val batch = JSONObject(get("/opportunity-screener/market", token))
        val expiry = java.time.Instant.parse(batch.getString("expires_at"))
        val rows = batch.getJSONArray("candidates")
        require(rows.length() in 1..256)
        val seen = mutableSetOf<String>()
        return (0 until rows.length()).map { index ->
            val row = rows.getJSONObject(index)
            val i = row.getJSONObject("instrument")
            val o = row.getJSONObject("observation")
            val m = row.getJSONObject("market")
            val symbol = i.getString("symbol")
            val price = o.getDouble("price")
            require(row.get("execution_authority") == false && i.text("provider") == "yahoo" &&
                i.text("currency") == "USD" && i.text("canonical_id") == "yahoo:$symbol" &&
                symbol.isNotBlank() && seen.add(symbol) && price.isFinite() && price > 0)
            ScanRow(symbol, price, java.time.Instant.parse(o.getString("observed_at")),
                minOf(expiry, m.text("stale_at")?.let(java.time.Instant::parse) ?: java.time.Instant.EPOCH),
                row.text("freshness") == "fresh", o.getString("delivery"), m.text("phase"),
                m.optInt("signal_rank").takeIf { it > 0 }, m.optDoubleOrNull("signal_at"),
                m.optDoubleOrNull("signal_until"), m.optDoubleOrNull("rvol"), m.optDoubleOrNull("momentum_pct"),
                i.text("venue"), java.time.Instant.parse(batch.getString("evaluated_at")), expiry,
                m.optDoubleOrNull("volume"), m.optDoubleOrNull("session_volume"), m.text("source"),
                o.text("session") == "PRE")
        }
    }

    suspend fun recent(token: String, before: Int?): ObservationPage {
        val json = JSONObject(get("/opportunity-screener/market/recent" + (before?.let { "?before=$it" } ?: ""), token))
        val rows = json.getJSONArray("items")
        require(rows.length() <= 50)
        val ids = mutableSetOf<Int>()
        val items = (0 until rows.length()).map { index ->
            val item = rows.getJSONObject(index)
            val evidence = item.getJSONObject("evidence")
            val i = evidence.getJSONObject("instrument")
            val symbol = i.getString("symbol")
            val o = evidence.getJSONObject("observation")
            val last = item.getJSONObject("latest")
            val market = evidence.getJSONObject("market")
            val price = o.getDouble("price")
            val latest = last.getDouble("price")
            require(ids.add(item.getInt("id")) && evidence.get("execution_authority") == false &&
                i.text("provider") == "yahoo" && i.text("currency") == "USD" &&
                symbol.isNotBlank() && i.text("canonical_id") == "yahoo:$symbol" &&
                price.isFinite() && price > 0 && latest.isFinite() && latest > 0)
            val row = ScanRow(symbol, price, java.time.Instant.parse(o.getString("observed_at")),
                java.time.Instant.parse(item.getString("expires")), false, "historical", null, null, null, null,
                market.optDoubleOrNull("rvol"), market.optDoubleOrNull("momentum_pct"), i.text("venue"),
                java.time.Instant.parse(item.getString("detected")), volume = market.optDoubleOrNull("volume"),
                sessionVolume = market.optDoubleOrNull("session_volume"))
            ObservationRecord(row, latest, java.time.Instant.parse(last.getString("observed_at")),
                item.text("reason") ?: "Observation expires " + row.expires)
        }
        return ObservationPage(items, if (json.isNull("before")) null else json.getInt("before"), false)
    }

    suspend fun sizing(token: String, key: AccountKey, symbol: String, side: String, entry: Double, stop: Double): String {
        val row = resolveSelection(accountPages(brokerAccounts(token), false), key)
        val equity = row?.reportedEquity
        if (row == null || row.stale || equity == null || equity <= 0 || row.sourceMode == "manual")
            return "Fresh broker equity unavailable for this account. No default balance was used."
        require(validPlan(side, entry, stop))
        val body = JSONObject().put("account_key", row.id).put("broker", row.broker).put("symbol", symbol)
            .put("account_balance", row.balance).put("account_equity", equity).put("buying_power", row.buyingPower)
            .put("side", side).put("entry_price", entry).put("stop_price", stop)
            .put("pdt_sensitive", false).put("prop_firm", false)
        val response = JSONObject(request("/position-size/recommend", token, "POST", body.toString()))
        check(response.optBoolean("success"))
        val result = response.getJSONObject("position_size")
        require(result.text("account_key")?.let { it == row.id } != false &&
            result.text("symbol")?.let { it == symbol } != false)
        return listOfNotNull(result.text("summary"),
            "Suggested quantity: " + (result.optDoubleOrNull("recommended_size") ?: "Unavailable"),
            "Modeled risk: " + (result.optDoubleOrNull("dollar_risk") ?: "Unavailable") + " · account currency",
            result.optJSONArray("warnings")?.strings()?.joinToString("\n")).joinToString("\n")
    }

    suspend fun discoverOpportunities(token: String): ScreenerSnapshot {
        val json = JSONObject(get("/opportunity-screener?asset=ALL&direction=BOTH", token))
        val generation = json.optJSONObject("generation")
        val rows = generation?.optJSONArray("candidates") ?: JSONArray()
        return ScreenerSnapshot(json.text("availability") ?: "unavailable", json.text("status") ?: "unavailable",
            generation?.text("evaluated_at"), (0 until minOf(rows.length(), 40)).mapNotNull { index ->
                val item = rows.optJSONObject(index) ?: return@mapNotNull null
                val instrument = item.optJSONObject("instrument") ?: return@mapNotNull null
                ScreenerCandidate(instrument.text("symbol") ?: return@mapNotNull null,
                    instrument.text("name"), item.text("qualification"), item.text("state"),
                    item.optDoubleOrNull("score"), item.text("freshness"),
                    instrument.text("asset_class"), item.text("direction"), item.optInt("rank").takeIf { item.has("rank") },
                    item.optJSONArray("reasons")?.strings() ?: emptyList(), instrument.text("provider"),
                    instrument.text("provider_symbol"), instrument.text("canonical_id"),
                    item.optJSONObject("observation")?.text("observed_at"), item.text("candle_observed_at"),
                    instrument.text("currency"), item.optJSONObject("observation")?.optDoubleOrNull("price"),
                    item.optJSONObject("thesis")?.text("why_this"), item.optJSONObject("thesis")?.text("why_now"),
                    item.optJSONObject("thesis")?.text("confirmation"), item.optJSONObject("thesis")?.text("invalidation"),
                    item.optJSONObject("thesis")?.text("timing_risk"))
            }, generation?.text("expires_at"), generation?.optInt("universe_count"),
            generation?.optInt("observed_count"), generation?.optInt("ranked_count"),
            generation?.optInt("scanned_count"), generation?.optInt("unavailable_count"))
    }

    suspend fun preTradeContext(token: String, symbol: String): PreTradeContext {
        val body = JSONObject().put("symbol", symbol)
            .put("use_match_trader_quote", false)
            .put("include_match_trader_timeframes", false).toString()
        val json = JSONObject(request("/pre-trade/context", token, "POST", body))
        val semantics = json.optJSONObject("market_semantics")
        val semanticEvidence = semantics?.optJSONObject("evidence")
        val evidenceAvailable = if (json.has("market_evidence_available") && !json.isNull("market_evidence_available"))
            json.optBoolean("market_evidence_available")
        else semanticEvidence?.text("status") == "available" && semanticEvidence.optBoolean("confirmed")
        return PreTradeContext(json.text("symbol"), json.optBoolean("can_enter"),
            json.text("setup_quality"), json.text("plain_english_read"),
            json.text("confirmation"), json.text("invalidation"),
            json.optJSONArray("warnings")?.strings() ?: emptyList(),
            json.optDoubleOrNull("entry_grade")?.toInt(),
            evidenceAvailable, json.text("setup_bias"),
            json.text("trade_timing"), json.text("scenario"), json.text("next_expected_event"),
            json.optJSONArray("reasons")?.strings() ?: emptyList(),
            json.optJSONArray("actions")?.strings() ?: emptyList(), json.text("price_source"),
            json.text("direction_signal"), semantics?.text("entry_side"),
            semanticEvidence?.text("confirmation_through"), semantics?.optBoolean("should_avoid", false) == true,
            semanticEvidence?.text("status") == "available" && semanticEvidence.optBoolean("confirmed"),
            json.optDoubleOrNull("support_level"), json.optDoubleOrNull("resistance_level"),
            json.optDoubleOrNull("target_1"), json.optDoubleOrNull("breakout_above"), json.optDoubleOrNull("breakdown_below"))
    }

    suspend fun tradeOpportunity(token: String, symbol: String): TradeOpportunity {
        val body = JSONObject().put("symbol", symbol).toString()
        val json = JSONObject(request("/trade-opportunities/analyze", token, "POST", body))
            .optJSONObject("opportunity") ?: throw IllegalStateException("Opportunity unavailable")
        return TradeOpportunity(json.text("symbol"), json.text("bias"), json.text("setup_quality"),
            json.text("decision"), json.text("alert_text"),
            json.optJSONArray("data_needed")?.strings() ?: emptyList(),
            json.optJSONObject("entry_window")?.text("type"),
            json.optJSONObject("entry_window")?.optDoubleOrNull("low"),
            json.optJSONObject("entry_window")?.optDoubleOrNull("high"),
            json.optJSONObject("entry_window")?.optDoubleOrNull("trigger"),
            json.optJSONArray("waiting_for")?.strings() ?: emptyList(),
            json.optJSONObject("signal_presentation")?.text("trade_readiness"),
            json.optJSONObject("signal_presentation")?.text("current_pressure"),
            json.optJSONObject("signal_presentation")?.text("thesis_condition"),
            json.optJSONObject("signal_presentation")?.text("evidence_confirmation"),
            json.optJSONObject("signal_presentation")?.text("quote_provider"),
            json.optJSONObject("signal_presentation")?.text("quote_observed_at"),
            json.optJSONObject("risk")?.let { risk ->
                risk.optInt("risk_score").takeIf { risk.has("risk_score") &&
                    risk.optJSONObject("score_availability")?.optBoolean("risk_score", true) != false } },
            json.optJSONObject("accuracy_context")?.let { accuracy ->
                accuracy.optInt("confidence").takeIf { accuracy.has("confidence") &&
                    accuracy.optJSONObject("score_availability")?.optBoolean("confidence", true) != false } },
            json.optJSONObject("timing")?.text("wait_urgency"), json.optBoolean("runner_potential"),
            json.optJSONArray("passed_gates")?.strings() ?: emptyList(),
            json.optJSONArray("failed_gates")?.strings() ?: emptyList(),
            json.optJSONArray("decision_reasons")?.strings() ?: emptyList(),
            json.optJSONObject("signal_presentation")?.optBoolean("authoritative_direction", false) == true)
    }

    suspend fun createManualTrade(token: String, symbol: String, direction: String,
                                  entryPrice: Double, quantity: Double,
                                  stopLoss: Double?, takeProfit: Double?, notes: String,
                                  account: BrokerAccount? = null): Boolean {
        val body = JSONObject().put("symbol", symbol).put("direction", direction)
            .put("entry_price", entryPrice).put("quantity", quantity)
            .put("platform", account?.broker ?: "manual")
        account?.let {
            body.put("canonical_account_id", it.id)
            body.put("broker_account_name", it.displayName ?: it.name)
        }
        if (stopLoss != null) body.put("stop_loss", stopLoss)
        if (takeProfit != null) body.put("take_profit", takeProfit)
        if (notes.isNotBlank()) body.put("notes", notes.take(1000))
        return JSONObject(request("/trades", token, "POST", body.toString())).text("id") != null
    }

    suspend fun tradeAlert(token: String, trade: OpenTrade): TradeAlert {
        val entry = trade.entryPrice ?: throw IllegalStateException("Entry evidence unavailable")
        val body = JSONObject().put("trade_id", trade.id).put("symbol", trade.symbol)
            .put("direction", trade.direction).put("entry_price", entry)
            .put("execution_availability", "unknown")
        trade.externalPositionId?.let { body.put("position_id", it) }
        trade.canonicalAccountId?.let { body.put("account_id", it) }
        trade.quantity?.let { body.put("quantity", it) }
        trade.stopLoss?.let { body.put("stop_loss", it) }
        trade.takeProfit?.let { body.put("take_profit", it) }
        if (trade.brokerConfirmed && trade.freshness.equals("fresh", true))
            trade.currentPrice?.let { body.put("current_broker_price", it) }
        val json = JSONObject(request("/trade-alerts/", token, "POST", body.toString()))
        return TradeAlert(json.text("symbol"), json.text("title"), json.text("message"),
            json.text("severity"), json.text("decision"),
            json.optJSONArray("warnings")?.strings() ?: emptyList(),
            json.text("price_source"), json.text("alert_type"),
            json.optJSONArray("reasons")?.strings() ?: emptyList(),
            json.optJSONArray("actions")?.strings() ?: emptyList(),
            json.optBoolean("needs_user_response"), json.optJSONArray("response_options")?.strings() ?: emptyList(),
            json.optBoolean("flash_alert"), json.optInt("confidence").takeIf { json.has("confidence") && json.optBoolean("confidence_available", true) },
            json.text("market_phase"), json.text("trade_state"), json.text("plain_english_read"),
            json.text("scenario"), json.text("next_expected_event"), json.text("profit_protection_state"),
            json.optDoubleOrNull("profit_giveback_percent"), json.text("session_context"))
    }

    suspend fun quote(token: String, symbol: String): MarketQuote {
        val json = JSONObject(get("/quotes/${Uri.encode(symbol)}?freshness=normal", token))
        return MarketQuote(
            json.optString("display_symbol", symbol), json.text("instrument_name"),
            json.optDoubleOrNull("price"), json.optDoubleOrNull("percent_change"),
            json.text("currency"), json.text("provider"), json.text("freshness"),
            json.text("last_updated"), json.text("market_data_status"),
        )
    }

    suspend fun candles(token: String, symbol: String, timeframe: String): List<MarketCandle> {
        require(timeframe in setOf("1m", "5m", "15m", "30m", "1h", "4h"))
        val rows = JSONArray(get("/market/candles/${Uri.encode(symbol)}?timeframe=$timeframe", token))
        return (0 until rows.length()).mapNotNull { index ->
            val item = rows.optJSONObject(index) ?: return@mapNotNull null
            val close = item.optDoubleOrNull("close") ?: return@mapNotNull null
            MarketCandle(item.text("timestamp"), close, item.optDoubleOrNull("open"),
                item.optDoubleOrNull("high"), item.optDoubleOrNull("low"),
                item.text("provider"), item.text("data_status"), item.text("effective_timeframe"),
                item.optDoubleOrNull("volume"), item.text("volume_kind"), item.text("session_id"), item.text("finality"))
        }.takeLast(80)
    }
}

private fun JSONObject.optDoubleOrNull(key: String): Double? =
    if (isNull(key) || !has(key)) null else optDouble(key).takeIf { it.isFinite() }
private fun JSONArray.strings(): List<String> = (0 until length()).mapNotNull { optString(it).takeIf(String::isNotBlank) }

private fun JSONObject.text(key: String): String? =
    if (isNull(key)) null else optString(key).takeIf { it.isNotBlank() && it != "null" }

internal data class Customer(val userId: String?, val email: String?, val plan: String, val isGold: Boolean,
    val isBanned: Boolean, val isAdmin: Boolean, val isSecret: Boolean)
internal data class TradeStats(val closed: Int, val winning: Int, val winRate: Double?, val netPnl: Double?,
    val realizedPnl: Double?, val currency: String?, val comparable: Boolean, val unconfirmed: Int,
    val grossPnl: Double?, val costs: Double?, val avgWin: Double?, val avgLoss: Double?)
internal data class TradingCalendar(val activityDays: Int?, val days: List<TradingDay>,
    val greenDays: Int?, val redDays: Int?, val flatDays: Int?, val totalPnl: Double?,
    val averageDailyPnl: Double?, val winRate: Double?, val currency: String?,
    val comparable: Boolean, val totalTrades: Int?, val unconfirmedPnlCount: Int?)
internal data class TradingDay(val date: String, val summary: String?, val tone: String?, val netPnl: Double?, val currency: String?,
    val trades: Int, val wins: Int, val losses: Int, val unconfirmed: Int, val comparable: Boolean)
internal data class TradingCalendarDayDetail(val date: String, val summary: String?, val trades: Int?,
    val pnl: Double?, val currency: String?, val comparable: Boolean, val winRate: Double?,
    val recordedTrades: List<CalendarTrade>, val brokerFillCount: Int)
internal data class CalendarTrade(val symbol: String, val direction: String?, val realizedPnl: Double?,
    val currency: String?, val status: String?)
internal data class Account(val broker: String, val nativeId: String, val name: String?, val equity: Double?,
    val group: String, val stale: Boolean, val connected: Boolean, val riskTone: String,
    val availableFunds: Double?, val buyingPower: Double?)
internal data class Portfolio(val equity: Double?, val cash: Double?, val dailyPnl: Double?,
    val summary: String, val accounts: List<Account>, val tone: String,
    val warnings: List<String>, val actions: List<String>)
internal data class Watchlist(val id: String, val title: String, val symbols: List<String>)
internal data class BrokerAccount(val id: String, val broker: String, val name: String, val status: String,
    val dataState: String, val canonicalId: String?, val equity: Double?, val accountType: String?,
    val accountStatus: String?, val dailyDrawdownLimit: Double?, val dailyDrawdownRemaining: Double?,
    val lastSync: String?, val currency: String?, val accountId: String? = null,
    val displayName: String? = null, val providerAccountName: String? = null, val isActive: Boolean = true,
    val participation: String? = null, val sourceMode: String? = null, val accountMode: String? = null,
    val ownershipType: String? = null, val fundingType: String? = null, val stale: Boolean = false,
    val lastManualUpdate: String? = null, val connectionId: String? = null, val positionsCount: Int? = null,
    val connectionMode: String? = null, val balance: Double? = null, val cash: Double? = null, val snapshotValue: Double? = null, val pendingOrders: Int? = null,
    val reportedEquity: Double? = null, val buyingPower: Double? = null,
    val owner: String? = null, val number: String? = null, val snapshotAt: String? = null,
    val limits: Limits? = null, val workspace: String? = null, val verifiedKey: String? = null)
internal data class OpenTrade(val id: String, val symbol: String, val direction: String, val quantity: Double?,
    val account: String?, val unrealizedPnl: Double?, val freshness: String?,
    val markedAt: String?, val brokerConfirmed: Boolean, val currency: String?, val provider: String,
    val connectionId: String?, val canonicalAccountId: String?, val accountGroupKey: String?,
    val brokerAccountId: String?, val activitySubtype: String?, val activeEligible: Boolean, val openState: String?,
    val sourceMode: String?, val entrySource: String?, val externalPositionId: String?, val providerPair: String?,
    val entryPrice: Double?, val currentPrice: Double?, val stopLoss: Double?, val takeProfit: Double?, val availableQuantity: Double? = null)
internal data class TradeAlert(val symbol: String?, val title: String?, val message: String?, val severity: String?,
    val decision: String?, val warnings: List<String>, val priceSource: String?, val alertType: String?,
    val reasons: List<String>, val actions: List<String>, val needsUserResponse: Boolean,
    val responseOptions: List<String>, val flashAlert: Boolean, val confidence: Int?, val marketPhase: String?,
    val tradeState: String?, val plainEnglish: String?, val scenario: String?, val nextExpectedEvent: String?,
    val protectionState: String?, val givebackPercent: Double?, val sessionContext: String?)
internal data class AdminSummary(val users: Int?, val goldUsers: Int?, val openTrades: Int?, val closedTrades: Int?)
internal data class AutoTraderSnapshot(val generatedAt: String?, val mode: String?, val blocker: String?,
    val tradingEnabled: Boolean, val riskStatus: String?, val recovery: String?)
internal data class ScreenerSnapshot(val availability: String, val status: String, val evaluatedAt: String?,
    val candidates: List<ScreenerCandidate>, val expiresAt: String?, val universeCount: Int?,
    val observedCount: Int?, val rankedCount: Int?, val scannedCount: Int?, val unavailableCount: Int?)
internal data class ScreenerCandidate(val symbol: String, val name: String?, val qualification: String?,
    val state: String?, val score: Double?, val freshness: String?, val assetClass: String?,
    val direction: String?, val rank: Int?, val reasons: List<String>, val provider: String?,
    val providerSymbol: String?, val canonicalId: String?, val observedAt: String?, val candleObservedAt: String?,
    val currency: String? = null, val observedPrice: Double? = null, val whyThis: String? = null,
    val whyNow: String? = null, val confirmation: String? = null, val invalidation: String? = null,
    val timingRisk: String? = null)
internal data class PreTradeContext(val symbol: String?, val canEnter: Boolean, val setupQuality: String?,
    val plainEnglish: String?, val confirmation: String?, val invalidation: String?, val warnings: List<String>,
    val entryGrade: Int?, val evidenceAvailable: Boolean, val setupBias: String?, val tradeTiming: String?,
    val scenario: String?, val nextExpectedEvent: String?, val reasons: List<String>,
    val actions: List<String>, val priceSource: String?, val directionSignal: String?, val entrySide: String?,
    val confirmationThrough: String?, val shouldAvoid: Boolean, val closedEvidenceConfirmed: Boolean,
    val supportLevel: Double? = null, val resistanceLevel: Double? = null, val target1: Double? = null,
    val breakoutAbove: Double? = null, val breakdownBelow: Double? = null)
internal data class TradeOpportunity(val symbol: String?, val bias: String?, val setupQuality: String?,
    val decision: String?, val alertText: String?, val dataNeeded: List<String>,
    val entryType: String?, val entryLow: Double?, val entryHigh: Double?, val entryTrigger: Double?,
    val waitingFor: List<String>, val readiness: String?, val pressure: String?, val thesisCondition: String?,
    val confirmation: String?, val quoteProvider: String?, val quoteObservedAt: String?,
    val riskScore: Int? = null, val confidence: Int? = null, val timing: String? = null, val runnerPotential: Boolean = false,
    val passedGates: List<String> = emptyList(), val failedGates: List<String> = emptyList(), val reasoning: List<String> = emptyList(),
    val authoritativeDirection: Boolean = false)
internal data class MarketQuote(val symbol: String, val name: String?, val price: Double?,
    val percentChange: Double?, val currency: String?, val provider: String?,
    val freshness: String?, val providerTime: String?, val dataStatus: String?, val receivedAt: Long = System.currentTimeMillis())
internal data class MarketCandle(val timestamp: String?, val close: Double,
    val open: Double? = null, val high: Double? = null, val low: Double? = null,
    val provider: String? = null, val dataStatus: String? = null, val effectiveTimeframe: String? = null,
    val volume: Double? = null, val volumeKind: String? = null, val sessionId: String? = null,
    val finality: String? = null)
