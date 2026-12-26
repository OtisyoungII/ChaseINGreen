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
// The Kraken adapter emits naive_utc_now() for captured_at. This rule is specific to that field.
internal fun krakenCapture(value: String): java.time.Instant =
    instantOf(value) ?: java.time.LocalDateTime.parse(value).toInstant(java.time.ZoneOffset.UTC)

internal fun retryDelayMs(value: String?, now: java.time.Instant = java.time.Instant.now()): Long {
    val raw = value?.trim() ?: return 0L
    val seconds = raw.toLongOrNull()
    if (seconds != null) return seconds.coerceIn(0, Long.MAX_VALUE / 2000) * 1000
    return runCatching {
        val deadline = java.time.ZonedDateTime.parse(raw, java.time.format.DateTimeFormatter.RFC_1123_DATE_TIME)
        java.time.Duration.between(now, deadline.toInstant()).toMillis().coerceAtLeast(0L)
    }.getOrDefault(0L)
}

internal fun aquaPath(sync: Boolean) = if (sync) "/match-trader/accounts/sync" else "/match-trader/positions"

internal class ApiStatus(val code: Int, val retryMs: Long = 0L) : IllegalStateException("ChaseINGreen API returned HTTP $code")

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

internal fun ownerToken(token: String, owner: String): Boolean = tokenAudienceMatches(token) && runCatching {
    JSONObject(String(Base64.decode(token.split('.')[1], Base64.URL_SAFE or Base64.NO_WRAP))).getString("sub") == owner
}.getOrDefault(false)

/** Owner-scoped AWS requests. Redirects are disabled for bearer-authenticated traffic. */
internal class ChaseApi {
    private suspend fun request(path: String, accessToken: String, method: String, body: String? = null): String = withContext(Dispatchers.IO) {
        require(path.startsWith("/") && !path.startsWith("//"))
        val connection = URL(BuildConfig.API_BASE + path).openConnection() as HttpURLConnection
        val operation = if (!BuildConfig.DEBUG) null else when (path.substringBefore('?')) {
            "/me" -> "profile"
            "/me/google-play-subscription/context" -> "play_context"
            "/me/google-play-subscription/sync" -> "play_sync"
            "/broker-accounts" -> "account_roster"
            "/match-trader/readonly/intakes" -> "aqua_connections"
            "/crypto-brokers/kraken/connections" -> "kraken_connections"
            "/crypto-brokers/robinhood/connections" -> "robinhood_connections"
            "/ibkr/enrollment/connections" -> "ibkr_connections"
            "/match-trader/positions" -> "aqua_snapshot"
            "/match-trader/accounts/sync" -> "aqua_sync"
            "/match-trader/instruments" -> "aqua_instruments"
            "/crypto-brokers/kraken/sync" -> "kraken_snapshot"
            "/trading-calendar" -> "calendar"
            else -> if (path.startsWith("/trading-calendar/day/")) "calendar_day" else null
        }
        val started = elapsed()
        var status = 0
        try {
            connection.instanceFollowRedirects = false
            connection.useCaches = false
            connection.requestMethod = method
            connection.connectTimeout = 10_000
            connection.readTimeout = when {
                path.startsWith("/match-trader/readonly/intakes/") -> 90_000
                path.startsWith("$DISCOVER_MARKET/movements?") -> 10_000
                path.startsWith("/opportunity-screener") -> 45_000
                else -> 25_000
            }
            connection.setRequestProperty("Authorization", "Bearer $accessToken")
            connection.setRequestProperty("Accept", "application/json")
            if (path == "/pre-trade/context" || path == "/trade-opportunities/analyze")
                connection.setRequestProperty("X-CIG-Market-Evidence", "2")
            if (body != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.bufferedWriter().use { it.write(body) }
            }
            status = connection.responseCode
            if (BuildConfig.DISCOVER_ACCEPTANCE) {
                val op = when (path.substringBefore('?')) {
                    DISCOVER_MARKET -> "market"
                    "$DISCOVER_MARKET/account" -> "selected"
                    else -> null
                }
                if (op != null) android.util.Log.i("CigDiscoverQA", "${java.time.Instant.now()} $op status=$status")
            }
            if (BuildConfig.DEBUG && operation == "aqua_snapshot" && connection.date > 0)
                android.util.Log.d("CigPerf", "response_date_lead " + (connection.date - System.currentTimeMillis()) + "ms")
            when (status) {
                in 200..299 -> connection.inputStream.bufferedReader().use { it.readText() }
                401 -> throw Unauthorized()
                403 -> throw AccessDenied()
                else -> throw ApiStatus(status, retryDelayMs(connection.getHeaderField("Retry-After")))
            }
        } finally {
            connection.disconnect()
            if (operation != null) metric("aws_${operation}_$status", started)
        }
    }

