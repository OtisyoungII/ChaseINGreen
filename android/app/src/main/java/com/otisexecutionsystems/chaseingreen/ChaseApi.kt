package com.otisexecutionsystems.chaseingreen

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import android.util.Base64
import java.net.HttpURLConnection
import java.net.URL

internal class Unauthorized : Exception()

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

/** Existing customer API only. This prototype makes no broker or execution mutation. */
internal class ChaseApi {
    private suspend fun request(path: String, accessToken: String, method: String, body: String? = null): String = withContext(Dispatchers.IO) {
        require(path.startsWith("/") && !path.startsWith("//"))
        val connection = URL(BuildConfig.API_BASE + path).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = method
            connection.connectTimeout = 10_000
            connection.readTimeout = 15_000
            connection.setRequestProperty("Authorization", "Bearer $accessToken")
            connection.setRequestProperty("Accept", "application/json")
            if (body != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.bufferedWriter().use { it.write(body) }
            }
            when (connection.responseCode) {
                200 -> connection.inputStream.bufferedReader().use { it.readText() }
                401, 403 -> throw Unauthorized()
                else -> throw IllegalStateException("ChaseINGreen API returned HTTP ${connection.responseCode}")
            }
        } finally { connection.disconnect() }
    }

    private suspend fun get(path: String, accessToken: String): String = withContext(Dispatchers.IO) {
        require(path.startsWith("/") && !path.startsWith("//"))
        val connection = URL(BuildConfig.API_BASE + path).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = "GET"
            connection.connectTimeout = 10_000
            connection.readTimeout = 15_000
            connection.setRequestProperty("Authorization", "Bearer $accessToken")
            connection.setRequestProperty("Accept", "application/json")
            when (connection.responseCode) {
                200 -> connection.inputStream.bufferedReader().use { it.readText() }
                401, 403 -> throw Unauthorized()
                else -> throw IllegalStateException("ChaseINGreen API returned HTTP ${connection.responseCode}")
            }
        } finally {
            connection.disconnect()
        }
    }

    suspend fun me(token: String): Customer {
        val json = JSONObject(get("/me", token))
        return Customer(json.text("user_id"), json.text("email"), json.optString("plan", "free"),
            json.optBoolean("is_gold"), json.optBoolean("is_banned"))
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
        return Portfolio(json.optDouble("total_equity", 0.0), json.optDouble("total_cash", 0.0),
            json.optDouble("total_daily_pnl", 0.0), json.optString("summary", ""),
            (0 until accounts.length()).map { index ->
                val item = accounts.getJSONObject(index)
                Account(item.optString("broker", "Broker"), item.optString("account_id", ""),
                    item.text("account_name"), item.optDouble("equity", 0.0),
                    item.optString("account_group", ""))
            })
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

    suspend fun brokerAccounts(token: String): List<BrokerAccount> {
        val array = JSONArray(get("/broker-accounts?include_inactive=false", token))
        return (0 until array.length()).map { index ->
            val item = array.getJSONObject(index)
            BrokerAccount(item.optString("id"), item.optString("broker", "Broker"),
                item.text("account_name") ?: item.text("account_number") ?: "Account",
                item.text("connection_status") ?: "Unknown",
                item.text("data_state") ?: "Unknown")
        }
    }
}

private fun JSONObject.text(key: String): String? =
    if (isNull(key)) null else optString(key).takeIf { it.isNotBlank() && it != "null" }

internal data class Customer(val userId: String?, val email: String?, val plan: String, val isGold: Boolean, val isBanned: Boolean)
internal data class Account(val broker: String, val nativeId: String, val name: String?, val equity: Double, val group: String)
internal data class Portfolio(val equity: Double, val cash: Double, val dailyPnl: Double, val summary: String, val accounts: List<Account>)
internal data class Watchlist(val id: String, val title: String, val symbols: List<String>)
internal data class BrokerAccount(val id: String, val broker: String, val name: String, val status: String, val dataState: String)