    private suspend fun get(path: String, accessToken: String) = request(path, accessToken, "GET")

    suspend fun me(token: String): Customer {
        val json = JSONObject(get("/me", token))
        val subject = json.text("user_id") ?: throw Unauthorized()
        val claims = JSONObject(String(Base64.decode(token.split('.')[1], Base64.URL_SAFE or Base64.NO_WRAP)))
        if (subject.isBlank() || claims.optString("sub") != subject || !tokenAudienceMatches(token)) throw Unauthorized()
        return Customer(subject, json.text("email"), json.optString("plan", "free"),
            json.opt("is_gold") == true, json.opt("is_banned") != false, json.opt("is_admin") == true,
            json.opt("is_secret") == true)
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
        val zone = java.time.ZoneId.systemDefault().id
        val query = buildList {
            add("timezone=${Uri.encode(zone)}")
            start?.let { add("start_date=$it") }
            end?.let { add("end_date=$it") }
            accountKey?.let { add("account_key=${Uri.encode(it)}") }
        }.joinToString("&")
        val json = JSONObject(get("/trading-calendar?$query", token))
        val scope = json.getJSONObject("scope")
        require(json.get("success") == true && scope.text("account_key") == accountKey &&
            scope.text("timezone") == zone && scope.text("start_date") == start && scope.text("end_date") == end)
        val rows = json.getJSONArray("days")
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
        require(json.get("success") == true && (day == null || day.text("trade_date") == date))
        val trades = json.getJSONArray("trades")
        val fills = json.getJSONArray("broker_executions")
        val page = json.getJSONObject("pagination")
        require(!page.getBoolean("has_more") && page.getInt("total") == trades.length())
        return TradingCalendarDayDetail(date, day?.text("summary"), day?.optInt("total_trades"),
            day?.optDoubleOrNull("total_pnl"), day?.text("currency"),
            day?.optBoolean("monetary_totals_comparable", false) ?: false,
            day?.optDoubleOrNull("win_rate"),
            List(trades.length()) { index ->
                val item = trades.getJSONObject(index)
                val closed = item.opt("is_open") == false && item.opt("exit_price_confirmed") == true
                CalendarTrade(item.getString("symbol"), item.text("direction"),
                    if (closed) item.decimalText("realized_pnl") else null, item.text("currency"),
                    item.opt("broker_confirmed") == true, item.decimalText("fees_paid"))
            }, List(fills.length()) { index ->
                val fill = fills.getJSONObject(index)
                require(fill.text("provenance") == "broker_execution" &&
                    (accountKey == null || fill.text("canonical_account_id") == accountKey))
                CalendarFill(fill.getString("symbol"), fill.getString("side"), fill.getString("executed_at"),
                    fill.decimalText("quantity"), fill.decimalText("price"), fill.text("currency"),
                    fill.decimalText("commission"), fill.decimalText("fees"))
            })
    }

    suspend fun playAccountId(token: String): String =
        JSONObject(request("/me/google-play-subscription/context", token, "GET"))
            .getString("obfuscated_account_id")

    suspend fun syncPlayPurchase(token: String, purchaseToken: String): PlayVerification {
        require(purchaseToken.isNotBlank())
        val body = JSONObject().put("purchase_token", purchaseToken).toString()
        val result = JSONObject(request("/me/google-play-subscription/sync", token, "POST", body))
        val subscription = result.getJSONObject("subscription")
        return PlayVerification(result.get("success") == true, result.get("is_gold") == true,
            subscription.get("is_active") == true, subscription.getString("status"))
    }

    suspend fun deleteAccount(token: String): Boolean =
        JSONObject(request("/me", token, "DELETE")).optBoolean("account_deleted", false)

    suspend fun connectionStatus(token: String, room: RoomBroker): BrokerInventory {
        val response = JSONObject(get(room.inventoryPath, token))
        if (room == RoomBroker.KRAKEN) require(response.getBoolean("success"))
        val items = response.getJSONArray(if (room == RoomBroker.AQUA) "intakes" else "connections")
        val binding = if (room == RoomBroker.ROBINHOOD)
            response.text("onboarding_owner")?.takeIf(::validPlayBinding) else null
        val retries = mutableMapOf<Int, String>()
        val records = List(items.length()) { index ->
            val item = items.getJSONObject(index)
            if (room == RoomBroker.AQUA && item.opt("credential_retained") == true &&
                item.optString("state") in setOf("RECEIVED", "PROVIDER_UNAVAILABLE", "UNKNOWN_FAILURE",
                    "PERSISTENCE_FAILED", "RECOVERY_REQUIRED", "PROVIDER_AUTH_FAILED", "PERMISSION_FAILED")) {
                item.getString("intake_id").takeIf(::validId)?.let { retries[index] = it }
            }
            when (room) {
                RoomBroker.AQUA -> "••••" + item.getString("intake_id").takeLast(6) + " · " + item.getString("state")
                RoomBroker.KRAKEN -> safeAccountLabel(item.getString("connection_name")) + " · " +
                    (item.text("ownership_type") ?: "Unknown ownership") + " · " + item.getString("status")
                RoomBroker.IBKR -> safeAccountLabel(item.getString("label")) +
                    if (item.getBoolean("active")) " · Active" else " · Inactive"
                RoomBroker.ROBINHOOD -> safeAccountLabel(item.getString("name")) + " · " + item.getString("status")
            }
        }
        return BrokerInventory(records, binding, retries, true)
    }

    suspend fun connectBroker(token: String, room: RoomBroker, body: JSONObject, allowed: () -> Boolean): String {
        require(allowed())
        return when (room) {
            RoomBroker.AQUA -> {
                val id = java.util.UUID.fromString(body.getString("intake_id"))
                if (body.opt("retry") == true) {
                    val saved = JSONObject(request("/match-trader/readonly/intakes/$id/validate?retry=true", token, "POST"))
                    require(java.util.UUID.fromString(saved.getString("intake_id")) == id)
                    return "Aqua verification · " + saved.getString("state")
                }
                var receipt = JSONObject(request("/match-trader/readonly/connect", token, "POST", body.toString()))
                require(java.util.UUID.fromString(receipt.getString("intake_id")) == id)
                if (receipt.getString("state") == "RECEIVED" && receipt.getBoolean("credential_retained")) {
                    require(allowed())
                    receipt = JSONObject(request("/match-trader/readonly/intakes/$id/validate", token, "POST"))
                    require(java.util.UUID.fromString(receipt.getString("intake_id")) == id)
                }
                "Aqua verification · " + receipt.getString("state")
            }
            RoomBroker.KRAKEN -> {
                val receipt = JSONObject(request(room.inventoryPath, token, "POST", body.toString()))
                val connection = receipt.getJSONObject("connection")
                require(receipt.getBoolean("success") && connection.getString("connection_id").isNotBlank() &&
                    connection.getString("ownership_type") == body.getString("ownership_type"))
                "Kraken · " + connection.getString("status")
            }
            RoomBroker.ROBINHOOD -> {
                val result = JSONObject(request(room.inventoryPath, token, "POST", body.toString()))
                require(validId(result.getString("id")) && result.get("execution_authorized") == false)
                "Robinhood key saved · " + result.getString("status")
            }
            RoomBroker.IBKR -> error("Dedicated enrollment required")
        }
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

    suspend fun syncKraken(token: String, row: BrokerAccount, subject: String): KrakenReceipt {
        val claims = JSONObject(String(Base64.decode(token.split(".")[1], Base64.URL_SAFE or Base64.NO_WRAP)))
        require(tokenAudienceMatches(token) && claims.getString("sub") == subject && row.krakenEligible(subject))
        val payload = JSONObject().put("connection_id", row.connectionId)
        val result = JSONObject(request("/crypto-brokers/kraken/sync", token, "POST", payload.toString()))
        val binding = result.getJSONObject("connection")
        val summary = result.getJSONObject("account_summary")
        val truth = result.getJSONObject("broker_truth")
        val status = result.getString("sync_status")
        val captured = krakenCapture(summary.getString("captured_at"))
        val now = java.time.Instant.now()
        require(result.get("success") == true && binding.getString("provider") == "kraken" &&
            binding.get("is_active") == true && binding.getString("connection_id") == row.connectionId &&
            binding.getString("ownership_type") == row.accountType && truth.getString("ownership_type") == row.accountType &&
            truth.getString("source") == "broker_confirmed" && truth.get("complete") == true &&
            truth.get("fresh") == true && truth.getString("sync_status") == status &&
            status in setOf("SUCCESS_CURRENT", "HISTORY_INCOMPLETE") &&
            java.time.Instant.parse(truth.getString("observed_at")) == captured &&
            captured <= now && now < captured.plusSeconds(900))
        return KrakenReceipt(captured, status == "SUCCESS_CURRENT", summary.get("valuation_complete") == true)
    }

    private fun aquaIdentity(token: String, row: BrokerAccount, subject: String): JSONObject {
        val claims = JSONObject(String(Base64.decode(token.split(".")[1], Base64.URL_SAFE or Base64.NO_WRAP)))
        require(tokenAudienceMatches(token) && claims.getString("sub") == subject && row.aquaEligible(subject))
        return JSONObject().put("broker", "Aqua Funding").put("account_id", row.number)
            .put("canonical_account_id", row.id).put("connection_id", row.connectionId)
    }

    suspend fun aquaInstruments(token: String, row: BrokerAccount, subject: String): AquaCatalog {
        val body = aquaIdentity(token, row, subject)
        val data = JSONObject(request("/match-trader/instruments", token, "POST", body.toString()))
        with(data) {
            require(get("success") == true && get("execution_authorized") == false &&
                getString("provider") == "match_trader" && getString("broker") == "aqua_funded" &&
                getString("account_id") == row.number && getString("canonical_account_id").equals(row.id, true) &&
                getString("connection_id").equals(row.connectionId, true))
            val rows = getJSONArray("instruments")
            require(getInt("count") == rows.length())
            val names = List(rows.length()) { rows.getJSONObject(it).get("symbol") as String }
            require(names.none { it.isBlank() } && names.toSet().size == names.size)
            return AquaCatalog(row.key(), subject, java.time.Instant.parse(getString("observed_at")), names)
        }
    }

    suspend fun readAqua(token: String, row: BrokerAccount, subject: String, sync: Boolean, internalAccess: Boolean, selected: () -> Boolean): AquaSnapshot {
        val body = aquaIdentity(token, row, subject)
            .put("symbols", JSONArray()).put("include_empty_accounts", false)
        if (!internalAccess) {
            require(sync)
            val list = JSONObject(get(RoomBroker.AQUA.inventoryPath, token)).getJSONArray("intakes")
            val path = row.ownedSyncPath(subject, List(list.length()) {
                val item = list.getJSONObject(it)
                IntakeBinding(item.getString("state"), item.text("native_account_id"),
                    item.text("canonical_account_id"), item.text("connection_id"), item.opt("trade_authorized") == false)
            })
            require(selected())
            return decodeAqua(JSONObject(request(path, token, "POST")), row, subject)
        }
        return decodeAqua(JSONObject(request(aquaPath(sync), token, "POST", body.toString())), row, subject)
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

    suspend fun brokerAccounts(token: String, includeInactive: Boolean = false): List<BrokerAccount> = withContext(Dispatchers.Default) {
        val array = JSONArray(get("/broker-accounts?include_inactive=$includeInactive", token))
        (0 until array.length()).map { index ->
            val item = array.getJSONObject(index)
            val state = item.optJSONObject("broker_current_state")
            val sync = state?.text("snapshot_received_at") ?: item.text("last_successful_sync")
            val current = freshBrokerSnapshot(sync, state?.optDoubleOrNull("snapshot_max_age_seconds"),
                state?.optBoolean("snapshot_fresh") == true, item.optBoolean("stale"))
            val capacity = state?.optJSONObject("account_capacity")?.takeIf {
                val stamp = instantOf(state.text("snapshot_received_at"))
                current && stamp != null && state.limits()?.current(stamp, item.text("currency"), java.time.Instant.now()) == true
            }
            // A retained zero cannot establish flat exposure on an incomplete snapshot.
            val count = verifiedHoldingCount(state?.optDoubleOrNull("current_holding_count"),
                current && state?.text("snapshot_received_at") != null,
                state?.optBoolean("membership_complete") == true)
            BrokerAccount(item.optString("id"), item.optString("broker", "Broker"),
                item.text("account_name") ?: item.text("account_number") ?: "Account",
                item.text("connection_status") ?: "Unknown",
                item.text("data_state") ?: "Unknown", item.text("canonical_account_id"),
                capacity?.optDoubleOrNull("equity") ?: item.optDoubleOrNull("equity"),
                item.text("account_type") ?: item.text("broker_account_type"),
                item.text("account_status"), item.optDoubleOrNull("daily_drawdown_limit"),
                item.optDoubleOrNull("daily_drawdown_remaining"), sync,
                item.text("currency"), item.text("account_id"), item.text("display_name"),
                item.text("provider_account_name"), item.optBoolean("is_active", false),
                item.text("participation_state"), item.text("source_mode"), item.text("account_mode"),
                item.text("ownership_type"), item.text("funding_type"), item.optBoolean("stale") || (state != null && !current),
                item.text("last_manual_update_at"), item.text("broker_connection_id"),
                count, item.text("connection_mode"),
                capacity?.optDoubleOrNull("balance") ?: item.optDoubleOrNull("balance"),
                item.optDoubleOrNull("cash_balance"), state?.optDoubleOrNull("current_account_value")?.takeIf { current },
                state?.optDoubleOrNull("pending_orders_count")?.takeIf {
                    current && state.optBoolean("pending_orders_complete") && it >= 0 && it % 1 == 0.0
                }?.toInt(), item.optDoubleOrNull("broker_reported_equity")?.takeIf { current },
                item.optDoubleOrNull("buying_power"), item.text("user_id"), item.text("account_number"),
                state?.text("snapshot_received_at"), state?.limits(), item.text("workspace_state"),
                item.text("verified_identity_key"), state?.optDoubleOrNull("snapshot_max_age_seconds"),
                state?.optBoolean("snapshot_fresh") == true)
        }
    }

    suspend fun openTrades(token: String): List<OpenTrade> = withContext(Dispatchers.Default) {
        val rows = JSONArray(get("/trades/open", token))
        (0 until rows.length()).mapNotNull { index ->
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

    suspend fun movements(token: String, provider: String, selected: Boolean) = withContext(Dispatchers.Default) {
        require(provider in movementProviders)
        val foreground = if (provider in foregroundProviders && selected) "&selected=true" else ""
        val raw = get("$DISCOVER_MARKET/movements?provider=$provider$foreground", token)
        decodeMovements(JSONObject(raw), provider, java.time.Instant.now())
    }

    suspend fun scan(token: String): DiscoverBatch = withContext(Dispatchers.Default) {
        val start = android.os.SystemClock.elapsedRealtime()
        val body = get("$DISCOVER_MARKET?venues=true", token)
        val duration = android.os.SystemClock.elapsedRealtime() - start
        val raw = JSONObject(body)
        val arrived = java.time.Instant.now()
        val checked = raw.optJSONObject("venue_cache")?.opt("checked_at") as? Number
        val leadMs = checked?.let { kotlin.math.ceil((it.toDouble() - arrived.seconds()) * 1000).toLong() }
        // A server check can slightly lead the handset. Suspend only this read until the
        // check is in the past. Never relax the observation cutoff or shift an expiry.
        kotlinx.coroutines.delay(receiptWaitMs(checked, arrived.seconds()))
        val now = java.time.Instant.now()
        val batch = decodeMarket(raw, now, arrived)
        if (BuildConfig.DISCOVER_ACCEPTANCE) {
            val cache = raw.optJSONObject("venue_cache")
            val source = cache?.optString("source")?.takeIf { it in setOf("cache","request","unavailable","cached","retained","memory","snapshot") } ?: "other"
            val count = cache?.opt("count") as? Number
            val evaluated = (cache?.opt("evaluated_at") as? Number)?.toDouble()
            val delta = if (checked != null && evaluated != null) ((checked.toDouble() - evaluated) * 1000).toLong() else null
            val venues = raw.optJSONArray("venue_observations")
            val ages = (0 until minOf(16, venues?.length() ?: 0)).mapNotNull { i ->
                (venues?.optJSONObject(i)?.opt("observed") as? Number)?.let { ((now.seconds() - it.toDouble()) * 1000).toLong() }
            }
            val age = runCatching { java.time.Duration.between(java.time.Instant.parse(raw.getString("evaluated_at")), now).toMillis() }.getOrNull()
            android.util.Log.i("CigDiscoverQA", "requestMs=$duration checkedMinusEvaluationMs=$delta ageMs=$age tradeMinMs=${ages.minOrNull()} tradeMaxMs=${ages.maxOrNull()}")
            android.util.Log.i("CigDiscoverQA", "$now source=$source count=$count checkLeadMs=$leadMs expires=${batch.expires} accepted=${batch.rows.size} current=${batch.rows.count { it.current(now) }} kraken=${batch.rows.count { it.provider == "kraken" }}")
        }
        batch
    }

    suspend fun instruments(token: String, catalog: VenueSummary, offset: Int, previous: InstrumentPage?) =
        withContext(Dispatchers.Default) {
            require(catalog.current(java.time.Instant.now().seconds()))
            decodePage(JSONObject(get(catalog.path(offset), token)), catalog, offset, previous, java.time.Instant.now().seconds())
        }

    suspend fun syncRobinhood(token: String, binding: DiscoverBinding) = withContext(Dispatchers.IO) {
        require(ownerToken(token, binding.owner) &&
            binding.key.broker == "robinhood" && validId(binding.key.connection))
        val path = "/crypto-brokers/robinhood/connections/" + binding.key.connection
        val data = JSONObject(request("$path/refresh", token, "POST", "{}"))
        require(data.getJSONObject("connection").get("id") == binding.key.connection)
        val accounts = data.getJSONArray("accounts")
        val row = (0 until accounts.length()).map { accounts.getJSONObject(it) }.single {
            val identity = it.getJSONObject("snapshot").getJSONObject("account").getJSONObject("identity")
            identity.opt("owner") == binding.owner && identity.opt("broker") == "robinhood" &&
                identity.opt("connection_id") == binding.key.connection && identity.opt("canonical_account_id") == binding.key.id
        }
        val snapshot = row.getJSONObject("snapshot")
        val account = snapshot.getJSONObject("account")
        val stamp = java.time.Instant.parse(account.getString("received_at"))
        val age = java.time.Duration.between(stamp, java.time.Instant.now()).toMillis()
        if (BuildConfig.DISCOVER_ACCEPTANCE) {
            val stage = data.optJSONObject("diagnostics")?.optString("stage")?.takeIf {
                it in setOf("CREDENTIAL_LOAD","PROVIDER_READ","NORMALIZATION","PERSISTENCE","COMPLETE")
            } ?: "unknown"
            val health = row.optJSONObject("endpoint_health")
            val codes = listOf("authentication","accounts","products","quotes","holdings","orders").joinToString(" ") { field ->
                val status = health?.opt(field)
                val values = if (status is JSONObject) status.keys().asSequence().map { status.opt(it) }.toSet() else setOf(status)
                field + "=" + values.map { if (it in setOf("HEALTHY","NOT_CHECKED","RATE_LIMITED","NORMALIZATION_FAILURE","UNAVAILABLE","AUTHENTICATION_FAILED","PERMISSION_DENIED")) it else "unknown" }.distinct().joinToString(",")
            }
            val positions = snapshot.opt("positions_complete") as? Boolean
            val orders = snapshot.opt("orders_complete") as? Boolean
            val fresh = account.opt("freshness") == "FRESH"
            android.util.Log.i("CigDiscoverQA", "${java.time.Instant.now()} sync=true ageMs=$age fresh=$fresh positionsComplete=$positions ordersComplete=$orders stage=$stage $codes")
        }
        kotlinx.coroutines.delay(receiptWaitMs(stamp.seconds(), java.time.Instant.now().seconds()))
        require(account.opt("freshness") == "FRESH" && snapshot.opt("positions_complete") == true &&
            java.time.Duration.between(stamp, java.time.Instant.now()).seconds in 0L..59L)
        stamp
    }

    suspend fun discoverAccount(token: String, binding: DiscoverBinding) = withContext(Dispatchers.Default) {
        require(ownerToken(token, binding.owner))
        val raw = JSONObject(get(binding.path, token))
        val arrival = java.time.Instant.now().seconds()
        val matched = raw.opt("account_id") == binding.key.id && raw.opt("connection_id") == binding.key.connection &&
            raw.opt("provider") == binding.key.broker
        if (BuildConfig.DISCOVER_ACCEPTANCE) {
            val available = raw.opt("available") as? Boolean
            val reason = if (raw.opt("reason") == "stale_or_incomplete") "stale_or_incomplete" else "unspecified"
            val now = java.time.Instant.now()
            val receiptAge = (raw.opt("received_at") as? Number)?.let { ((now.seconds() - it.toDouble()) * 1000).toLong() }
            // Active 14 IBKR derives its account deadline from snapshot_observed_at + 60 s.
            val observedAge = if (matched && binding.key.broker == "ibkr")
                (raw.opt("expires") as? Number)?.let { ((now.seconds() - it.toDouble() + 60) * 1000).toLong() } else null
            android.util.Log.i("CigDiscoverQA", "$now matched=$matched available=$available reason=$reason receiptAgeMs=$receiptAge ibkrObservedAgeMs=$observedAge")
        }
        if (matched && raw.opt("available") == true) {
            kotlinx.coroutines.delay(receiptWaitMs(raw.opt("received_at") as? Number, arrival))
        }
        decodeAccount(raw, binding, java.time.Instant.now().seconds(), arrival)
    }

    internal fun decodeMarket(batch: JSONObject, now: java.time.Instant, arrived: java.time.Instant = now): DiscoverBatch {
        if (batch.isNull("expires_at") || batch.isNull("evaluated_at")) return decodeVenues(batch, emptyList(), now, arrived)
        val expiry = java.time.Instant.parse(batch.getString("expires_at"))
        val rows = if (batch.has("candidates")) batch.getJSONArray("candidates") else JSONArray()
        require(rows.length() <= 256)
        val broad = (0 until rows.length()).mapNotNull { index ->
            runCatching {
                val row = rows.getJSONObject(index)
                val i = row.getJSONObject("instrument")
                val o = row.getJSONObject("observation")
                val m = row.getJSONObject("market")
                val symbol = i.getString("symbol")
                val price = o.price("price")
                val bias = row.optJSONObject("insight")?.text("direction") ?: when {
                    (m.optDoubleOrNull("momentum_pct") ?: 0.0) > 0 -> "LONG"
                    (m.optDoubleOrNull("momentum_pct") ?: 0.0) < 0 -> "SHORT"
                    else -> "NEUTRAL"
                }
                val provider = i.getString("provider")
                val identity = i.getString("canonical_id")
                val native = i.text("provider_symbol")
                val product = i.text("instrument_type")
                require(row.get("execution_authority") == false && i.text("currency") == "USD" &&
                    symbol.isNotBlank() && price.isFinite() && price > 0 && when (provider) {
                        "yahoo" -> identity == "yahoo:$symbol"
                        "kraken", "ibkr", "robinhood", "crypto_com", "coinbase" -> !native.isNullOrBlank() && !product.isNullOrBlank() &&
                            identity.startsWith("$provider:") && identity.length > provider.length + 1
                        else -> false
                    })
                ScanRow(symbol, price, java.time.Instant.parse(o.getString("observed_at")),
                    minOf(expiry, m.text("stale_at")?.let(java.time.Instant::parse) ?: java.time.Instant.EPOCH),
                    row.text("freshness") == "fresh", o.getString("delivery"), m.text("phase"),
                    m.optInt("signal_rank").takeIf { it > 0 }, m.optDoubleOrNull("signal_at"),
                    m.optDoubleOrNull("signal_until"), m.optDoubleOrNull("rvol"), m.optDoubleOrNull("momentum_pct"),
                    i.text("venue"), java.time.Instant.parse(batch.getString("evaluated_at")), expiry,
                    m.optDoubleOrNull("volume"), m.optDoubleOrNull("session_volume"), m.text("source"),
                    o.text("session") == "PRE", provider, o.text("session"), identity, product, i.text("asset_class"), bias,
                    o.text("retrieved_at")?.let(java.time.Instant::parse), native = native ?: symbol)
            }.getOrNull()
        }
        return decodeVenues(batch, broad, now, arrived)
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
            val price = o.price("price")
            val latest = last.price("price")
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
            .put("pdt_sensitive", false).put("prop_firm", row.isFunded())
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
            generation?.text("evaluated_at"), discoveryIndices(rows.length()).mapNotNull { index ->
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
                    item.optJSONObject("thesis")?.text("timing_risk"),
                    item.optJSONObject("discovery")?.text("delivery"),
                    item.optJSONObject("discovery")?.optDoubleOrNull("provider_delay_minutes"),
                    item.optJSONObject("discovery")?.optBoolean("reference_only", false) == true,
                    item.optJSONObject("observation")?.text("session"), instrument.text("instrument_type"))
            }, generation?.text("expires_at"), generation?.optInt("universe_count"),
            generation?.optInt("observed_count"), generation?.optInt("ranked_count"),
            generation?.optInt("scanned_count"), generation?.optInt("unavailable_count"), rows.length())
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

private fun JSONObject.decimalText(key: String) =
    text(key)?.toBigDecimalOrNull()?.toString()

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
    val recordedTrades: List<CalendarTrade>, val fills: List<CalendarFill>)
internal data class CalendarTrade(val symbol: String, val direction: String?, val realizedPnl: String?,
    val currency: String?, val confirmed: Boolean, val fees: String?)
internal data class CalendarFill(val symbol: String, val side: String, val executedAt: String,
    val quantity: String?, val price: String?, val currency: String?, val commission: String?, val fees: String?)
internal fun reportedAmount(value: String?, currency: String?) =
    if (value == null || currency.isNullOrBlank()) "Unavailable" else "$value $currency"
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
    val limits: Limits? = null, val workspace: String? = null, val verifiedKey: String? = null,
    val maxAgeSeconds: Double? = null, val snapshotFresh: Boolean = false)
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
    val observedCount: Int?, val rankedCount: Int?, val scannedCount: Int?, val unavailableCount: Int?,
    val returnedCount: Int = candidates.size)
internal data class ScreenerCandidate(val symbol: String, val name: String?, val qualification: String?,
    val state: String?, val score: Double?, val freshness: String?, val assetClass: String?,
    val direction: String?, val rank: Int?, val reasons: List<String>, val provider: String?,
    val providerSymbol: String?, val canonicalId: String?, val observedAt: String?, val candleObservedAt: String?,
    val currency: String? = null, val observedPrice: Double? = null, val whyThis: String? = null,
    val whyNow: String? = null, val confirmation: String? = null, val invalidation: String? = null,
    val timingRisk: String? = null, val delivery: String? = null,
    val delayMinutes: Double? = null, val referenceOnly: Boolean = false, val session: String? = null, val product: String? = null)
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
