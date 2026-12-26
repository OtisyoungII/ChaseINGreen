package com.otisexecutionsystems.chaseingreen

import android.app.Application
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.Image
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.clickable
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.Alignment
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.sp
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.text.input.ImeAction
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.auth0.android.Auth0
import com.auth0.android.authentication.AuthenticationAPIClient
import com.auth0.android.authentication.AuthenticationException
import com.auth0.android.authentication.storage.SecureCredentialsManager
import com.auth0.android.authentication.storage.SharedPreferencesStorage
import com.auth0.android.provider.WebAuthProvider
import com.android.billingclient.api.ProductDetails
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import kotlinx.coroutines.Dispatchers
import androidx.compose.animation.*
import androidx.compose.animation.core.tween
import androidx.activity.compose.BackHandler
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.repeatOnLifecycle
import android.os.SystemClock
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import androidx.compose.runtime.snapshotFlow
import java.text.NumberFormat
import java.time.ZonedDateTime
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneId
import java.time.Instant
import java.time.format.DateTimeFormatter

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { BrandAssets { ChaseTheme { ChaseScreen(this) } } }
    }
}

internal fun elapsed() = SystemClock.elapsedRealtime()
internal fun metric(label: String, start: Long) {
    if (BuildConfig.DEBUG || (BuildConfig.DISCOVER_ACCEPTANCE && label.startsWith("discover_"))) android.util.Log.d("CigPerf", "$label " + (elapsed() - start) + "ms")
}

private val Gold = Color(0xFFDBA640)
private val SoftGold = Color(0xFFFAD67A)
private val Black = Color(0xFF060609)
private val Surface = Color(0xFF1A1A21)
private val Success = Color(0xFF52DB66)
private val Warning = Color(0xFFFF9E38)

internal enum class ChaseDestination(val title: String, val mark: String) {
    HOME("Trade Home", "⌂"), WATCHLISTS("Full Watchlist", "☆"),
    BATCAVE("Broker Room", "◈"), GOLD("Gold", "♛"),
    ACCOUNT("Account & Settings", "◉"), ADMIN("Admin Panel", "✦"), AUTOMATION("Auto Trader", "◎"),
    RECENT("Recent opportunities", "◷"), DISCOVER("Discover", "⌕"), NEW_TRADE("New Trade", "+"), TRADER_OS("Trader OS", "◈"), ABOUT("About", "ⓘ"),
    CALENDAR("Trading Calendar", "▦")
}

@Composable
internal fun ChaseTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = darkColorScheme(primary = Gold, onPrimary = Black,
        secondary = Gold, background = Black, onBackground = Color.White,
        surface = Surface, onSurface = Color.White), content = content)
}

internal class ChaseModel(application: Application) : AndroidViewModel(application) {
    private val auth = BuildConfig.AUTH_CLIENT.takeIf { it.isNotBlank() }?.let {
        Auth0.getInstance(it, BuildConfig.AUTH_DOMAIN)
    }
    private val credentials = auth?.let {
        SecureCredentialsManager(AuthenticationAPIClient(it), application, SharedPreferencesStorage(application))
    }
    private val api = ChaseApi()
    private var activeAction: Job? = null
    private var actionGeneration = 0
    var customer by mutableStateOf<Customer?>(null)
        private set
    var watchlists by mutableStateOf<List<Watchlist>?>(null)
        private set
    var selectedBroker by mutableStateOf<AccountKey?>(null)
        private set
    var enterAccount: AccountKey? = null
    private var selectionEpoch = 0L
    fun selectBroker(key: AccountKey) {
        if (resolveSelection(accountPages(brokers.orEmpty(), false), key) != null) {
            if (selectedBroker != key) {
                selectionEpoch++
                stopPassiveRead()
            }
            selectedBroker = key
            currentTradeAlert = null
        }
    }
    var brokers by mutableStateOf<List<BrokerAccount>?>(null)
        private set
    var openTrades by mutableStateOf<List<OpenTrade>?>(null)
        private set
    var tradeStats by mutableStateOf<TradeStats?>(null)
        private set
    var tradingCalendar by mutableStateOf<TradingCalendar?>(null)
    var calendarAccountKey by mutableStateOf<String?>(null)
    var calendarAllHistory by mutableStateOf(false)
        private set
    var calendarDay by mutableStateOf<TradingCalendarDayDetail?>(null)
        private set
    var adminSummary by mutableStateOf<AdminSummary?>(null)
        private set
    var autoTraderSnapshot by mutableStateOf<AutoTraderSnapshot?>(null)
        private set
    var marketScan by mutableStateOf<List<ScanRow>?>(null)
        private set
    var screener by mutableStateOf<ScreenerSnapshot?>(null)
        private set
    var preTradeContext by mutableStateOf<PreTradeContext?>(null)
        private set
    var tradeOpportunity by mutableStateOf<TradeOpportunity?>(null)
        private set
    var currentTradeAlert by mutableStateOf<TradeAlert?>(null)
        private set
    var analysisGap by mutableStateOf<String?>(null)
        private set
    var manualTradeStatus by mutableStateOf<String?>(null)
        private set
    var busy by mutableStateOf(false)
        private set
    var message by mutableStateOf<String?>(null)
        private set
    var marketSymbol by mutableStateOf<String?>(null)
        private set
    var marketQuote by mutableStateOf<MarketQuote?>(null)
        private set
    var selectedHomeSymbol by mutableStateOf("TQQQ")
        private set
    var homeQuote by mutableStateOf<MarketQuote?>(null)
        private set
    var homeQuoteError by mutableStateOf<String?>(null)
        private set
    var engineStatus by mutableStateOf("Checking…")
        private set
    var marketCandles by mutableStateOf<List<MarketCandle>?>(null)
    var marketContext by mutableStateOf<PreTradeContext?>(null)
        private set
    var marketTimeframe by mutableStateOf("15m")
        private set
    var marketGap by mutableStateOf<String?>(null)
        private set
    var runtimeEntered by mutableStateOf(false)
        private set
    val authConfigured get() = auth != null
    val hasSession get() = customer != null
    val identityProvider get() = when {
        customer?.userId?.startsWith("google-oauth2|") == true -> "Google"
        customer?.userId?.startsWith("auth0|") == true -> "Auth0 database"
        customer?.userId != null -> "Other Auth0 connection"
        else -> "Unknown"
    }
    private var measuredEntry = 0L
    fun measureHome() {
        if (dashboardStart > 0 && dashboardStart != measuredEntry) {
            measuredEntry = dashboardStart
            metric("home_second_frame", dashboardStart)
        }
    }
    var dashboardStart = 0L
        private set
    private var verifiedAt = 0L
    private var accountsAt = 0L
    private var analysisAt = 0L
    private var dashboardJob: Job? = null
    var dashboardLoading by mutableStateOf(false)
        private set
    private var nextNavigation = 0L
    var discoverOpened = 0L
    fun beginNavigation() { nextNavigation = elapsed(); message = null }
    fun navigationFrame() {
        if (nextNavigation > 0) metric("navigation_frame", nextNavigation)
        nextNavigation = 0L
    }
    fun accountsDue() = !dashboardLoading && reading == null && (brokers == null || elapsed() - accountsAt >= 30_000)
    fun enterRuntime(dashboard: Boolean = true) {
        if (busy) { message = "Finishing the current request. Please try again shortly."; return }
        dashboardStart = if (dashboard) elapsed() else 0L
        runtimeEntered = true
        if (dashboard) startDashboard()
    }
    fun ensureDashboard() {
        if (dashboardStart == 0L && runtimeEntered && !busy) {
            dashboardStart = elapsed()
            startDashboard()
        }
    }
    private fun startDashboard() {
        if (dashboardLoading) return
        dashboardLoading = true
        dashboardJob = viewModelScope.launch {
            try {
                val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
                load(0, token)
            } catch (cancelled: CancellationException) { throw cancelled }
            catch (_: Unauthorized) {
                activeAction?.cancel()
                credentials?.clearCredentials()
                clear()
                message = "Session expired. Sign in again."
            } catch (_: Exception) {
                message = "Dashboard refresh failed. Check your connection and retry."
            } finally {
                dashboardLoading = false
            }
        }
    }

    private val quotesInFlight = mutableMapOf<String, Deferred<MarketQuote?>>()
    private suspend fun sharedQuote(token: String, symbol: String): MarketQuote? {
        // Main dispatcher coordinates concurrent read-only consumers. Never share across sessions.
        val pending = quotesInFlight[symbol] ?: viewModelScope.async {
            optionalRead { api.quote(token, symbol) }
        }.also { request ->
            quotesInFlight[symbol] = request
            request.invokeOnCompletion {
                viewModelScope.launch { if (quotesInFlight[symbol] === request) quotesInFlight.remove(symbol) }
            }
        }
        return pending.await()
    }
    private suspend fun loadAnalysis(token: String, symbol: String) = coroutineScope {
        if (!ChaseAccessPolicy.basicAI(customer)) return@coroutineScope
        analysisGap = null
        preTradeContext = null
        tradeOpportunity = null
        analysisAt = elapsed()
        launch {
            val context = optionalRead { api.preTradeContext(token, symbol) }
            if (selectedHomeSymbol == symbol) {
                preTradeContext = context
                if (context == null) analysisGap = "PreTrade unavailable. Refresh to retry."
            }
        }
        launch {
            val opportunity = optionalRead { api.tradeOpportunity(token, symbol) }
            if (selectedHomeSymbol == symbol) {
                tradeOpportunity = opportunity
                if (opportunity == null) analysisGap = "Opportunity unavailable. Refresh to retry."
            }
        }
    }

    private suspend fun loadQuote(token: String, symbol: String) {
        val result = sharedQuote(token, symbol)
        if (selectedHomeSymbol == symbol) {
            homeQuote = result
            homeQuoteError = if (result == null) "Market quote unavailable." else null
        }
    }

    fun refreshEvidence() = run {
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        val symbol = selectedHomeSymbol
        coroutineScope {
            launch { loadQuote(token, symbol) }
            if (elapsed() - analysisAt >= 180_000) launch { loadAnalysis(token, symbol) }
        }
    }
    fun leaveRuntime() {
        runtimeEntered = false
        closeMarket()
    }

    var storeMessage by mutableStateOf<String?>(null)
        private set
    var storeBusy by mutableStateOf(false)
        private set
    private var storeJob: Job? = null
    private var checkoutOpen = false
    private val storeRecovery by lazy {
        getApplication<Application>().getSharedPreferences("play_recovery", Context.MODE_PRIVATE)
    }
    private fun pendingVerification(value: Boolean) {
        // Persist only a retry hint. Play holds the receipt and AWS owns entitlements.
        storeRecovery.edit().putBoolean("pending", value).apply()
    }

    fun resumeStoreIfNeeded() {
        if (!BuildConfig.PLAY_PURCHASES_ENABLED || customer?.isBanned != false ||
            ChaseAccessPolicy.internal(customer) || !storeRecovery.getBoolean("pending", false)) return
        if (checkoutOpen) {
            checkoutOpen = false
            storeBusy = false
        }
        if (!storeBusy && !busy) checkPurchaseAccess()
    }

    private var gateway: GoldBillingGateway? = null
    private var storeGeneration = 0L
    private var checkedBinding by mutableStateOf<String?>(null)
    private var storeState by mutableStateOf<StoreOutcome?>(null)
    val mayBuy get() = canBuyGold(customer, checkedBinding != null, storeState) && !storeBusy

    fun checkPurchaseAccess() {
        if (!BuildConfig.PLAY_PURCHASES_ENABLED || storeBusy || busy) return
        val owner = customer?.userId ?: return
        checkedBinding = null
        storeState = null
        storeMessage = "Checking subscription access…"
        run {
            try {
                val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
                if (elapsed() - verifiedAt >= 60_000) load(-1, token)
                if (customer?.userId != owner || ChaseAccessPolicy.internal(customer)) {
                    storeMessage = null
                    return@run
                }
                val binding = api.playAccountId(token)
                if (customer?.userId != owner || ChaseAccessPolicy.internal(customer)) return@run
                require(validPlayBinding(binding))
                checkedBinding = binding
                restorePlay()
            } finally {
                if (checkedBinding == null && !ChaseAccessPolicy.internal(customer) && customer?.userId == owner)
                    storeMessage = "Secure purchase setup unavailable. Retry verification before buying."
            }
        }
    }

    fun billing(): GoldBillingGateway? {
        if (!BuildConfig.PLAY_PURCHASES_ENABLED || customer?.isBanned != false ||
            ChaseAccessPolicy.internal(customer)) return null
        gateway?.let { return it }
        val generation = storeGeneration
        return GoldBillingGateway(getApplication(), { result ->
            if (generation == storeGeneration && storeJob?.isActive != true) {
                checkoutOpen = false
                if (result in setOf(StoreOutcome.EMPTY, StoreOutcome.CANCELED)) pendingVerification(false)
                if (result in setOf(StoreOutcome.PENDING, StoreOutcome.OWNED)) pendingVerification(true)
                storeMessage = result.text
                storeState = if (result == StoreOutcome.CANCELED && storeState == StoreOutcome.EMPTY)
                    StoreOutcome.EMPTY else result
                storeBusy = false
            }
        }, { receipt ->
            if (generation == storeGeneration) verifyReceipt(receipt)
        }).also { gateway = it }
    }

    private fun resetStore() {
        storeGeneration++
        checkoutOpen = false
        checkedBinding = null
        storeState = null
        storeJob?.cancel()
        gateway?.close()
        gateway = null
        storeBusy = false
        storeMessage = null
    }
    override fun onCleared() {
        resetStore()
        super.onCleared()
    }

    fun restorePlay() {
        if (storeBusy) return
        val client = billing() ?: return
        storeBusy = true
        storeMessage = "Checking Google Play purchases…"
        try { client.restore() } catch (_: Exception) {
            storeBusy = false
            storeState = StoreOutcome.FAILED
            storeMessage = StoreOutcome.FAILED.text
        }
    }

    private fun verifyReceipt(receipt: PlayReceipt) {
        val owner = customer?.userId ?: return
        if (storeJob?.isActive == true || !BuildConfig.PLAY_PURCHASES_ENABLED) return
        val generation = storeGeneration
        storeBusy = true
        checkoutOpen = false
        pendingVerification(true)
        storeState = StoreOutcome.OWNED
        storeMessage = "Verifying your subscription…"
        storeJob = viewModelScope.launch {
            try {
                val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
                val expected = api.playAccountId(token)
                if (generation != storeGeneration || customer?.userId != owner) return@launch
                if (!matchesPlayAccount(expected, receipt.account)) {
                    pendingVerification(false)
                    storeMessage = StoreOutcome.WRONG_ACCOUNT.text
                    return@launch
                }
                val verification = api.syncPlayPurchase(token, receipt.token)
                val profile = api.me(token)
                if (generation != storeGeneration || customer?.userId != owner) return@launch
                require(profile.userId == owner && !profile.isBanned && !ChaseAccessPolicy.internal(profile))
                applyProfile(profile)
                val delivered = verification.delivered(owner, profile)
                pendingVerification(!delivered)
                storeMessage = when {
                    delivered -> "Google Play subscription verified. Gold is active."
                    verification.status == "identity_mismatch" -> StoreOutcome.WRONG_ACCOUNT.text
                    verification.status == "unauthorized_test_purchase" -> "This account is not enrolled for Google Play testing."
                    verification.active -> "Purchase received. Refresh access to check Gold activation."
                    else -> "Google Play did not confirm an active Gold subscription."
                }
            } catch (cancelled: CancellationException) { throw cancelled }
            catch (error: Exception) {
                if (generation != storeGeneration || customer?.userId != owner) return@launch
                storeMessage = when ((error as? ApiStatus)?.code) {
                    409 -> "Account or subscription status changed. Refresh access, then restore. Do not purchase again."
                    422 -> {
                        pendingVerification(false)
                        "This transaction is not eligible for Gold. Check the subscription in Google Play."
                    }
                    503 -> "Verification is temporarily unavailable. Restore later without purchasing again."
                    else -> "Verification could not finish. Restore your purchase before trying to buy again."
                }
            } finally {
                if (generation == storeGeneration) storeBusy = false
            }
        }
    }

    fun startPlayPurchase(activity: Activity, product: ProductDetails, basePlanId: String) {
        if (busy || !mayBuy) return
        val client = billing() ?: return
        run {
            val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
            val account = api.playAccountId(token)
            if (!mayBuy || !matchesPlayAccount(account, checkedBinding)) {
                checkedBinding = null
                storeMessage = "Account verification changed. Retry verification."
                return@run
            }
            checkoutOpen = true
            pendingVerification(true)
            storeMessage = "Opening Google Play…"
            storeBusy = true
            val result = try { client.launch(activity, product, basePlanId, account) }
                catch (_: Exception) { null }
            if (result?.responseCode != com.android.billingclient.api.BillingClient.BillingResponseCode.OK) {
                storeBusy = false
                checkoutOpen = false
                val failure = storeFailure(result?.responseCode ?: -1)
                pendingVerification(failure == StoreOutcome.OWNED)
                storeMessage = failure.text
                if (failure != StoreOutcome.CANCELED) storeState = failure
            }
        }
    }

    fun deleteAccount() = run {
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        if (api.deleteAccount(token)) {
            credentials?.clearCredentials()
            clear()
            message = "ChaseINGreen account deleted."
        }
    }

    var restoring by mutableStateOf(credentials != null)
        private set
    var canRetrySession by mutableStateOf(false)
        private set
    init { restoreSession() }

    fun restoreSession() {
        val started = elapsed()
        if (credentials != null) run {
            restoring = true
            try {
                if (withContext(Dispatchers.IO) { credentials.hasValidCredentials() }) {
                    canRetrySession = true
                    load(-1, credentials.awaitCredentials().accessToken)
                    metric("session_restore_me", started)
                } else canRetrySession = false
            } finally { restoring = false }
        }
    }

    fun login(context: Context, signup: Boolean = false) {
        val account = auth ?: return
        run {
            val result = WebAuthProvider.login(account)
                .withScheme(BuildConfig.APPLICATION_ID)
                .withAudience(BuildConfig.AUTH_AUDIENCE)
                .withScope("openid profile email offline_access")
                .withParameters(if (signup) mapOf("screen_hint" to "signup", "prompt" to "login") else mapOf("prompt" to "select_account"))
                .await(context)
            if (!tokenAudienceMatches(result.accessToken)) throw Unauthorized()
            val started = elapsed()
            withContext(Dispatchers.IO) { credentials!!.saveCredentials(result) }
            canRetrySession = true
            load(-1, result.accessToken)
            metric("auth_callback_me", started)
        }
    }

    fun logout(context: Context) {
        activeAction?.cancel()
        busy = false
        credentials?.clearCredentials()
        clear()
        val account = auth ?: return
        run {
            WebAuthProvider.logout(account)
                .withScheme(BuildConfig.APPLICATION_ID)
                .withFederated()
                .await(context)
            message = "Logged out. Choose the account to use next."
        }
    }

    fun refresh(tab: Int) = run {
        if (tab == 3 && dashboardLoading) {
            message = "Refreshing accounts…"
            dashboardJob?.join()
            if (brokers != null) message = null
            return@run
        }
        load(tab, credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized())
        if (tab == -1) message = "Access refreshed."
    }
    fun loadAdmin() = run {
        if (customer?.isAdmin != true) throw Unauthorized()
        adminSummary = api.adminSummary(credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized())
    }
    fun loadAutoTrader() = run {
        if (customer?.isAdmin != true) throw Unauthorized()
        autoTraderSnapshot = api.autoTraderSnapshot(credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized())
    }
    suspend fun connectionStatus(room: RoomBroker, owner: String): BrokerInventory {
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        require(customer?.userId == owner && ChaseAccessPolicy.brokerRoom(customer) && ownerToken(token, owner))
        return api.connectionStatus(token, room).also {
            require(customer?.userId == owner && ChaseAccessPolicy.brokerRoom(customer))
        }
    }

    val connectionResults = mutableStateMapOf<RoomBroker, String>()
    fun connectBroker(room: RoomBroker, owner: String, body: org.json.JSONObject) = run {
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        fun allowed() = customer?.userId == owner && ChaseAccessPolicy.brokerRoom(customer) && ownerToken(token, owner)
        require(allowed())
        connectionResults[room] = "Awaiting broker confirmation…"
        try {
            val draft = if (room == RoomBroker.ROBINHOOD) withContext(Dispatchers.IO) {
                val pending = RobinhoodDraft(getApplication(), body.getString("onboarding_owner"))
                body.put("private_key", pending.submissionKey(body.getString("public_key")))
                pending
            } else null
            val result = try { api.connectBroker(token, room, body, ::allowed) }
                finally { body.remove("private_key"); body.remove("api_secret"); body.remove("api_key"); body.remove("token") }
            if (draft != null) withContext(Dispatchers.IO) {
                draft.discard(body.getString("public_key"))
            }
            if (allowed()) {
                connectionResults[room] = result
                loadAccounts(token)
            }
        } catch (cancel: CancellationException) { throw cancel }
        catch (_: Exception) {
            if (allowed()) connectionResults[room] = "Connection unconfirmed. Refresh saved status before retrying."
        }
    }

    fun updateBroker(change: suspend (ChaseApi, String) -> Unit) = run {
        if (reading != null) {
            message = "Wait for the current account refresh to finish."
            return@run
        }
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        if (!tokenAudienceMatches(token) || customer?.isBanned != false) throw Unauthorized()
        change(api, token)
        brokers = api.brokerAccounts(token, includeInactive = true)
        message = "Broker accounts updated."
    }

    val aquaReads = mutableStateMapOf<AccountKey, AquaSnapshot>()
    val aquaMessages = mutableStateMapOf<AccountKey, String>()
    var catalog by mutableStateOf<AquaCatalog?>(null)
        private set
    private val catalogRetry = mutableMapOf<AccountKey, Long>()

    fun syncKraken(row: BrokerAccount) = run {
        val key = row.key()
        val owner = customer?.userId ?: throw Unauthorized()
        val epoch = selectionEpoch
        fun accepts() = epoch == selectionEpoch && selectedBroker == key && customer?.userId == owner &&
            ChaseAccessPolicy.brokerRoom(customer) && resolveSelection(brokers.orEmpty(), key)?.let {
                it.krakenEligible(owner) && it.accountType == row.accountType
            } == true
        if (!accepts() || reading != null) return@run
        val wait = (brokerRetry[key] ?: 0L) - elapsed()
        if (wait > 0) {
            message = "Retry selected connection in " + (wait / 1000 + 1) + " seconds."
            return@run
        }
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        if (!accepts()) return@run
        val start = elapsed()
        val receipt = try {
            withContext(Dispatchers.IO) { api.syncKraken(token, row, owner) }
        } catch (ex: ApiStatus) {
            if (!accepts()) return@run
            brokerRetry[key] = elapsed() + maxOf(ex.retryMs, 30_000L)
            if (ex.code == 409) loadAccounts(token)
            throw ex
        }
        if (!accepts()) return@run
        metric("kraken_sync", start)
        tradingCalendar = null
        calendarDay = null
        openTrades = null
        accountsAt = 0
        load(3, token)
        if (epoch != selectionEpoch || selectedBroker != key || customer?.userId != owner) return@run
        val saved = resolveSelection(brokers.orEmpty(), key)
        if (!accepts() || saved?.matchesReceipt(row, receipt.captured) != true) {
            message = "Kraken sync unconfirmed. Refresh the account list to check the saved observation."
            return@run
        }
        message = "Kraken snapshot · " + receipt.captured +
            (if (receipt.historyComplete) "" else " · History incomplete") +
            (if (receipt.valued) "" else " · Valuation incomplete")
    }

    fun instruments(row: BrokerAccount) = run {
        val key = row.key()
        val owner = customer?.userId ?: throw Unauthorized()
        val epoch = selectionEpoch
        fun accepts() = epoch == selectionEpoch && selectedBroker == key && customer?.userId == owner &&
            ChaseAccessPolicy.internal(customer) && resolveSelection(brokers.orEmpty(), key)?.aquaEligible(owner) == true
        if (!accepts() || reading != null || key in recheckBinding) return@run
        if (catalog?.current(row, owner, Instant.now()) == true) return@run
        val wait = maxOf(catalogRetry[key] ?: 0L, brokerRetry[key] ?: 0L) - elapsed()
        if (wait > 0) {
            message = "Retry instruments in " + (wait / 1000 + 1) + " seconds."
            return@run
        }
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        if (!accepts()) return@run
        val start = elapsed()
        try {
            val result = withContext(Dispatchers.IO) { api.aquaInstruments(token, row, owner) }
            if (!accepts()) return@run
            require(result.current(row, owner, Instant.now()))
            catalog = result
            metric("aqua_catalog", start)
        } catch (ex: ApiStatus) {
            if (!accepts()) return@run
            val deadline = elapsed() + maxOf(ex.retryMs, 30_000L)
            catalogRetry[key] = deadline
            if (ex.code == 429) brokerRetry[key] = deadline
            if (ex.code == 409) {
                recheckBinding.add(key)
                accountsAt = 0
                catalog = null
                loadAccounts(token)
            }
            throw ex
        }
    }

    private val brokerRetry = mutableMapOf<AccountKey, Long>()
    private var rosterGeneration = 0L
    private val recheckBinding = mutableSetOf<AccountKey>()
    private val syncRetryAt = mutableMapOf<AccountKey, Long>()
    private val retryAt = mutableMapOf<AccountKey, Long>()
    var reading by mutableStateOf<AccountKey?>(null)
        private set
    private var roomJob: Job? = null
    private var passiveRead = false
    fun stopPassiveRead() {
        val key = reading ?: return
        if (!passiveRead) return
        roomJob?.cancel()
        reading = null
        aquaMessages.remove(key)
    }

    fun readAqua(row: BrokerAccount, explicit: Boolean = false) {
        val key = row.key()
        val owner = customer?.userId ?: return
        if (selectedBroker != key || !ChaseAccessPolicy.brokerRoom(customer) || !row.aquaEligible(owner) ||
            resolveSelection(brokers.orEmpty(), key) == null || reading != null) return
        val internalAccess = ChaseAccessPolicy.internal(customer)
        if (!explicit && !internalAccess) return
        if (busy && explicit) return
        if (key in recheckBinding) {
            if (explicit) refresh(3)
            return
        }
        val epoch = selectionEpoch
        fun stillSelected() = epoch == selectionEpoch && selectedBroker == key && customer?.userId == owner &&
            ChaseAccessPolicy.brokerRoom(customer)
        val wait = maxOf((if (explicit) syncRetryAt else retryAt)[key] ?: 0L, brokerRetry[key] ?: 0L) - elapsed()
        if (wait > 0) {
            if (explicit) aquaMessages[key] = "Next read available in " + (wait / 1000 + 1) + " seconds."
            return
        }
        passiveRead = !explicit
        reading = key
        aquaMessages[key] = if (explicit) "Synchronizing selected account…" else "Reading selected account…"
        roomJob = viewModelScope.launch(start = kotlinx.coroutines.CoroutineStart.LAZY) {
            val start = elapsed()
            var success = false
            var retryMs = 0L
            try {
                val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
                if (!stillSelected() || resolveSelection(brokers.orEmpty(), key)?.aquaEligible(owner) != true) return@launch
                val read = withContext(Dispatchers.IO) { api.readAqua(token, row, owner, explicit, internalAccess) {
                    stillSelected() && internalAccess == ChaseAccessPolicy.internal(customer)
                } }
                if (!stillSelected()) return@launch
                if (explicit) {
                    // A receipt alone does not establish that AWS saved the observation.
                    accountsAt = 0
                    calendarEpoch++
                    tradingCalendar = null
                    calendarDay = null
                    val generation = ++rosterGeneration
                    val refreshed = api.brokerAccounts(token, includeInactive = true)
                    if (!stillSelected()) return@launch
                    if (generation != rosterGeneration) throw AquaReadRejected("account list changed during synchronization")
                    brokers = refreshed
                    accountsAt = elapsed()
                    if (resolveSelection(refreshed, key)?.matchesReceipt(row, read.observed) != true)
                        throw AquaReadRejected("saved observation differs from broker response. Refresh the account list")
                }
                val current = resolveSelection(brokers.orEmpty(), key)
                if (customer?.userId != owner || !ChaseAccessPolicy.brokerRoom(customer)) return@launch
                if (current == null || !read.current(current, owner, Instant.now()))
                    throw AquaReadRejected("account identity or freshness changed")
                aquaReads.keys.toList().forEach { old ->
                    if (aquaReads[old]?.observed?.plusSeconds(120)?.isAfter(Instant.now()) != true) aquaReads.remove(old)
                }
                if (aquaReads.size >= 8) aquaReads.clear()
                aquaReads[key] = read
                aquaMessages[key] = if (explicit) "Account synchronized." else "Live read only. Use Sync to save this observation across devices."
                metric("aqua_verified", start)
                success = true
            } catch (ex: CancellationException) { throw ex }
            catch (ex: Exception) {
                if (!stillSelected()) return@launch
                if (ex is ApiStatus) {
                    retryMs = ex.retryMs
                    if (ex.code == 409 || ex.code == 429) {
                        aquaReads.remove(key)
                        if (catalog?.key == key) catalog = null
                        if (ex.code == 429) brokerRetry[key] = elapsed() + maxOf(120_000L, retryMs)
                        if (ex.code == 409) {
                            recheckBinding.add(key)
                            accountsAt = 0
                            if (!busy) refresh(3)
                        }
                    }
                }
                val reason = when (ex) {
                    is AquaReadRejected -> ex.reason
                    is ApiStatus -> "HTTP " + ex.code
                    is AccessDenied -> "access denied"
                    is Unauthorized -> "session expired"
                    is IllegalArgumentException -> "identity or freshness mismatch"
                    else -> "read unavailable"
                }
                aquaMessages[key] = when {
                    ex is ApiStatus && ex.code == 409 -> "Account binding or refresh conflict. Check account status."
                    ex is ApiStatus && ex.code == 429 -> "Broker rate limit reached. Retained observations are stale."
                    explicit -> "Synchronization unconfirmed · " + reason
                    else -> "Broker read failed · " + reason
                }
            } finally {
                if (customer?.userId == owner && reading == key && roomJob == coroutineContext[Job]) {
                    val next = elapsed() + maxOf(retryMs, if (success) 90_000L else 120_000L)
                    retryAt[key] = next
                    if (explicit || !success) syncRetryAt[key] = next
                    if (!stillSelected()) aquaMessages.remove(key)
                    reading = null
                }
            }
        }
        roomJob?.start()
    }

    private var scans = emptyList<List<ScanRow>>()
    var recentPage by mutableStateOf<ObservationPage?>(null)
        private set
    var cursors by mutableStateOf(emptyList<Int>())
        private set

    fun loadRecent(stack: List<Int> = emptyList()) = run {
        if (!ChaseAccessPolicy.discoveryResearch(customer)) throw AccessDenied()
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        val owner = customer?.userId ?: throw AccessDenied()
        require(ownerToken(token, owner))
        recentPage = null
        if (scans.isEmpty()) optionalRead { api.scan(token).rows }?.takeIf {
            it.isNotEmpty() && customer?.userId == owner && ChaseAccessPolicy.discoveryResearch(customer)
        }?.let { rememberScan(it) }
        if (customer?.userId != owner || !ChaseAccessPolicy.discoveryResearch(customer)) throw AccessDenied()
        val page = try { withContext(Dispatchers.Default) { api.recent(token, stack.lastOrNull()) } }
        catch (error: ApiStatus) {
            if (error.code !in setOf(404, 503) || scans.isEmpty()) throw error
            sessionPage(scans)
        }
        if (owner != customer?.userId || !ChaseAccessPolicy.discoveryResearch(customer)) throw AccessDenied()
        recentPage = page
        cursors = if (page.local) emptyList() else stack
    }

    private fun rememberScan(rows: List<ScanRow>) {
        marketScan = rows
        if (scans.firstOrNull()?.firstOrNull()?.evaluated != rows.firstOrNull()?.evaluated)
            scans = listOf(rows) + scans.take(7)
    }

    fun requestSize(key: AccountKey, symbol: String, side: String, entry: Double, stop: Double,
                    complete: (String) -> Unit) = run {
        if (!ChaseAccessPolicy.chartTools(customer) || selectedBroker != key || marketSymbol != symbol) throw AccessDenied()
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        val result = withContext(Dispatchers.Default) { api.sizing(token, key, symbol, side, entry, stop) }
        if (marketSymbol == symbol && selectedBroker == key) complete(result)
    }

    var discoveryBatch by mutableStateOf<DiscoverBatch?>(null)
        private set
    var discovering by mutableStateOf(false)
        private set
    private var discoveryJob: Job? = null
    var discoveryError by mutableStateOf<String?>(null)
        private set

    val movementCache = mutableStateMapOf<String, List<ScanRow>>()
    val movementLoading = mutableStateMapOf<String, Boolean>()
    val movementRetry = mutableMapOf<String, Long>()
    private var movementScope = Job()
    val unpricedCache = mutableStateMapOf<String, Pair<Instant, List<MovementInstrument>>>()
    var movementTicket by mutableStateOf<MovementInstrument?>(null)

    var visibleBroker: String? = null
        set(value) {
            if (field != value) foregroundRead = false
            field = value
        }
    private var foregroundRead = false

    fun loadMovements(only: String? = null, force: Boolean = false) {
        val owner = customer?.userId ?: return
        if (!ChaseAccessPolicy.discovery(customer)) return
        val due = movementProviders.filter {
            (only == null || only == it) && movementLoading[it] != true &&
                (force || (it == visibleBroker && !foregroundRead) ||
                    elapsed() >= (movementRetry[it] ?: 0L))
        }
        if (due.isEmpty()) return
        val session = movementScope
        due.forEach { movementLoading[it] = true }
        viewModelScope.launch {
            val task = coroutineContext[Job]!!
            val registration = session.invokeOnCompletion { task.cancel() }
            try {
                val token = discoveryToken(owner)
                coroutineScope {
                    // Share one legacy Gold read only if this server lacks the new route.
                    val legacy by lazy {
                        async {
                            try { api.scan(token).rows.groupBy { it.provider } }
                            catch (cancel: CancellationException) { throw cancel }
                            catch (error: Unauthorized) { throw error }
                            catch (error: AccessDenied) { throw error }
                            catch (_: Exception) { emptyMap() }
                        }
                    }
                    due.forEach { source -> launch providerRead@{
                        val start = elapsed()
                        try {
                            val catalog = try {
                                val foreground = source == visibleBroker
                                if (foreground) foregroundRead = true
                                api.movements(token, source, foreground)
                            } catch (error: ApiStatus) {
                                if (BuildConfig.DISCOVER_ACCEPTANCE) android.util.Log.i("CigDiscoverQA",
                                    "provider=$source http=${error.code} requestMs=${elapsed()-start}")
                                if (error.code != 404) throw error
                                MovementCatalog(legacy.await()[source]?.takeIf { it.isNotEmpty() } ?: throw error)
                            }
                            if (session !== movementScope || customer?.userId != owner ||
                                !ChaseAccessPolicy.discovery(customer)) return@providerRead
                            val now = Instant.now()
                            val rows = catalog.prices
                            unpricedCache[source] = now.plusSeconds(30) to catalog.unpriced
                            movementCache[source] = rows
                            movementRetry[source] = elapsed() + if (rows.isEmpty()) 15000L else 10000L
                            if (BuildConfig.DISCOVER_ACCEPTANCE) android.util.Log.i("CigDiscoverQA",
                                "provider=$source catalog=${rows.size + catalog.unpriced.size} current=${rows.size} " +
                                "changes=${rows.count { it.movement() != null }} requestMs=${elapsed()-start} " +
                                "receiptOnly=${rows.count { it.receiptOnly }} " +
                                "oldestObservationMs=${rows.filterNot { it.receiptOnly }.maxOfOrNull { now.toEpochMilli()-it.observed.toEpochMilli() }}")
                        } catch (cancel: CancellationException) { throw cancel }
                        catch (error: Unauthorized) { throw error }
                        catch (error: Exception) {
                            if (session === movementScope) {
                                if (error is AccessDenied) {
                                    movementCache.remove(source)
                                    unpricedCache.remove(source)
                                }
                                val status = error as? ApiStatus
                                movementRetry[source] = elapsed() + maxOf(status?.retryMs ?: 0L,
                                    if (status?.code in listOf(404,422)) 120000L else 30000L)
                            }
                        } finally {
                            if (session === movementScope) movementLoading.remove(source)
                        }
                    } }
                }
            } catch (cancel: CancellationException) { throw cancel }
            catch (error: Exception) {
                if (session === movementScope) {
                    due.forEach { movementLoading.remove(it) }
                    discoveryDenied(owner, error)
                }
            } finally { registration.dispose() }
        }
    }

    private fun clearDiscovery() {
        foregroundRead = false
        movementScope.cancel()
        movementScope = Job()
        movementTicket = null
        unpricedCache.clear()
        movementCache.clear()
        movementRetry.clear()
        movementLoading.clear()
        if (marketObservation != null || marketListing != null) closeMarket()
        discoveryJob?.cancel()
        discoveryJob = null
        discovering = false
        discoveryError = null
        discoveryBatch = null
        marketScan = null
        screener = null
        scans = emptyList()
        recentPage = null
        cursors = emptyList()
    }

    private suspend fun discoveryToken(owner: String): String {
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        if (!ownerToken(token, owner) || customer?.userId != owner || !ChaseAccessPolicy.discovery(customer))
            throw AccessDenied()
        return token
    }

    fun discoveryDenied(owner: String, error: Exception) {
        if (customer?.userId != owner || (error !is AccessDenied && error !is Unauthorized)) return
        clearDiscovery()
        discoveryError = discoverFailure(error)
        if (!busy) refresh(-1)
    }

    suspend fun discoverPage(owner: String, source: VenueSummary, offset: Int, previous: InstrumentPage?): InstrumentPage {
        val token = discoveryToken(owner)
        val batch = discoveryBatch
        require(source in batch?.catalogs.orEmpty())
        return api.instruments(token, source, offset, previous).also {
            require(batch === discoveryBatch && customer?.userId == owner && ChaseAccessPolicy.discovery(customer))
        }
    }

    fun syncRobinhood(binding: DiscoverBinding) = run {
        val epoch = selectionEpoch
        fun matches() = epoch == selectionEpoch && ChaseAccessPolicy.brokerRoom(customer) &&
            binding.key.broker == "robinhood" && binding.key == selectedBroker &&
            discoverBinding(brokers.orEmpty(), selectedBroker, customer?.userId) == binding
        if (!matches() || reading != null) return@run
        val remaining = (brokerRetry[binding.key] ?: 0L) - elapsed()
        if (remaining > 0L) {
            message = "Retry selected connection in " + (remaining / 1000 + 1) + " seconds."
            return@run
        }
        val token = discoveryToken(binding.owner)
        if (!matches()) return@run
        val stamp = try {
            api.syncRobinhood(token, binding)
        } catch (e: ApiStatus) {
            if (!matches()) return@run
            if (e.code != 429) throw e
            brokerRetry[binding.key] = elapsed() + maxOf(e.retryMs, 60_000L)
            message = "Robinhood refresh is cooling down. Try again in a minute."
            return@run
        }
        if (!matches()) return@run
        brokerRetry[binding.key] = elapsed() + 60_000L
        tradingCalendar = null
        calendarDay = null
        openTrades = null
        accountsAt = 0
        load(3, token)
        if (epoch != selectionEpoch || selectedBroker != binding.key || customer?.userId != binding.owner) return@run
        if (!matches()) {
            message = "Could not confirm the selected account. Refresh accounts."
            return@run
        }
        val saved = try {
            api.discoverAccount(token, binding)
        } catch (_: IncompleteAccountSnapshot) { null }
        if (!matches()) return@run
        message = if (saved != null && saved.current(Instant.now().seconds()) &&
            saved.received >= stamp.seconds() - 0.000001) "Robinhood snapshot · " + epochLabel(saved.received)
            else "Robinhood sync unconfirmed. Refresh the selected account."
    }

    suspend fun readSelected(binding: DiscoverBinding): AccountEvidence {
        val epoch = selectionEpoch
        fun matches() = epoch == selectionEpoch && ChaseAccessPolicy.discovery(customer) &&
            discoverBinding(brokers.orEmpty(), selectedBroker, customer?.userId) == binding
        val token = discoveryToken(binding.owner)
        require(matches())
        return api.discoverAccount(token, binding).also { require(matches()) }
    }

    fun loadScreener(researchOnly: Boolean = false) {
        val owner = customer?.userId ?: return
        if (!ChaseAccessPolicy.discovery(customer) || discovering) return
        val internal = ChaseAccessPolicy.discoveryResearch(customer)
        discoveryError = null
        discovering = true
        screener = null
        discoveryJob = viewModelScope.launch(start = kotlinx.coroutines.CoroutineStart.LAZY) {
            val job = coroutineContext[Job]
            fun active() = job == discoveryJob && customer?.userId == owner && ChaseAccessPolicy.discovery(customer)
            try {
                val token = discoveryToken(owner)
                val started = elapsed()
                coroutineScope {
                    if (internal && researchOnly) launch {
                        val ranked = optionalRead { api.discoverOpportunities(token) }
                        if (active() && ChaseAccessPolicy.discoveryResearch(customer)) screener = ranked
                    }
                    val batch = api.scan(token)
                    if (active()) {
                        discoveryBatch = batch
                        if (internal && ChaseAccessPolicy.discoveryResearch(customer) && batch.rows.isNotEmpty())
                            rememberScan(batch.rows)
                        else marketScan = batch.rows
                        metric("discover_market", started)
                    }
                }
            } catch (cancel: CancellationException) { throw cancel }
            catch (error: Exception) {
                if (active()) {
                    clearDiscovery()
                    discoveryError = discoverFailure(error)
                    if (!busy && (error is AccessDenied || error is Unauthorized)) refresh(-1)
                }
            } finally {
                if (job == discoveryJob) discovering = false
            }
        }
        discoveryJob?.start()
    }

    private suspend fun <T> optionalRead(read: suspend () -> T): T? {
        return try { withContext(Dispatchers.Default) { read() } }
        catch (ex: CancellationException) { throw ex }
        catch (ex: Unauthorized) { throw ex }
        catch (_: Exception) { null }
    }
    private var calendarEpoch = 0L
    fun loadCalendar(month: YearMonth = YearMonth.now(ZoneId.systemDefault())) = run {
        val epoch = ++calendarEpoch
        val scope = calendarAccountKey
        val all = calendarAllHistory
        calendarDay = null
        tradingCalendar = null
        val now = LocalDate.now(ZoneId.systemDefault())
        val end = month.atEndOfMonth().coerceAtMost(now)
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        val result = withContext(Dispatchers.Default) {
            api.tradingCalendar(token, if (all) null else month.atDay(1).toString(),
                if (all) null else end.toString(), scope)
        }
        if (calendarEpoch == epoch && calendarAccountKey == scope) tradingCalendar = result
    }
    fun loadCalendarDay(date: String) = run {
        val scope = calendarAccountKey
        val epoch = calendarEpoch
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        val result = withContext(Dispatchers.Default) { api.tradingCalendarDay(token, date, scope) }
        if (calendarEpoch == epoch && calendarAccountKey == scope) calendarDay = result
    }
    fun setCalendarScope(accountKey: String?, allHistory: Boolean = false,
                         month: YearMonth = YearMonth.now(ZoneId.systemDefault())) {
        calendarEpoch++
        calendarAccountKey = accountKey
        calendarAllHistory = allHistory
        tradingCalendar = null
        calendarDay = null
        val requested = calendarEpoch
        viewModelScope.launch {
            while (busy && calendarEpoch == requested) delay(100)
            if (calendarEpoch == requested) loadCalendar(month)
        }
    }
    fun clearCalendarDay() { calendarDay = null }
    fun analyzeSelectedSymbol() {
        if (!ChaseAccessPolicy.basicAI(customer)) return
        val symbol = selectedHomeSymbol
        preTradeContext = null
        tradeOpportunity = null
        analysisGap = null
        run {
            val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
            loadAnalysis(token, symbol)
        }
    }
    fun scopedTrades(): List<OpenTrade> {
        val key = selectedBroker ?: return openTrades.orEmpty()
        val row = resolveSelection(accountPages(brokers.orEmpty(), false), key) ?: return emptyList()
        return openTrades.orEmpty().filter { matchedBrokerAccount(it, brokers.orEmpty()) == row }
    }
    fun generalMarket() { selectionEpoch++; selectedBroker = null; currentTradeAlert = null }
    fun loadSelectedTradeAlert() {
        if (!ChaseAccessPolicy.paidAlerts(customer)) return
        val symbol = selectedHomeSymbol
        val trade = scopedTrades().firstOrNull { showsPositionSnapshot(it) && it.symbol.equals(symbol, true) &&
            it.brokerConfirmed && it.freshness.equals("fresh", true) && it.entryPrice != null }
        if (trade == null) { analysisGap = "No selected open trade supports an alert."; return }
        currentTradeAlert = null
        run {
            val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
            val result = runCatching { api.tradeAlert(token, trade) }.getOrNull()
            if (selectedHomeSymbol == symbol) {
                currentTradeAlert = result
                if (result == null) analysisGap = "Trade Alert evidence is unavailable."
            }
        }
    }
    fun saveManualTrade(symbol: String, direction: String, entry: Double, quantity: Double,
                        stop: Double?, target: Double?, notes: String, account: BrokerAccount?) = run {
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        if (api.createManualTrade(token, symbol, direction, entry, quantity, stop, target, notes, account)) {
            manualTradeStatus = "Manual trade logged. No broker order was placed."
            openTrades = api.openTrades(token)
        } else manualTradeStatus = "Manual trade could not be confirmed."
    }

    private var chartJob: Job? = null
    var chartLoading by mutableStateOf(false)
        private set

    private fun chartRequest(action: suspend (String) -> Unit) {
        chartJob?.cancel()
        val owner = customer?.userId ?: return
        chartLoading = true
        chartJob = viewModelScope.launch {
            try {
                val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
                if (customer?.userId == owner) action(token)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Unauthorized) {
                marketGap = "Your session expired. Sign in again."
            } catch (_: Exception) {
                marketGap = "Market data could not load. Try again."
            } finally {
                if (coroutineContext[Job]?.isActive == true) chartLoading = false
            }
        }
    }

    var marketListing by mutableStateOf<Pair<VenueSummary, DiscoverInstrument>?>(null)
        private set

    fun openListing(owner: String, source: VenueSummary, listing: DiscoverInstrument) {
        if (customer?.userId != owner || !ChaseAccessPolicy.discovery(customer) ||
            !source.current(Instant.now().seconds()) || source !in discoveryBatch?.catalogs.orEmpty()) return
        closeMarket()
        beginNavigation()
        marketListing = source to listing
        marketSymbol = listing.native
    }

    var marketObservation by mutableStateOf<ScanRow?>(null)
        private set

    fun openObservation(row: ScanRow) {
        if (!ChaseAccessPolicy.discovery(customer) || !row.current(Instant.now()) || row !in marketScan.orEmpty()) return
        // A provider-native instrument must never be passed through a generic commodity or coin alias.
        if (row.provider == "yahoo" && row.identity == "yahoo:" + row.symbol &&
            resolveMarketSymbol(row.symbol) == row.symbol && row.symbol.matches(Regex("[A-Za-z0-9^._=-]{1,24}"))) {
            openMarket(row.symbol)
            return
        }
        closeMarket()
        beginNavigation()
        marketObservation = row
        marketSymbol = row.symbol
    }

    fun openMarket(symbol: String) {
        marketListing = null
        marketObservation = null
        val resolved = resolveMarketSymbol(symbol)
        if (!resolved.matches(Regex("[A-Za-z0-9^._=-]{1,24}"))) return
        if (chartLoading && marketSymbol == resolved) return
        beginNavigation()
        marketSymbol = resolved
        marketQuote = null
        marketCandles = null
        marketContext = null
        marketGap = null
        chartRequest { token ->
            val started = elapsed()
            val frame = marketTimeframe
            coroutineScope {
                launch {
                    val value = sharedQuote(token, resolved)
                    if (marketSymbol == resolved) marketQuote = value
                    if (value != null) metric("instrument_quote", started)
                }
                launch {
                    val bars = optionalRead { api.candles(token, resolved, frame) }
                    if (marketSymbol == resolved && marketTimeframe == frame) marketCandles = bars
                    if (!bars.isNullOrEmpty()) metric("chart_data", started)
                }
            }
            if (marketSymbol == resolved) {
                if (marketQuote == null || marketCandles.isNullOrEmpty()) marketGap = "Quote or chart unavailable for this symbol."
                else if (ChaseAccessPolicy.basicAI(customer)) {
                    val context = if (resolved == selectedHomeSymbol && elapsed() - analysisAt < 180_000)
                        preTradeContext else optionalRead { api.preTradeContext(token, resolved) }
                    if (marketSymbol == resolved) marketContext = context
                }
            }
        }
    }

    fun closeMarket() { marketListing = null; marketObservation = null; chartJob?.cancel(); chartLoading = false; marketSymbol = null; marketQuote = null; marketCandles = null; marketContext = null; marketGap = null }
    fun selectHomeSymbol(symbol: String) {
        val resolved = resolveMarketSymbol(symbol)
        if (resolved == selectedHomeSymbol && (dashboardLoading || busy) && homeQuote == null && homeQuoteError == null) return
        if (!resolved.matches(Regex("[A-Za-z0-9^._=-]{1,24}"))) return
        selectedHomeSymbol = resolved
        homeQuote = null
        homeQuoteError = null
        preTradeContext = null
        tradeOpportunity = null
        currentTradeAlert = null
        analysisGap = null
        manualTradeStatus = null
        val request = ++symbolEpoch
        viewModelScope.launch {
            snapshotFlow { busy }.first { !it }
            if (request != symbolEpoch || selectedHomeSymbol != resolved || !runtimeEntered) return@launch
            run {
                val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
                coroutineScope {
                    launch { loadQuote(token, resolved) }
                    launch { loadAnalysis(token, resolved) }
                }
            }
        }
    }
    private var symbolEpoch = 0L
    fun selectMarketTimeframe(timeframe: String) {
        marketGap = null
        if (timeframe !in setOf("1m", "5m", "15m", "30m", "1h", "4h")) return
        if (marketTimeframe == timeframe && (chartLoading || !marketCandles.isNullOrEmpty())) return
        marketTimeframe = timeframe
        val symbol = marketSymbol ?: return
        marketCandles = null
        if (marketQuote == null) { closeMarket(); openMarket(symbol); return }
        chartRequest { token ->
            val bars = optionalRead { api.candles(token, symbol, timeframe) }
            if (symbol == marketSymbol && marketTimeframe == timeframe) marketCandles = bars
            if (marketCandles.isNullOrEmpty()) marketGap = "No chart evidence for $timeframe."
        }
    }

    private fun applyProfile(synced: Customer) {
        verifiedAt = elapsed()
        if (customer?.userId != synced.userId || !ChaseAccessPolicy.discovery(synced) ||
            ChaseAccessPolicy.discoveryResearch(customer) != ChaseAccessPolicy.discoveryResearch(synced)) clearDiscovery()
        customer = synced
        if (ChaseAccessPolicy.discovery(synced)) loadMovements()
        if (!ChaseAccessPolicy.basicAI(synced)) {
            preTradeContext = null
            tradeOpportunity = null
            marketContext = null
            currentTradeAlert = null
        }
    }

    private suspend fun load(tab: Int, token: String) {
        if (!tokenAudienceMatches(token)) throw Unauthorized()
        // Every tab uses the same Auth0 subject and the existing owner-scoped backend.
        if (customer == null || tab == -1 || elapsed() - verifiedAt > 60_000) {
            val synced = api.me(token)
            if (synced.userId.isNullOrBlank()) throw Unauthorized()
            if (customer != null && customer?.userId != synced.userId) clear()
            applyProfile(synced)
        }
        if (customer?.isBanned == true) throw Unauthorized()
        when (tab) {
            0 -> coroutineScope {
                val started = elapsed()
                val symbol = selectedHomeSymbol
                launch { loadQuote(token, symbol) }
                launch { loadAccounts(token) }
                launch { openTrades = optionalRead { api.openTrades(token) } }
                launch { watchlists = optionalRead { api.watchlists(token) } }
                launch { tradeStats = optionalRead { api.tradeStats(token) } }
                launch { engineStatus = optionalRead { api.health(token) } ?: "Unavailable" }
                launch { loadAnalysis(token, symbol) }
                coroutineContext[Job]?.invokeOnCompletion { if (it == null) metric("dashboard_all", started) }
                Unit
            }
            1 -> watchlists = api.watchlists(token)
            2 -> brokers = api.brokerAccounts(token)
            3 -> coroutineScope {
                launch { loadAccounts(token) }
                launch { openTrades = optionalRead { api.openTrades(token) } }
                Unit
            }
        }
    }

    private suspend fun loadAccounts(token: String) {
        val started = elapsed()
        val generation = ++rosterGeneration
        val rows = optionalRead { api.brokerAccounts(token, includeInactive = true) }
        if (generation != rosterGeneration) return
        brokers = rows
        if (rows != null) recheckBinding.removeAll { key ->
            resolveSelection(rows, key)?.aquaEligible(customer?.userId) == true
        }
        if (brokers != null) {
            accountsAt = elapsed()
            metric("accounts", started)
        } else message = "Broker accounts unavailable. Refresh to retry."
    }

    private fun clear() {
        clearDiscovery()
        resetStore()
        dashboardJob?.cancel()
        dashboardLoading = false
        quotesInFlight.values.toList().forEach { it.cancel() }
        quotesInFlight.clear()
        canRetrySession = false
        manualTradeStatus = null
        symbolEpoch++
        selectionEpoch++
        roomJob?.cancel()
        rosterGeneration++
        recheckBinding.clear()
        connectionResults.clear()
        catalog = null
        brokerRetry.clear()
        catalogRetry.clear()
        syncRetryAt.clear()
        reading = null
        retryAt.clear()
        aquaMessages.clear()
        aquaReads.clear()
        calendarEpoch++
        calendarAllHistory = false
        scans = emptyList()
        recentPage = null
        cursors = emptyList()
        verifiedAt = 0
        accountsAt = 0
        analysisAt = 0
        selectedHomeSymbol = "TQQQ"
        calendarAccountKey = null
        runtimeEntered = false
        customer = null
        watchlists = null
        selectedBroker = null
        enterAccount = null
        brokers = null
        openTrades = null
        tradeStats = null
        tradingCalendar = null
        calendarDay = null
        adminSummary = null
        autoTraderSnapshot = null
        marketScan = null
        screener = null
        preTradeContext = null
        tradeOpportunity = null
        currentTradeAlert = null
        analysisGap = null
        closeMarket()
        homeQuote = null
        homeQuoteError = null
        engineStatus = "Checking…"
    }

    private fun run(action: suspend () -> Unit) {
        if (busy) {
            message = "Another request is finishing. Please try again shortly."
            return
        }
        val generation = ++actionGeneration
        busy = true
        message = null
        activeAction = viewModelScope.launch {
            try { action() }
            catch (cancelled: CancellationException) { throw cancelled }
            catch (_: Unauthorized) {
                credentials?.clearCredentials()
                clear()
                message = "Session expired. Sign in again."
            }
            catch (_: AccessDenied) { message = "This feature is not available for your current access level." }
            catch (e: AuthenticationException) {
                message = if (e.isCanceled) "Sign-in canceled." else "Secure sign-in could not complete. Try again."
            }
            catch (_: java.io.IOException) { message = "Connection interrupted. Check your network and try again." }
            catch (ex: ApiStatus) { message = "Service returned HTTP " + ex.code + ". Try again." }
            catch (_: Exception) { message = "Unable to load this view. Try again." }
            finally {
                if (generation == actionGeneration) {
                    busy = false
                    activeAction = null
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ChaseScreen(context: Context, model: ChaseModel = viewModel()) {
    val discoverState = key(model.customer?.userId) { androidx.compose.runtime.saveable.rememberSaveableStateHolder() }
    var destination by androidx.compose.runtime.saveable.rememberSaveable(model.customer?.userId) { mutableStateOf(ChaseDestination.HOME) }
    var fromEntrance by androidx.compose.runtime.saveable.rememberSaveable(model.customer?.userId) { mutableStateOf(false) }
    var fromSettings by androidx.compose.runtime.saveable.rememberSaveable(model.customer?.userId) { mutableStateOf(false) }
    var calendarFromRoom by remember(model.customer?.userId) { mutableStateOf(false) }
    var tradeSheet by remember(model.customer?.userId) { mutableStateOf(false) }

    fun navigate(to: ChaseDestination) {
        if (to == ChaseDestination.NEW_TRADE) { tradeSheet = true; return }
        calendarFromRoom = destination == ChaseDestination.BATCAVE && to == ChaseDestination.CALENDAR
        fromSettings = destination == ChaseDestination.ACCOUNT && to == ChaseDestination.GOLD
        if (destination != to && to == ChaseDestination.DISCOVER) {
            model.discoverOpened = elapsed()
            model.loadMovements()
        }
        if (destination != to) model.beginNavigation()
        destination = to
        model.closeMarket()
    }
    fun back() {
        when {
            model.marketSymbol != null -> model.closeMarket()
            destination == ChaseDestination.CALENDAR && calendarFromRoom -> {
                model.enterAccount = model.selectedBroker?.takeIf { it.id == model.calendarAccountKey }
                navigate(ChaseDestination.BATCAVE)
            }
            destination == ChaseDestination.GOLD && fromSettings -> navigate(ChaseDestination.ACCOUNT)
            fromEntrance || destination == ChaseDestination.HOME -> {
                fromEntrance = false
                model.leaveRuntime()
                navigate(ChaseDestination.HOME)
            }
            else -> navigate(ChaseDestination.HOME)
        }
    }
    LaunchedEffect(destination, model.runtimeEntered) {
        if (model.runtimeEntered) {
            snapshotFlow { model.busy }.first { !it }
            when (destination) {
                ChaseDestination.HOME -> model.ensureDashboard()
                ChaseDestination.WATCHLISTS -> if (!model.dashboardLoading && model.watchlists == null) model.refresh(1)
                ChaseDestination.BATCAVE -> if (model.accountsDue()) model.refresh(3)
                ChaseDestination.ADMIN -> if (model.adminSummary == null) model.loadAdmin()
                ChaseDestination.AUTOMATION -> if (model.autoTraderSnapshot == null) model.loadAutoTrader()
                ChaseDestination.RECENT -> if (ChaseAccessPolicy.discoveryResearch(model.customer)) model.loadRecent()
                ChaseDestination.DISCOVER -> Unit // Lifecycle-aware customer reads are independent of dashboard initialization.
                ChaseDestination.GOLD -> if (!ChaseAccessPolicy.internal(model.customer)) model.checkPurchaseAccess()
                ChaseDestination.CALENDAR -> Unit // The initiating action supplies scope and month.
                else -> Unit
            }
        }
    }
    val lifecycle = (context as ComponentActivity).lifecycle
    // A pending transaction can finish while Android has suspended or killed the app.
    LaunchedEffect(lifecycle, model.customer?.userId) {
        if (BuildConfig.PLAY_PURCHASES_ENABLED && model.hasSession) {
            lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
                delay(1500)
                snapshotFlow { model.busy }.first { !it }
                model.resumeStoreIfNeeded()
                kotlinx.coroutines.awaitCancellation()
            }
        }
    }
    LaunchedEffect(destination, model.runtimeEntered, model.marketSymbol, model.selectedHomeSymbol) {
        if (model.runtimeEntered && destination == ChaseDestination.HOME && model.marketSymbol == null) {
            lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
                var wait = 60_000L
                while (true) {
                    delay(wait)
                    if (!model.busy && !model.dashboardLoading) model.refreshEvidence()
                    wait = if (model.homeQuote == null) minOf(wait * 2, 300_000L) else 60_000L
                }
            }
        }
    }
    BackHandler(enabled = model.runtimeEntered) { back() }
    if (tradeSheet && model.hasSession && model.runtimeEntered) {
        ModalBottomSheet(onDismissRequest = { tradeSheet = false; model.movementTicket = null }, containerColor = Black) {
            Box(Modifier.padding(horizontal = 16.dp)) { NewTradeEntry(model) }
        }
    }
    Scaffold(bottomBar = {
        if (model.runtimeEntered && model.marketSymbol == null && ChaseAccessPolicy.discovery(model.customer) &&
            destination in listOf(ChaseDestination.HOME, ChaseDestination.DISCOVER)) {
            Box(Modifier.fillMaxWidth().background(Black).navigationBarsPadding().padding(vertical = 6.dp),
                contentAlignment = Alignment.Center) {
                Row(Modifier.clip(RoundedCornerShape(40.dp)).background(Surface)
                    .border(1.dp, Color.White.copy(.18f), RoundedCornerShape(40.dp)).padding(4.dp)) {
                    listOf(ChaseDestination.HOME, ChaseDestination.DISCOVER).forEach { target ->
                        val active = destination == target
                        val tint = if (active) SoftGold else Color.White
                        Column(Modifier.width(126.dp).clip(RoundedCornerShape(30.dp))
                            .background(if (active) Color.White.copy(.12f) else Color.Transparent)
                            .clickable { navigate(target) }.padding(vertical = 5.dp),
                            horizontalAlignment = Alignment.CenterHorizontally) {
                            HomeGlyph(if (target == ChaseDestination.HOME) "chart" else "discover", tint)
                            Text(if (target == ChaseDestination.HOME) "Trade Home" else "Discover",
                                color = tint, fontSize = 11.sp, lineHeight = 14.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                }
            }
        }
    }, topBar = { if (model.hasSession && model.runtimeEntered) TopAppBar(
        title = { Text(model.marketSymbol ?: destination.title, color = SoftGold, fontWeight = FontWeight.Black) },
        navigationIcon = {
            if (model.marketSymbol != null) TextButton(onClick = { model.closeMarket() }) { Text("Back") }
            else if (destination != ChaseDestination.HOME) TextButton(onClick = { back() }) { Text("Back") }
            else TextButton(onClick = { model.leaveRuntime() }) { Text("Exit") }
        },
        actions = {
            if (destination == ChaseDestination.HOME && model.marketSymbol == null) {
                TextButton(onClick = { navigate(ChaseDestination.GOLD) }) { Text("♛", color = SoftGold, fontSize = 24.sp) }
                TextButton(onClick = { navigate(ChaseDestination.ABOUT) }) { Text("ⓘ", color = SoftGold, fontSize = 22.sp) }
                TextButton(onClick = { model.logout(context) }) { Text("Logout", color = SoftGold) }
            }
        }
    ) }) { padding ->
        Column(Modifier.fillMaxSize().padding(padding).background(Brush.linearGradient(listOf(Black, Color(0xFF0E0E13), Color(0xFF1A1306))))) {
            if (model.restoring) {
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp)) {
                        BrandMark("ChaseINGreen", Modifier.size(88.dp))
                        Text("Checking your account…", color = SoftGold)
                        LinearProgressIndicator()
                    }
                }
            } else if (!model.hasSession) {
                LoginScreen(context, model)
            } else if (!model.runtimeEntered) {
                EntranceScreen(context, model, { to -> fromEntrance = true; model.enterRuntime(false); navigate(to) },
                    { fromEntrance = false; navigate(ChaseDestination.HOME); model.enterRuntime() })
            } else {
                Column(Modifier.fillMaxSize().then(if (destination == ChaseDestination.BATCAVE)
                    Modifier else Modifier.padding(horizontal = 14.dp, vertical = 6.dp))) {
                model.message?.let { Text(it, color = SoftGold) }
                Box(Modifier.fillMaxWidth().height(4.dp)) {
                    if (model.busy || model.chartLoading || (model.dashboardLoading && model.marketSymbol == null &&
                        destination in listOf(ChaseDestination.HOME, ChaseDestination.BATCAVE, ChaseDestination.WATCHLISTS)))
                        LinearProgressIndicator(Modifier.fillMaxWidth())
                }
                val screen = model.marketSymbol ?: destination.name
                LaunchedEffect(screen) {
                    val started = elapsed()
                    withFrameNanos { }
                    metric("composed_frame", started)
                    model.navigationFrame()
                }
                key(screen) {
                val entry = remember { androidx.compose.animation.core.Animatable(0f) }
                LaunchedEffect(Unit) { entry.animateTo(1f, tween(180)) }
                Box(Modifier.fillMaxSize().graphicsLayer {
                    alpha = entry.value
                    translationY = (1f - entry.value) * 12.dp.toPx()
                }) {
                if (model.marketSymbol != null) MarketDetail(model) else when (destination) {
                    ChaseDestination.HOME -> TradeHome(model, ::navigate)
                    ChaseDestination.WATCHLISTS -> Watchlists(model)
                    ChaseDestination.BATCAVE -> BatCave(model, ::navigate)
                    ChaseDestination.GOLD -> GoldAccess(context as Activity, model)
                    ChaseDestination.ACCOUNT -> AccountScreen(model, context) { navigate(ChaseDestination.GOLD) }
                    ChaseDestination.ADMIN -> AdminPanel(model, ::navigate)
                    ChaseDestination.AUTOMATION -> AutoTraderMonitor(model)
                    ChaseDestination.RECENT -> RecentObservations(model)
                    ChaseDestination.DISCOVER -> discoverState.SaveableStateProvider("movements") { DiscoverOpportunities(model, ::navigate) }
                    ChaseDestination.NEW_TRADE -> NewTradeEntry(model)
                    ChaseDestination.TRADER_OS -> TraderOS(model, ::navigate)
                    ChaseDestination.ABOUT -> AboutChase()
                    ChaseDestination.CALENDAR -> CalendarScreen(model)
                }
                }
                }
                }
            }

            if (!model.runtimeEntered) model.message?.let { Text(it, color = MaterialTheme.colorScheme.error) }
        }
    }
}

@Composable
private fun LoginScreen(context: Context, model: ChaseModel) {
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(20.dp)
    ) {
        Row(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp))
                .background(Color.White.copy(alpha = 0.07f))
                .border(1.dp, Gold.copy(alpha = 0.25f), RoundedCornerShape(18.dp)).padding(14.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            BrandMark(null, Modifier.size(34.dp).clip(RoundedCornerShape(8.dp)))
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text("Otis Execution Systems", color = SoftGold, fontSize = 14.sp, fontWeight = FontWeight.Black)
                Text("OES Secure Access", color = Color.White.copy(alpha = 0.86f), fontSize = 12.sp)
            }
            Text("♢", color = Gold, fontSize = 22.sp)
        }
        Spacer(Modifier.height(16.dp))
        BrandMark("ChaseINGreen mark",
            Modifier.size(150.dp).clip(RoundedCornerShape(34.dp))
                .border(1.dp, Gold.copy(alpha = 0.65f), RoundedCornerShape(34.dp))
        )
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("ChaseINGreen", color = SoftGold, fontSize = 38.sp, fontWeight = FontWeight.Black, textAlign = TextAlign.Center)
            Text("Trade smarter. Protect profits.", color = Color.White.copy(alpha = 0.86f), fontSize = 16.sp, textAlign = TextAlign.Center)
            Text("Powered by Otis Execution Systems", color = SoftGold, fontSize = 13.sp, fontWeight = FontWeight.Bold)
        }
        Spacer(Modifier.height(20.dp))
        Button(
            onClick = { model.login(context) },
            enabled = model.authConfigured && !model.busy,
            modifier = Modifier.fillMaxWidth().height(62.dp),
            shape = RoundedCornerShape(18.dp)
        ) { Text("OES Secure Login", fontSize = 17.sp, fontWeight = FontWeight.Bold) }
        if (model.busy) LinearProgressIndicator()
        model.message?.let { Text(it, color = Color(0xFFFF8585), textAlign = TextAlign.Center) }
        if (model.canRetrySession && !model.busy) TextButton(onClick = model::restoreSession) { Text("Retry saved sign-in") }
        OutlinedButton(onClick = { model.login(context, signup = true) },
            enabled = model.authConfigured && !model.busy, modifier = Modifier.fillMaxWidth()) {
            Text("Create an account")
        }
        if (!model.authConfigured) Text("Android secure access setup is in progress.", color = SoftGold, textAlign = TextAlign.Center)
        Text("An Otis Execution Systems product.", color = Color.White.copy(alpha = 0.72f), fontSize = 13.sp)
        Text("Cleaner context before every trade decision.", color = Color.White.copy(alpha = 0.58f), fontSize = 13.sp, textAlign = TextAlign.Center)
    }
}

@Composable
private fun EntranceScreen(context: Context, model: ChaseModel,
                           navigate: (ChaseDestination) -> Unit, enter: () -> Unit) {
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(13.dp)) {
        if (model.busy) LinearProgressIndicator(Modifier.fillMaxWidth())
        model.message?.let { Text(it, color = SoftGold) }
        Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp))
            .background(Color.White.copy(alpha = 0.07f))
            .border(1.dp, Gold.copy(alpha = 0.25f), RoundedCornerShape(18.dp)).padding(14.dp),
            verticalAlignment = Alignment.CenterVertically) {
            BrandMark(null, Modifier.size(34.dp))
            Spacer(Modifier.width(10.dp))
            Column { Text("Otis Execution Systems", color = SoftGold, fontWeight = FontWeight.Black)
                Text("OES Secure Access", color = Color.LightGray, fontSize = 12.sp) }
        }
        Spacer(Modifier.height(12.dp))
        BrandMark("ChaseINGreen mark",
            Modifier.size(150.dp).clip(RoundedCornerShape(34.dp)).border(1.dp, Gold, RoundedCornerShape(34.dp)))
        Text("ChaseINGreen", color = SoftGold, fontSize = 36.sp, fontWeight = FontWeight.Black)
        Text("Trade smarter. Protect profits.", color = Color.White.copy(alpha = 0.85f))
        Text("Powered by Otis Execution Systems", color = SoftGold, fontSize = 13.sp)
        Spacer(Modifier.height(10.dp))
        EntranceAction("Enter ChaseINGreen", "Start Trade Home and live market services", Success, enter)
        EntranceAction("Subscriptions", "Manage Premium and Gold access", Gold) { navigate(ChaseDestination.GOLD) }
        EntranceAction("Account & Settings", "Privacy, subscriptions, and account deletion", Gold) { navigate(ChaseDestination.ACCOUNT) }
        EntranceAction("Logout", "Switch account or clear session", Color(0xFFFF8585)) { model.logout(context) }
        Text("Signed in • ${model.customer?.plan ?: "access unknown"}", color = Color.LightGray, fontSize = 12.sp)
    }
}

@Composable
private fun EntranceAction(title: String, subtitle: String, accent: Color, onClick: () -> Unit) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp))
        .background(Color.White.copy(alpha = 0.07f))
        .border(1.dp, accent.copy(alpha = 0.55f), RoundedCornerShape(18.dp))
        .clickable(onClick = onClick).padding(16.dp)) {
        Text(title, color = accent, fontSize = 18.sp, fontWeight = FontWeight.Bold)
        if (subtitle.isNotBlank()) Text(subtitle, color = Color.White.copy(alpha = 0.74f), fontSize = 13.sp)
    }
}

@Composable
private fun HomePrimaryAction(title: String, subtitle: String, gradient: Boolean = false, onClick: () -> Unit) {
    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp))
        .background(if (gradient) Brush.linearGradient(listOf(SoftGold, Gold)) else Brush.linearGradient(listOf(Gold, Gold)))
        .clickable(onClick = onClick).padding(horizontal = 18.dp, vertical = if (gradient) 14.dp else 12.dp),
        horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
        HomeGlyph(if (gradient) "broker" else if (title == "Admin Panel") "shield" else "plus", Black)
        Spacer(Modifier.width(8.dp))
        Text(title, color = Black, fontSize = 18.sp, fontWeight = FontWeight.Bold)
        if (subtitle.isNotBlank()) Text(subtitle, color = Black.copy(alpha = 0.78f), fontSize = 12.sp)
    }
}

private fun money(value: Double): String = NumberFormat.getCurrencyInstance().format(value)
private fun moneyOrUnknown(value: Double?): String = value?.let(::money) ?: "Unavailable"
private val longIdentifier = Regex("[A-Za-z]?[0-9]{5,}")
internal fun safeAccountLabel(value: String): String = longIdentifier.replace(value) { match ->
    "••••${match.value.takeLast(4)}"
}
internal fun resolveMarketSymbol(value: String): String = when (value.trim().uppercase()) {
    "NQ" -> "NQ=F"
    "ES" -> "ES=F"
    "GOLD", "XAUUSD" -> "GC=F"
    "SILVER", "XAGUSD" -> "SI=F"
    "OIL", "WTI" -> "CL=F"
    "BTC", "BTCUSD", "BITCOIN" -> "BTC-USD"
    "ETH", "ETHUSD", "ETHEREUM" -> "ETH-USD"
    else -> value.trim().uppercase()
}

@Composable
private fun ChaseCard(animateSize: Boolean = true, content: @Composable ColumnScope.() -> Unit) {
    Column(
        Modifier.fillMaxWidth().then(if (animateSize) Modifier.animateContentSize(tween(180)) else Modifier).padding(vertical = 5.dp)
            .clip(RoundedCornerShape(22.dp))
            .background(Brush.linearGradient(listOf(Color.White.copy(alpha = 0.13f), Surface, Gold.copy(alpha = 0.08f))))
            .border(1.dp, Gold.copy(alpha = 0.42f), RoundedCornerShape(22.dp))
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp), content = content
    )
}

@Composable
private fun TradeHome(model: ChaseModel, navigate: (ChaseDestination) -> Unit) {
    LaunchedEffect(model.dashboardStart) {
        if (model.dashboardStart > 0) {
            withFrameNanos { }
            withFrameNanos { }
            model.measureHome()
        }
    }
    var ticker by remember { mutableStateOf("") }
    var chosenList by remember { mutableIntStateOf(0) }
    var listMenu by remember { mutableStateOf(false) }
    val presets = listOf("TQQQ", "QQQ", "SPY", "NQ=F", "ES=F", "NVDA", "AAPL", "GC=F", "BTC-USD")
    val selected = model.selectedHomeSymbol
    val currentList = model.watchlists?.getOrNull(chosenList)
    val matchingTrades = remember(model.openTrades, model.brokers, model.selectedBroker, selected) {
        model.scopedTrades().filter { showsPositionSnapshot(it) && it.symbol.equals(selected, true) }
    }
    val groups = remember(model.openTrades) {
        model.openTrades.orEmpty().filter(::showsPositionSnapshot).groupBy(::brokerAccountGroupIdentity).toSortedMap()
    }
    val expandedOpen = remember { mutableStateMapOf<String, Boolean>() }
    val expandedPnl = remember { mutableStateMapOf<String, Boolean>() }
    var showGrouped by remember { mutableStateOf(false) }
    var showPerformance by remember { mutableStateOf(false) }
    val currentTrades = matchingTrades.filter { it.brokerConfirmed && it.freshness.equals("fresh", true) }
    val comparableCurrency = currentTrades.mapNotNull { it.currency }.distinct().singleOrNull()
    val knownPnl = if (resolveSelection(model.brokers.orEmpty(), model.selectedBroker)?.stale == false && currentTrades.size == matchingTrades.size && currentTrades.isNotEmpty() && currentTrades.all { it.unrealizedPnl != null } &&
        currentTrades.all { it.currency == comparableCurrency } && comparableCurrency != null)
        currentTrades.mapNotNull { it.unrealizedPnl } else emptyList()
    val canAnalyze = ChaseAccessPolicy.basicAI(model.customer)
    val canAlert = ChaseAccessPolicy.paidAlerts(model.customer)
    val canBrokerRoom = ChaseAccessPolicy.brokerRoom(model.customer)
    LazyColumn(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(20.dp)) {
        item { BrandHero() }
        item {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Box(Modifier.size(44.dp).background(Surface, RoundedCornerShape(14.dp))
                        .border(1.dp, Gold.copy(.42f), RoundedCornerShape(14.dp)), contentAlignment = Alignment.Center) {
                        HomeGlyph("chart", Gold)
                    }
                    Column {
                        Text("TradeChaser", fontSize = 32.sp, lineHeight = 36.sp, fontWeight = FontWeight.Bold)
                        Text(remember { ZonedDateTime.now().format(DateTimeFormatter.ofPattern("MMM d, yyyy, h:mm a")) },
                            fontSize = 13.sp, color = Color.White.copy(.86f))
                    }
                }
                Text("Engine: " + model.engineStatus, fontSize = 15.sp, color = Color.White.copy(.86f))
                if (model.customer?.isAdmin == true) HomePrimaryAction("Admin Panel", "") { navigate(ChaseDestination.ADMIN) }
                if (canBrokerRoom) {
                    HomePrimaryAction("Accounts · Batcave", "", true) { navigate(ChaseDestination.BATCAVE) }
                    Button(onClick = { navigate(ChaseDestination.NEW_TRADE) }, shape = RoundedCornerShape(12.dp)) {
                        HomeGlyph("plus", Black)
                        Spacer(Modifier.width(6.dp))
                        Text("New Trade", fontWeight = FontWeight.Bold, fontSize = 16.sp)
                    }
                    HomeLink("Trader OS · tools & journal", "sliders") { navigate(ChaseDestination.TRADER_OS) }
                    if (model.customer?.isAdmin == true)
                        HomeLink("Auto Trader · monitoring", "pulse") { navigate(ChaseDestination.AUTOMATION) }
                } else HomePrimaryAction("Quick Log Trade", "") { navigate(ChaseDestination.NEW_TRADE) }
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    ChaseMiniStat("Open Trades", if (model.openTrades == null) "—" else groups.values.sumOf { it.size }.toString(), Modifier.weight(1f))
                    ChaseMiniStat("Watching", selected, Modifier.weight(1f))
                }
            }
        }
        item {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                if (canBrokerRoom) {
                    val active = remember(model.brokers) {
                        filterRoom(model.brokers.orEmpty(), RoomFilter.Active).filter { row ->
                            RoomBroker.entries.count { it.matches(row.broker) } == 1
                        }
                    }
                    if (active.isNotEmpty()) AccountDeck(active, model.selectedBroker, model) { key ->
                        model.selectBroker(key)
                        if (model.selectedBroker == key) {
                            model.enterAccount = key
                            navigate(ChaseDestination.BATCAVE)
                        }
                    } else if (model.brokers == null && (model.dashboardLoading || model.busy))
                        Text("Loading accounts…", color = Color.LightGray)
                    else if (model.brokers == null) TextButton(onClick = { model.refresh(3) }) { Text("Retry loading accounts") }
                }
                if (ChaseAccessPolicy.discoveryResearch(model.customer)) HomeLink("Recent Opportunities", "discover") { navigate(ChaseDestination.RECENT) }
                HomeLink("Live Market", "chart") { model.openMarket(selected) }
            }
        }
        item {
            Text("Search Any Ticker", color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold)
            Row(verticalAlignment = Alignment.CenterVertically) {
                OutlinedTextField(ticker, { ticker = it.take(24).uppercase() }, label = { Text("Symbol or name") },
                    singleLine = true, modifier = Modifier.weight(1f))
                Spacer(Modifier.width(7.dp))
                Button(onClick = { model.selectHomeSymbol(ticker.trim()) },
                    enabled = ticker.trim().matches(Regex("[A-Za-z0-9^._=-]{1,24}"))) { Text("Search") }
            }
        }
        item { EntranceAction("Open Full Watchlist", "", Gold) { navigate(ChaseDestination.WATCHLISTS) } }
        item {
            Text("Watchlist", color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold)
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                presets.forEach { symbol ->
                    OutlinedButton(onClick = { model.selectHomeSymbol(symbol) }) {
                        Text(symbol, color = if (selected == symbol) SoftGold else Color.White)
                    }
                }
            }
        }
        item {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Selected Watchlist", color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold,
                    modifier = Modifier.weight(1f))
                Box {
                    TextButton(onClick = { listMenu = true }) { Text(currentList?.title ?: "Choose") }
                    DropdownMenu(listMenu, onDismissRequest = { listMenu = false }) {
                        model.watchlists.orEmpty().forEachIndexed { index, list ->
                            DropdownMenuItem(text = { Text(list.title) }, onClick = { chosenList = index; listMenu = false })
                        }
                    }
                }
            }
            if (currentList == null || currentList.symbols.isEmpty())
                ChaseCard { Text(when {
                    model.watchlists == null && (model.dashboardLoading || model.busy) -> "Loading watchlists…"
                    model.watchlists == null -> "Watchlists could not load. Open Full Watchlist to retry."
                    else -> "No saved symbols in this watchlist."
                }) }
            else Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                currentList.symbols.forEach { symbol ->
                    OutlinedButton(onClick = { model.selectHomeSymbol(symbol) }) { Text(symbol) }
                }
            }
        }
        item {
            Text("Live Market", color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold)
            Text("General market · indicative quote only", color = Color.LightGray, fontSize = 12.sp)
            ChaseCard {
                val quote = model.homeQuote
                if (quote == null) Text(model.homeQuoteError ?: "Loading $selected market evidence…")
                else {
                    Text(quote.name ?: selected, fontWeight = FontWeight.Bold)
                    Text(quote.price?.let(::money) ?: "Price unavailable", color = SoftGold, fontSize = 27.sp, fontWeight = FontWeight.Black)
                    Text((quote.provider ?: "Source unknown") + " · " +
                        (if (observationFresh(quote)) "Fresh observation" else "Last known · " + (quote.freshness?.takeUnless { it == "fresh" } ?: "refresh needed")), color = Color.LightGray)
                    quote.providerTime?.let { Text("Provider: $it", color = Color.LightGray, fontSize = 12.sp) }
                    Text("Open instrument details and chart ›", Modifier.fillMaxWidth().clickable { model.openMarket(selected) },
                        color = SoftGold, fontWeight = FontWeight.Bold)
                }
            }
        }
        item {
            if (model.selectedBroker != null) TextButton(onClick = model::generalMarket) { Text("Clear account filter") }
            Text("Selected Symbol P/L", color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold)
            ChaseCard {
                Text("Open P/L: ${if (knownPnl.isEmpty()) "Unavailable" else accountMoney(knownPnl.sum(), comparableCurrency)}")
                if (matchingTrades.size != currentTrades.size) Text("Some position marks are stale or unconfirmed.", color = Warning, fontSize = 12.sp)
                Text("Account impact: unavailable without comparable account evidence", color = Color.LightGray, fontSize = 12.sp)
            }
        }
        if (canAnalyze) {
            item {
                Text("Pre-Trade Context", color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold)
                ChaseCard {
                    val context = model.preTradeContext
                    if (context == null) Text(model.analysisGap ?: "Analysis has not been loaded for $selected.")
                    else {
                        if (!context.evidenceAvailable || context.entryGrade == null) {
                            Text("Market evidence unavailable", color = Warning, fontWeight = FontWeight.Bold)
                            Text("A grade, direction and price levels cannot be established from the available data.")
                            context.warnings.take(3).forEach { Text(it, color = Warning) }
                        } else {
                            val action = preTradeAction(context)
                            Text(action, color = if (action.endsWith("ENTRY WATCH")) Success else Warning,
                                fontWeight = FontWeight.Black, fontSize = 22.sp)
                            Text(context.plainEnglish ?: "Additional market context is being evaluated.")
                            Text("Grade ${context.entryGrade} • ${context.setupQuality ?: "quality unknown"}", color = SoftGold)
                            context.setupBias?.let { Text("Direction: $it") }
                            context.tradeTiming?.let { Text("Timing: $it") }
                            context.scenario?.let { Text("Scenario: $it") }
                            context.confirmationThrough?.let { Text("Closed evidence through: $it", color = Color.LightGray, fontSize = 12.sp) }
                            context.nextExpectedEvent?.let { Text("What to watch next: $it") }
                            context.confirmation?.let { Text("What would confirm it: $it") }
                            context.invalidation?.let { Text("What would change this view: $it") }
                            context.reasons.take(4).forEach { Text("• $it") }
                            context.actions.take(4).forEach { Text("• $it") }
                            context.warnings.take(4).forEach { Text("• $it", color = Warning) }
                        }
                        context.priceSource?.let { Text("Source: $it", color = Color.LightGray, fontSize = 12.sp) }
                    }
                    TextButton(onClick = { model.analyzeSelectedSymbol() }, enabled = !model.busy) { Text("Load analysis") }
                    Text("Decision context, not a live execution feed.", color = Color.LightGray, fontSize = 12.sp)
                }
            }
            item {
                Text("Trade Opportunity", color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold)
                ChaseCard {
                    val opportunity = model.tradeOpportunity
                    if (opportunity == null) Text(model.analysisGap ?: "Opportunity analysis has not been loaded for $selected.")
                    else {
                        Text(opportunityReadiness(opportunity), color = SoftGold,
                            fontSize = 22.sp, fontWeight = FontWeight.Black)
                        Text("Structural bias: ${opportunity.bias ?: "unknown"}", color = SoftGold)
                        Text("Current pressure: ${opportunity.pressure ?: "unavailable"}")
                        Text("Thesis condition: ${opportunity.thesisCondition ?: "unavailable"}")
                        Text("Confirmation: ${opportunity.confirmation ?: "unavailable"}")
                        Text("Quality: ${opportunity.setupQuality ?: "unavailable"}")
                        Text("Risk: ${opportunity.riskScore?.let { "$it%" } ?: "Unavailable"} • Confidence: ${opportunity.confidence?.let { "$it%" } ?: "Unavailable"}")
                        Text("Time: ${opportunity.timing ?: "Unavailable"}")
                        Text(if (opportunity.runnerPotential) "Runner potential active" else "No runner edge yet",
                            color = if (opportunity.runnerPotential) Success else Color.LightGray)
                        opportunity.decision?.let { Text("Decision: $it") }
                        opportunity.alertText?.let { Text(it) }
                        if (opportunity.reasoning.isNotEmpty()) Text("Reasoning: ${opportunity.reasoning.take(4).joinToString(" • ")}")
                        if (opportunity.waitingFor.isNotEmpty()) Text("Waiting for: ${opportunity.waitingFor.take(3).joinToString()}")
                        if (opportunity.dataNeeded.isNotEmpty()) Text("Needed: ${opportunity.dataNeeded.take(3).joinToString()}", color = Warning)
                        if (opportunity.passedGates.isNotEmpty()) Text("Confirmed: ${opportunity.passedGates.take(4).joinToString()}", color = Success)
                        if (opportunity.failedGates.isNotEmpty()) Text("Blocking entry: ${opportunity.failedGates.take(4).joinToString()}", color = Warning)
                        opportunity.quoteProvider?.let { Text("Source: $it • ${opportunity.quoteObservedAt ?: "time unknown"}",
                            color = Color.LightGray, fontSize = 12.sp) }
                    }
                }
            }
        }
        item {
            Text("Trade Alert", color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold)
            ChaseCard {
                val alert = model.currentTradeAlert
                if (!canAlert) Text("Gold access is required for trade alerts.")
                else if (alert != null && matchingTrades.any { it.brokerConfirmed && it.freshness.equals("fresh", true) }) {
                    if (alert.flashAlert) Text("URGENT TRADE ALERT", color = Warning, fontSize = 20.sp, fontWeight = FontWeight.Black)
                    Text(alert.title ?: "Trade Alert", color = Warning, fontWeight = FontWeight.Bold)
                    alert.message?.let { Text(it) }
                    Text("${alert.severity ?: "Severity unknown"} • ${alert.decision ?: "Decision unknown"}", color = SoftGold)
                    alert.plainEnglish?.let { Text(it) }
                    alert.scenario?.let { Text("Scenario: $it") }
                    alert.nextExpectedEvent?.let { Text("What to watch next: $it") }
                    alert.marketPhase?.let { Text("Market phase: $it") }
                    alert.tradeState?.let { Text("Trade state: $it") }
                    alert.protectionState?.let { Text("Protection: $it") }
                    alert.givebackPercent?.let { Text("Profit giveback: ${"%.1f%%".format(it)}") }
                    alert.confidence?.let { Text("Confidence: $it%") }
                    alert.sessionContext?.let { Text("Session: $it") }
                    alert.priceSource?.let { Text("Price source: $it", color = Color.LightGray, fontSize = 12.sp) }
                    alert.reasons.take(4).forEach { Text("• $it") }
                    alert.warnings.take(4).forEach { Text("• $it", color = Warning) }
                    alert.actions.take(4).forEach { Text("• $it", color = SoftGold) }
                    if (alert.needsUserResponse) Text("Owner response required. Review this alert in the supported Apple workflow.", color = Warning)
                } else {
                    val opportunity = model.tradeOpportunity
                    val state = marketActionState(opportunity)
                    Text("${selected.uppercase()} — $state", color = if (state == "THESIS INVALIDATED") Warning else SoftGold,
                        fontWeight = FontWeight.Bold)
                    model.homeQuote?.price?.let { Text("Current: ${money(it)}") }
                    if (opportunity?.entryLow != null || opportunity?.entryHigh != null) {
                        Text("Entry zone: ${opportunity.entryLow?.toString() ?: "?"}–${opportunity.entryHigh?.toString() ?: "?"}")
                    }
                    marketEntryDistance(model.homeQuote?.price, opportunity)?.let { Text("Distance: ${"%+.2f".format(it)} pts") }
                    if (opportunity != null) {
                        Text("Bias: ${opportunity.bias ?: "unknown"} • ${opportunity.setupQuality ?: "quality unknown"}")
                        opportunity.alertText?.let { Text(it) }
                    } else Text("No higher-priority market action is active for this ticker.")
                    Text("General market context • no broker account required", color = Color.LightGray, fontSize = 12.sp)
                }
                if (canAlert && matchingTrades.any { it.entryPrice != null && it.brokerConfirmed && it.freshness.equals("fresh", true) }) TextButton(onClick = { model.loadSelectedTradeAlert() },
                    enabled = !model.busy) { Text("Review selected trade alert") }
            }
        }
        item {
            Text("Open Trades", color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold)
            if (groups.isEmpty()) ChaseCard { Text("No open trades are currently available.") }
        }
        groups.forEach { (key, trades) -> item(key = "open:$key") {
            AccountGroupCard(key, trades, model.brokers.orEmpty(), expandedOpen[key] == true,
                onToggle = { expandedOpen[key] = !(expandedOpen[key] ?: false) }, showPositions = true)
        } }
        item { Text("Accounts · grouped positions & P/L ${if (showGrouped) "⌃" else "⌄"}",
            Modifier.fillMaxWidth().clickable { showGrouped = !showGrouped },
            color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold) }
        if (showGrouped) {
            if (groups.isEmpty()) item { ChaseCard { Text("No account groups are currently available.") } }
            groups.forEach { (key, trades) -> item(key = "pnl:$key") {
                AccountGroupCard(key, trades, model.brokers.orEmpty(), expandedPnl[key] == true,
                    onToggle = { expandedPnl[key] = !(expandedPnl[key] ?: false) }, showPositions = true)
            } }
        }
        item { EntranceAction("Trading Calendar", "", SoftGold) { model.setCalendarScope(null); navigate(ChaseDestination.CALENDAR) } }
        item { Text("Performance summary ${if (showPerformance) "⌃" else "⌄"}",
            Modifier.fillMaxWidth().clickable { showPerformance = !showPerformance },
            color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold) }
        if (showPerformance) item {
            ChaseCard {
                val stats = model.tradeStats
                if (stats == null) Text("No performance summary is available.") else {
                    val comparable = stats.comparable && stats.currency != null
                    Text("Trade Performance", color = SoftGold, fontWeight = FontWeight.Bold)
                    Text("Win Rate: ${stats.winRate?.let { "%.1f%%".format(it) } ?: "Unavailable"}")
                    Text("Net P/L: ${if (comparable) moneyOrUnknown(stats.netPnl ?: stats.realizedPnl) + " " + stats.currency else "Currency unavailable"}")
                    Text("Gross P/L: ${if (comparable) moneyOrUnknown(stats.grossPnl) else "Unavailable"}")
                    Text("Costs: ${if (comparable) stats.costs?.let { money(-kotlin.math.abs(it)) } ?: "Unavailable" else "Unavailable"}")
                    Text("Closed Trades: ${stats.closed} • Winning Trades: ${stats.winning}")
                    Text("Avg Win: ${if (comparable) moneyOrUnknown(stats.avgWin) else "Unavailable"} • Avg Loss: ${if (comparable) moneyOrUnknown(stats.avgLoss) else "Unavailable"}")
                    if (!comparable) Text("Monetary totals unavailable: mixed or unknown account currencies.", color = Warning)
                    if (stats.unconfirmed > 0) Text("${stats.unconfirmed} unconfirmed closes excluded from outcomes.", color = Warning)
                    Text("Net P/L subtracts broker costs when available. Gross P/L is before costs.", color = Color.LightGray, fontSize = 12.sp)
                }
            }
        }
    }
}

@Composable
private fun TraderOS(model: ChaseModel, navigate: (ChaseDestination) -> Unit) {
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("Trader OS · tools & journal", color = SoftGold, fontSize = 24.sp, fontWeight = FontWeight.Black)
        EntranceAction("Charts, analysis & planning", "Open selected symbol detail and chart", Gold) {
            model.openMarket(model.selectedHomeSymbol)
        }
        EntranceAction("Record trade / journal", "Manual record; no broker order", Gold) {
            navigate(ChaseDestination.NEW_TRADE)
        }
        EntranceAction("Journal, calendar & performance", "Confirmed activity and daily summary", Gold) {
            model.setCalendarScope(null)
            navigate(ChaseDestination.CALENDAR)
        }
    }
}

@Composable
private fun AccountGroupCard(key: String, trades: List<OpenTrade>, accounts: List<BrokerAccount>,
                             expanded: Boolean, onToggle: () -> Unit, showPositions: Boolean) {
    val first = trades.first()
    val account = matchedBrokerAccount(first, accounts)
    val name = safeAccountLabel(account?.name ?: first.account ?: "Ungrouped Account")
    val available = trades.mapNotNull { trade ->
        trade.unrealizedPnl?.takeIf { trade.brokerConfirmed && trade.freshness.equals("fresh", true) }
    }
    val currencies = trades.mapNotNull { it.currency }.distinct()
    val comparable = currencies.size == 1 && trades.all { it.currency == currencies.first() }
    val pnl = available.sum().takeIf {
        account != null && account.inWorkspace() && !account.stale && available.size == trades.size &&
            comparable && trades.all { matchedBrokerAccount(it, accounts) == account }
    }
    ChaseCard {
        Row(Modifier.fillMaxWidth().clickable(onClick = onToggle), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("${first.provider.uppercase()} — $name", color = Color.White, fontWeight = FontWeight.Bold)
                Text("${trades.size} ${if (trades.all { it.activitySubtype == "spotHolding" }) "spot holdings" else "open trades"}",
                    color = Color.LightGray, fontSize = 12.sp)
            }
            Text(if (pnl != null) accountMoney(pnl, currencies.single()) else "P/L unavailable", color = if (pnl == null) Warning else if (pnl >= 0) Success else Warning,
                fontWeight = FontWeight.Bold, fontSize = 13.sp)
            Text(if (expanded) "⌃" else "⌄", color = SoftGold, modifier = Modifier.padding(start = 6.dp))
        }
        val freshness = if (trades.all { it.freshness.equals("fresh", true) }) "Fresh broker marks" else "Stale or unknown marks"
        Text(freshness, color = if (freshness.startsWith("Fresh")) Color.LightGray else Warning, fontSize = 12.sp)
        if (available.size < trades.size) Text("Partial P/L • ${trades.size - available.size} position(s) unavailable", color = Warning, fontSize = 12.sp)
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("Last reported equity  " + accountMoney(account?.equity, account?.currency), color = Color.LightGray, fontSize = 11.sp)
            Text("Model ${account?.accountType ?: "unknown"}", color = Color.LightGray, fontSize = 11.sp)
        }
        Text("Status: ${account?.accountStatus ?: account?.status ?: "unknown"}", color = Color.LightGray, fontSize = 11.sp)
        val remaining = account?.dailyDrawdownRemaining?.takeIf { account.inWorkspace() && !account.stale }
        val limit = account?.dailyDrawdownLimit
        Text(if (remaining != null && limit != null) "Last reported daily drawdown remaining: ${money(remaining)} of ${money(limit)}"
            else "Daily drawdown: unavailable from broker account data", color = Color.LightGray, fontSize = 11.sp)
        account?.lastSync?.let { Text("Account observation: $it", color = Color.LightGray, fontSize = 11.sp) }
        if (expanded && showPositions) trades.forEach { trade ->
            HorizontalDivider(color = Gold.copy(alpha = 0.2f))
            Text("${trade.symbol} • ${trade.direction.uppercase()}", color = SoftGold, fontWeight = FontWeight.Bold)
            Text("Quantity ${trade.quantity ?: "unknown"} • P/L ${moneyOrUnknown(trade.unrealizedPnl)}", fontSize = 12.sp)
            Text("${if (trade.brokerConfirmed) "Broker confirmed" else "Unconfirmed"} • ${trade.freshness ?: "freshness unknown"}",
                color = Warning, fontSize = 11.sp)
        }
    }
}

@Composable
private fun ChaseMiniStat(label: String, value: String, modifier: Modifier = Modifier) {
    Row(modifier.clip(RoundedCornerShape(16.dp)).background(Surface)
        .border(1.dp, Gold.copy(.42f), RoundedCornerShape(16.dp)).padding(16.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        HomeGlyph(if (label == "Open Trades") "chart" else "pulse", Gold)
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(label, color = Color.White.copy(.86f), fontSize = 12.sp)
            Text(value, fontSize = 17.sp, fontWeight = FontWeight.Bold, maxLines = 1)
        }
    }
}

@Composable
private fun ChaseEvidenceSection(title: String, detail: String) {
    Text(title, color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold)
    ChaseCard { Text(detail, color = Color.LightGray) }
}

@Composable
private fun AboutChase() {
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("ChaseINGreen", color = SoftGold, fontSize = 29.sp, fontWeight = FontWeight.Black)
        Text("Android internal test", color = Color.LightGray)
        ChaseCard { Text("What ChaseINGreen Does", color = SoftGold, fontWeight = FontWeight.Bold)
            Text("Review market context, track trades, monitor active positions, and make more disciplined decisions.") }
        ChaseCard { Text("Access Levels", color = SoftGold, fontWeight = FontWeight.Bold)
            Text("Free access includes core market context, charts, watchlists and trade tracking. Gold and internal access are controlled by the existing server.") }
        ChaseCard { Text("Trading Risk Notice", color = SoftGold, fontWeight = FontWeight.Bold)
            Text("Market context and AI tools cannot guarantee outcomes. Verify account, instrument, session, prices and risk before any live action.") }
        ChaseCard { Text("Privacy", color = SoftGold, fontWeight = FontWeight.Bold)
            Text("ChaseINGreen stores account, trade and application activity needed for its features. User data is not sold to third parties.") }
        Text("© Otis Execution Systems LLC", color = Color.LightGray, fontSize = 12.sp)
    }
}

@Composable
private fun CalendarScreen(model: ChaseModel) {
    val calendar = model.tradingCalendar
    var month by remember { mutableStateOf(YearMonth.now(ZoneId.systemDefault())) }
    val days = calendar?.days.orEmpty().associateBy { it.date }
    val offset = month.atDay(1).dayOfWeek.value - 1
    val weekCount = (offset + month.lengthOfMonth() + 6) / 7
    LazyColumn(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        item {
            Text("Trading Calendar", color = SoftGold, fontSize = 27.sp, fontWeight = FontWeight.Black)
            Text("Daily P/L, trade count, win rate and behavior review", color = Color.LightGray)
            Text(if (model.calendarAccountKey == null) "Account scope: All my accounts" else
                "Account scope: Selected account", color = SoftGold, fontWeight = FontWeight.Bold)
            if (model.calendarAccountKey != null) TextButton(onClick = { model.setCalendarScope(null, model.calendarAllHistory, month) }) {
                Text("Show all my accounts")
            }
            Row(horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                FilterChip(selected = !model.calendarAllHistory, onClick = {
                    if (model.calendarAllHistory) model.setCalendarScope(model.calendarAccountKey, false, month)
                }, label = { Text("Month") })
                FilterChip(selected = model.calendarAllHistory, onClick = {
                    if (!model.calendarAllHistory) model.setCalendarScope(model.calendarAccountKey, true, month)
                }, label = { Text("All") })
            }
            if (!model.calendarAllHistory) Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                TextButton(onClick = { month = month.minusMonths(1); model.loadCalendar(month) }) { Text("‹") }
                Text(month.month.name.lowercase().replaceFirstChar(Char::uppercase) + " " + month.year,
                    Modifier.weight(1f), textAlign = TextAlign.Center, color = SoftGold, fontWeight = FontWeight.Bold)
                TextButton(onClick = { month = month.plusMonths(1); model.loadCalendar(month) },
                    enabled = month < YearMonth.now(ZoneId.systemDefault())) { Text("›") }
                TextButton(onClick = { model.loadCalendar(month) }, enabled = !model.busy) { Text("Refresh") }
            }
            else Text("All recorded dates for this account scope, grouped by month. Missing broker synchronization does not prove no history.",
                color = Color.LightGray, fontSize = 12.sp)
            ChaseCard {
                if (calendar == null) Text("Calendar evidence unavailable.")
                else {
                    Text("${calendar.activityDays ?: "unknown"} activity days • ${calendar.greenDays ?: "?"} green • ${calendar.redDays ?: "?"} red • ${calendar.flatDays ?: "?"} flat", color = SoftGold)
                    Text("${calendar.totalTrades ?: "unknown"} trades • Win rate ${calendar.winRate?.let { "%.1f%%".format(it) } ?: "unavailable"}")
                    Text("Total P/L: ${if (calendar.comparable && calendar.currency != null) moneyOrUnknown(calendar.totalPnl) + " " + calendar.currency else "Unavailable: currencies or broker evidence not comparable"}")
                    Text("Average daily P/L: ${if (calendar.comparable && calendar.currency != null) moneyOrUnknown(calendar.averageDailyPnl) else "Unavailable"}")
                    if ((calendar.unconfirmedPnlCount ?: 0) > 0) Text("${calendar.unconfirmedPnlCount} unconfirmed P/L records", color = Warning)
                }
            }
        }
        if (!model.calendarAllHistory) item {
            Row(Modifier.fillMaxWidth()) { listOf("M", "T", "W", "T", "F", "S", "S").forEach { label ->
                Text(label, Modifier.weight(1f), color = Color.LightGray, textAlign = TextAlign.Center)
            } }
        }
        if (!model.calendarAllHistory) items(weekCount) { week ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                repeat(7) { column ->
                    val number = week * 7 + column - offset + 1
                    val day = if (number in 1..month.lengthOfMonth()) days[month.atDay(number).toString()] else null
                    Column(Modifier.weight(1f).clip(RoundedCornerShape(8.dp))
                        .background(if (day == null) Surface else when (day.tone?.lowercase()) {
                            "green" -> Success.copy(alpha = 0.25f)
                            "red" -> Warning.copy(alpha = 0.25f)
                            else -> Gold.copy(alpha = 0.18f)
                        }).clickable(enabled = day != null && !model.busy) { day?.let { model.loadCalendarDay(it.date) } }.padding(5.dp)) {
                        Text(if (number in 1..month.lengthOfMonth()) number.toString() else " ", color = SoftGold, fontSize = 12.sp)
                        Text(day?.trades?.takeIf { it > 0 }?.toString() ?: " ", color = Color.White, fontSize = 10.sp)
                    }
                }
            }
        }
        calendar?.days?.sortedByDescending { it.date }?.groupBy { it.date.take(7) }?.forEach { (yearMonth, records) ->
            if (model.calendarAllHistory) item { Text(yearMonth, color = SoftGold, fontWeight = FontWeight.Bold) }
            items(records) { day ->
            ChaseCard {
                Text(day.date, color = SoftGold, fontWeight = FontWeight.Bold)
                Text(day.summary ?: "Activity recorded")
                Text("${day.trades} trades • ${day.wins} wins • ${day.losses} losses", color = Color.LightGray)
                Text("Net P/L: ${if (day.comparable && day.netPnl != null && day.currency != null) money(day.netPnl) + " " + day.currency else "Unavailable"}", color = Color.LightGray)
                if (day.unconfirmed > 0) Text("${day.unconfirmed} unconfirmed P/L records", color = Warning)
                Text("Review day ›", Modifier.fillMaxWidth().clickable { model.loadCalendarDay(day.date) }, color = SoftGold)
            }
        } }
    }
    model.calendarDay?.let { detail ->
        AlertDialog(onDismissRequest = model::clearCalendarDay,
            title = { Text(detail.date, color = SoftGold) },
            text = {
                LazyColumn(Modifier.heightIn(max = 440.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                    item {
                        Text(detail.summary ?: "Day summary unavailable")
                        Text("${detail.trades ?: "unknown"} trades • ${detail.fills.size} broker fills")
                        Text("P/L: ${if (detail.comparable && detail.pnl != null && detail.currency != null) money(detail.pnl) + " " + detail.currency else "Unavailable"}")
                        Text("Win rate: ${detail.winRate?.let { "%.1f%%".format(it) } ?: "Unavailable"}")
                    }
                    items(detail.recordedTrades) { trade ->
                        HorizontalDivider()
                        Text("${trade.symbol} • ${trade.direction ?: "direction unknown"}", color = SoftGold)
                        Text(if (trade.confirmed) "Broker confirmed" else "Broker confirmation unavailable")
                        Text("Realized P/L · " + reportedAmount(trade.realizedPnl, trade.currency))
                        Text("Reported fees · " + reportedAmount(trade.fees, trade.currency))
                    }
                    items(detail.fills) { fill ->
                        HorizontalDivider()
                        Text("Fill · ${fill.symbol} · ${fill.side}", color = SoftGold)
                        Text(fill.executedAt)
                        Text("${fill.quantity ?: "Unknown quantity"} × " + reportedAmount(fill.price, fill.currency))
                        Text("Commission · " + reportedAmount(fill.commission, fill.currency))
                        Text("Fees · " + reportedAmount(fill.fees, fill.currency))
                    }
                }
            },
            confirmButton = { TextButton(onClick = model::clearCalendarDay) { Text("Done") } })
    }
}

@Composable
private fun ScanCard(model: ChaseModel, row: ScanRow, now: Instant) {
    ChaseCard {
        Text(row.symbol + " · " + row.price + " USD", color = SoftGold, fontWeight = FontWeight.Bold)
        Text(listOfNotNull(marketSource(row.provider), row.product, marketSession(row.session)).joinToString(" · "))
        Text(row.label(now) + " · " + row.observed.truncatedTo(java.time.temporal.ChronoUnit.SECONDS), fontSize = 12.sp)
        if (ChaseAccessPolicy.discoveryResearch(model.customer) && row.recent(now)) Text(row.phase.orEmpty() + (row.rank?.let { " · Rank #$it" } ?: ""))
        row.received?.let { Text("Received " + it.truncatedTo(java.time.temporal.ChronoUnit.SECONDS), fontSize = 12.sp) }
        row.relativeVolume?.let { Text("Relative volume  $it×") }
        row.momentum?.let { Text("Momentum  $it%") }
        if (row.current(now) && row.provider == "yahoo") TextButton(onClick = { model.openMarket(row.symbol) }, enabled = !model.busy) {
            Text("View market")
        }
    }
}

@Composable
internal fun DiscoverOpportunities(model: ChaseModel, navigate: (ChaseDestination) -> Unit) {
    if (!ChaseAccessPolicy.discovery(model.customer)) {
        Text("Discover requires verified Gold access.")
        return
    }
    val owner = model.customer?.userId ?: return
    val lifecycle = (androidx.compose.ui.platform.LocalContext.current as ComponentActivity).lifecycle
    var now by remember(owner) { mutableStateOf(Instant.now()) }
    var provider by androidx.compose.runtime.saveable.rememberSaveable(owner) { mutableStateOf("All") }
    LaunchedEffect(lifecycle, owner, provider) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            model.visibleBroker = foregroundProviders.singleOrNull { marketSource(it) == provider }
            try {
                while (true) {
                    now = Instant.now()
                    model.loadMovements()
                    delay(1000)
                }
            } finally { model.visibleBroker = null }
        }
    }
    var side by androidx.compose.runtime.saveable.rememberSaveable(owner) { mutableStateOf("Both") }
    val providers = remember { listOf("All") + movementProviders.map(::marketSource) }
    val sources = remember(provider) { movementProviders.filter { provider == "All" || marketSource(it) == provider } }
    val loading = sources.any { model.movementLoading[it] == true }
    val live by remember(owner, sources) { derivedStateOf {
        movementRows(sources.flatMap { model.movementCache[it].orEmpty() }, now)
    } }
    val unpriced by remember(owner, sources, side) { derivedStateOf {
        if (side != "Both") emptyList() else sources.flatMap {
            val catalog = model.unpricedCache[it]?.takeIf { cached -> now < cached.first }
            if (catalog == null) emptyList() else catalog.second +
                model.movementCache[it].orEmpty().filter { row -> row.expires <= now }.map { row -> row.instrument() }
        }
    } }
    val groups = remember(live, side) { live.filter { it.matchesSide(side) }.groupBy { it.movement() } }
    fun trade(row: ScanRow) {
        if (row.current(Instant.now()) && row in model.movementCache[row.provider].orEmpty() &&
            ChaseAccessPolicy.discovery(model.customer)) {
            model.movementTicket = row.instrument()
            navigate(ChaseDestination.NEW_TRADE)
        }
    }
    var opened by remember(owner) { mutableStateOf(model.discoverOpened.takeIf { it > 0L } ?: elapsed()) }
    var event by remember(owner) { mutableStateOf("discover_first_movement") }
    var measured by remember(owner, provider, side) { mutableStateOf(false) }
    val record = remember(owner, provider, side) { {
        if (!measured) {
            measured = true
            metric(event, opened)
            model.discoverOpened = 0L
        }
    } }
    LazyColumn(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        item {
            if (BuildConfig.DISCOVER_ACCEPTANCE) {
                val view = androidx.compose.ui.platform.LocalView.current
                val start = remember { model.discoverOpened }
                var reported by remember { mutableStateOf(false) }
                if (!reported && start > 0L) Spacer(Modifier.size(1.dp).drawWithContent {
                    drawContent()
                    view.post {
                        if (!reported) metric("discover_controls", start)
                        reported = true
                    }
                })
            }
            DiscoverPicker("Exchange", provider, providers) {
                opened = elapsed()
                event = "discover_exchange"
                provider = it
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf("Long", "Short", "Both").forEach { value ->
                    FilterChip(selected = side == value, onClick = {
                        opened = elapsed()
                        event = "discover_direction"
                        side = value
                    }, label = { Text(value) })
                }
            }
            if (loading && live.isEmpty()) LinearProgressIndicator(Modifier.fillMaxWidth())
            if (!loading && live.isEmpty()) Text("No current prices available.", color = Color.LightGray)
        }
        Movement.entries.forEach { group ->
            if (side == "Long" && group != Movement.UP || side == "Short" && group != Movement.DOWN) return@forEach
            val rows = groups[group].orEmpty()
            val tint = when (group) {
                Movement.UP -> Success
                Movement.FLAT -> Color.LightGray
                Movement.DOWN -> Color(0xFFFF8585)
            }
            item(key = group.name) {
                Text(group.arrow + "  " + group.title, color = tint, fontSize = 17.sp, fontWeight = FontWeight.Bold)
                if (rows.isEmpty()) Text(if (loading) "…" else "No movements", color = Color.LightGray,
                    modifier = Modifier.padding(vertical = 8.dp))
                else key(provider) {
                    LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp), contentPadding = PaddingValues(vertical = 4.dp)) {
                        items(rows, key = { it.identity }) { row ->
                            MovementTile(row, tint, { trade(row) }, if (measured) null else record)
                        }
                    }
                }
            }
        }
        if (!groups[null].isNullOrEmpty()) item {
            Text("Price only", color = SoftGold)
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(groups[null].orEmpty(), key = { it.identity }) { row ->
                    MovementTile(row, SoftGold, { trade(row) }, if (measured) null else record)
                }
            }
        }
        if (unpriced.isNotEmpty()) item {
            Text("Price unavailable", color = Color.LightGray)
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(unpriced, key = { it.identity }) { listing ->
                    TextButton(onClick = {
                        val cached = model.unpricedCache[listing.provider]
                        val expired = model.movementCache[listing.provider].orEmpty().any {
                            it.expires <= Instant.now() && it.instrument() == listing
                        }
                        if (cached != null && Instant.now() < cached.first && (listing in cached.second || expired) &&
                            ChaseAccessPolicy.discovery(model.customer)) {
                            model.movementTicket = listing
                            navigate(ChaseDestination.NEW_TRADE)
                        }
                    }) { Text("${listing.symbol} · ${marketSource(listing.provider)} · ${listing.product}") }
                }
            }
        }
        if (!loading && live.isEmpty()) item {
            TextButton(onClick = { model.loadMovements(sources.singleOrNull(), force = true) }) { Text("Refresh") }
        }
    }
}

@Composable
private fun MovementTile(row: ScanRow, tint: Color, open: () -> Unit, firstDraw: (() -> Unit)?) {
    val view = androidx.compose.ui.platform.LocalView.current
    val price = remember(row.price, row.currency) { row.priceLabel() }
    val percent = remember(row.momentum) { row.percentLabel() }
    val time = remember(row.observed) { java.time.format.DateTimeFormatter.ofPattern("HH:mm")
        .withZone(java.time.ZoneId.systemDefault()).format(row.observed) }
    val timing = if (row.receiptOnly) "Trade time unknown" else when (row.delivery) {
        "delayed" -> "Delayed · $time"
        "informational" -> "Ref · $time"
        else -> "As of $time"
    }
    val measure = if (firstDraw == null || !(BuildConfig.DEBUG || BuildConfig.DISCOVER_ACCEPTANCE)) Modifier else Modifier.drawWithContent {
        drawContent()
        view.post { firstDraw() }
    }
    Column(Modifier.then(measure).widthIn(min = 140.dp).clip(RoundedCornerShape(12.dp))
        .background(Surface).clickable(onClick = open).padding(horizontal = 12.dp, vertical = 8.dp)) {
        Text(row.symbol, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 17.sp)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(if (row.midpoint) "Mid $price" else price, color = SoftGold)
            if (row.movement() != null) Text(percent, color = tint, fontWeight = FontWeight.Bold)
        }
        Text(listOfNotNull(marketSource(row.provider), row.product, timing).joinToString(" · "), color = Color.LightGray, fontSize = 12.sp)
        if (row.movement() != null) Text(row.reference(), color = Color.LightGray, fontSize = 12.sp)
    }
}


@Composable
private fun ResearchObservations(model: ChaseModel, navigate: (ChaseDestination) -> Unit) {
    if (!ChaseAccessPolicy.discovery(model.customer)) {
        Text("Discover requires verified Gold access.")
        return
    }
    val owner = model.customer?.userId ?: return
    val research = ChaseAccessPolicy.discoveryResearch(model.customer)
    val lifecycle = (androidx.compose.ui.platform.LocalContext.current as ComponentActivity).lifecycle
    LaunchedEffect(lifecycle, owner, research) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            if (model.discoveryBatch?.expires?.isAfter(Instant.now()) != true) model.loadScreener(researchOnly = true)
            while (true) {
                delay(15_000)
                if (model.discoveryBatch?.expires?.isAfter(Instant.now()) == false) model.loadScreener(researchOnly = true)
            }
        }
    }
    val snapshot = model.screener.takeIf { research }
    var asset by androidx.compose.runtime.saveable.rememberSaveable(model.customer?.userId) { mutableStateOf("ALL") }
    var direction by androidx.compose.runtime.saveable.rememberSaveable(model.customer?.userId) { mutableStateOf("BOTH") }
    var showDiagnostics by androidx.compose.runtime.saveable.rememberSaveable(model.customer?.userId) { mutableStateOf(false) }
    var now by remember { mutableStateOf(Instant.now()) }
    LaunchedEffect(Unit) { while (true) { delay(1000); now = Instant.now() } }
    var query by androidx.compose.runtime.saveable.rememberSaveable(model.customer?.userId) { mutableStateOf("") }
    var history by androidx.compose.runtime.saveable.rememberSaveable(model.customer?.userId) { mutableStateOf(false) }
    var broker by androidx.compose.runtime.saveable.rememberSaveable(model.customer?.userId) { mutableStateOf("ALL") }
    var session by androidx.compose.runtime.saveable.rememberSaveable(model.customer?.userId) { mutableStateOf("ALL") }
    val rows = model.marketScan
    val scan = remember(rows, query, broker, session, asset, direction) {
        rows.orEmpty().filter { it.symbol.contains(query.trim(), true) &&
            matchesSource(it.provider, it.session, broker, session) &&
            (asset == "ALL" || asset == it.asset) && (direction == "BOTH" || direction == it.direction) }
    }
    // Tick only the visible time-sensitive content. Catalog-only rows never have quotes.
    val recent by remember(scan) {
        val ordered = scan.filter { it.source != "Founder" }
            .sortedWith(compareByDescending<ScanRow> { it.momentum }.thenBy { it.symbol })
        derivedStateOf { ordered.filter { it.current(now) } }
    }
    var rankedView by androidx.compose.runtime.saveable.rememberSaveable(model.customer?.userId, research) { mutableStateOf(false) }
    val expired by remember(snapshot?.expiresAt) {
        val deadline = snapshot?.expiresAt?.let { runCatching { Instant.parse(it) }.getOrNull() }
        derivedStateOf { deadline == null || !deadline.isAfter(now) }
    }
    val available = remember(snapshot, query, broker, session) {
        filterDiscovery(snapshot?.candidates.orEmpty(), query, "ALL", "BOTH", broker, session)
    }
    val filtered = remember(available, asset, direction) { filterDiscovery(available, "", asset, direction) }
    val generationStale = expired || snapshot?.status == "stale" || snapshot?.availability == "stale"
    val ranked = if (rankedView && research) filtered.filter { rankedDiscoveryEvidence(it, generationStale, now) } else emptyList()
    val diagnostics = if (rankedView && research) filtered - ranked.toSet() else emptyList()
    LazyColumn(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        item {
            Text("Market movers", color = Gold, fontSize = 22.sp, fontWeight = FontWeight.Bold)
            if (model.discovering) LinearProgressIndicator(Modifier.fillMaxWidth())
            else Text(recent.size.toString() + (if (recent.size == 1) " current observation" else " current observations") +
                " · " + recent.count { it.premarket } + " premarket")
            Text("Reference prices only. Volume may reflect the previous session.", color = Color.LightGray)
            val account = resolveSelection(accountPages(model.brokers.orEmpty(), false), model.selectedBroker)
                ?.takeIf { it.owner == owner }
            if (ChaseAccessPolicy.brokerRoom(model.customer)) TextButton(onClick = { navigate(ChaseDestination.BATCAVE) }) { Text(account?.let(::roomAccountLabel) ?: "Select account · market only") }
            val binding = discoverBinding(model.brokers.orEmpty(), model.selectedBroker, owner)
            if (binding != null && model.discoveryError == null) {
                if (broker != "ALL" && broker != marketSource(binding.key.broker))
                    Text("Filter differs from your selected account. Your selection is unchanged.")
                else key(binding) { SelectedDiscoverAccount(model, binding, now.seconds()) }
            }
            model.discoveryError?.let { Text(it, color = Warning) }
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                DiscoverPicker("Broker", broker, listOf("ALL", "Kraken", "Crypto.com", "IBKR", "Robinhood", "Yahoo", "Other")) { broker = it }
                DiscoverPicker("Session", session, listOf("ALL", "Continuous", "Weekend", "Regular", "Premarket",
                    "After hours", "Overnight", "Extended", "Closed", "Unknown")) { session = it }
                if (!rankedView || !research) {
                    DiscoverPicker("Asset", asset, listOf("ALL", "STOCK", "CRYPTO", "FUTURE", "FX", "COMMODITY", "INDEX", "ETF")) { asset = it }
                    DiscoverPicker("Direction", direction, listOf("BOTH", "LONG", "SHORT")) { direction = it }
                }
            }
            if (research) HomeLink("Recent opportunities", "discover") { navigate(ChaseDestination.RECENT) }
            OutlinedTextField(query, { query = it.take(24) }, label = { Text("Filter symbols") }, singleLine = true, modifier = Modifier.widthIn(max = 560.dp).fillMaxWidth())
            Row(Modifier.horizontalScroll(rememberScrollState())) {
                TextButton(onClick = { model.loadScreener(researchOnly = true) }, enabled = !model.discovering) { Text("Refresh markets") }
                if (research) TextButton(onClick = { rankedView = !rankedView }) { Text(if (rankedView) "Market movers" else "Ranked setups") }
            }
        }
        if (!rankedView || !research) {
            val catalogs = model.discoveryBatch?.catalogs.orEmpty().filter {
                (broker == "ALL" || marketSource(it.provider) == broker) && asset in setOf("ALL", "CRYPTO") &&
                    session in setOf("ALL", "Continuous") && direction == "BOTH"
            }
            items(catalogs, key = { "catalog-" + it.provider }) { source ->
                ChaseCard(animateSize = source.provider != "kraken") {
                    DiscoverCatalog(model, owner, source, { now.seconds() }, query)
                }
            }
            if (recent.isEmpty() && catalogs.isEmpty() && model.discoveryError == null) item {
                val count = available.count { rankedDiscoveryEvidence(it, generationStale, now) }
                val label = emptyMoversLabel(model.discovering, count, model.marketScan != null)
                if (count == 0) Text(label) else TextButton(onClick = {
                    asset = "ALL"
                    direction = "BOTH"
                    rankedView = true
                }) { Text(label) }
            }
            items(recent, key = { it.identity }) { row -> ScanCard(model, row, now) }
            if (research) item { TextButton(onClick = { history = !history }) { Text("Historical & stale · " + (scan.size - recent.size)) } }
            if (research && history) items(scan.filterNot { it in recent }) { ScanCard(model, it, now) }
            return@LazyColumn
        }
        item {
            Text("OES Scanner · Research ranking", color = SoftGold)
            if (snapshot != null && snapshot.returnedCount > snapshot.candidates.size)
                Text("Partial coverage · ${snapshot.candidates.size} of ${snapshot.returnedCount} rows loaded", color = Warning)
            if (snapshot != null && filtered.isEmpty()) Text("No matching setups in loaded rows")
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                listOf("ALL", "STOCK", "FUTURE", "INDEX", "CRYPTO", "COMMODITY", "FX", "ETF", "PERPETUAL").forEach { value ->
                    FilterChip(selected = asset == value, onClick = { asset = value }, label = { Text(value.lowercase().replaceFirstChar(Char::uppercase)) })
                }
            }
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                listOf("LONG", "SHORT", "BOTH").forEach { value ->
                    FilterChip(selected = direction == value, onClick = { direction = value }, label = { Text(value.lowercase().replaceFirstChar(Char::uppercase)) })
                }
            }
            ChaseCard {
                if (snapshot == null) Text("Research generation unavailable.") else {
                    Text("Availability: ${snapshot.availability} • ${snapshot.status}", color = SoftGold)
                    snapshot.evaluatedAt?.let { Text("Evaluated: $it", color = Color.LightGray, fontSize = 12.sp) }
                    Text("${ranked.size} ranked • ${snapshot.scannedCount ?: snapshot.universeCount ?: "unknown"} scanned", color = SoftGold)
                    Text("${snapshot.observedCount ?: "unknown"} observed • ${snapshot.unavailableCount ?: "unknown"} unavailable", color = Color.LightGray)
                    if (expired) Text("Previous evidence expired. Refresh to check again.", color = Warning)
                }
            }
            TextButton(onClick = { model.loadScreener(researchOnly = true) }, enabled = !model.discovering) { Text("Refresh discovery") }
        }
        items(ranked) { candidate ->
            ChaseCard {
                Text("${candidate.symbol} • ${candidate.name ?: "Instrument"}", color = SoftGold, fontWeight = FontWeight.Bold)
                Text("${candidate.direction ?: "direction unknown"} • ${candidate.state ?: "state unknown"}")
                candidate.rank?.takeIf { it > 0 }?.let { Text("Rank #$it") }
                Text("Research strength: ${candidate.score?.let { "%.1f / 100".format(it) } ?: "unavailable"}", color = Color.LightGray)
                Text(listOfNotNull(marketSource(candidate.provider), candidate.product, marketSession(candidate.session)).joinToString(" · "))
                Text(candidate.discoveryTiming(), color = SoftGold)
                candidate.observedPrice?.let { Text("Observed price: $it ${candidate.currency ?: ""}") }
                Text("Observed: ${candidate.observedAt ?: "time unavailable"}", color = Color.LightGray, fontSize = 12.sp)
                candidate.whyThis?.let { Text("Why this: $it") }
                candidate.whyNow?.let { Text("Why now: $it") }
                candidate.confirmation?.let { Text("Confirmation: $it") }
                candidate.invalidation?.let { Text("Invalidation: $it") }
                candidate.timingRisk?.let { Text("Timing / risk: $it") }
                if (candidate.whyThis == null) Text("Thesis unavailable in this generation; no levels inferred.", color = Warning)
                candidate.reasons.take(4).forEach { Text("• $it", color = Color.LightGray, fontSize = 12.sp) }
                if (candidate.provider in setOf("yahoo", "kraken") && candidate.canonicalId != null && candidate.providerSymbol != null)
                    Text("Open market details ›", Modifier.fillMaxWidth().clickable { model.openMarket(candidate.providerSymbol) }, color = SoftGold)
            }
        }
        item { Text("${diagnostics.size} not ranked in this view ${if (showDiagnostics) "⌃" else "⌄"}",
            Modifier.fillMaxWidth().clickable { showDiagnostics = !showDiagnostics }, color = SoftGold) }
        if (showDiagnostics) items(diagnostics) { candidate ->
            ChaseCard {
                Text(candidate.symbol, color = SoftGold, fontWeight = FontWeight.Bold)
                Text(listOfNotNull(marketSource(candidate.provider), candidate.product,
                    marketSession(candidate.session)).joinToString(" · "))
                Text(candidate.discoveryExclusion(generationStale, now) ?: "Unranked")
                candidate.observedAt?.let { Text("Observed $it", fontSize = 12.sp) }
                candidate.reasons.take(4).forEach { Text("• $it", fontSize = 12.sp) }
            }
        }
    }
}

@Composable
internal fun NewTradeEntry(model: ChaseModel) {
    val ticket = model.movementTicket
    var symbol by remember(ticket) { mutableStateOf(ticket?.native ?: model.selectedHomeSymbol) }
    var direction by remember { mutableStateOf("long") }
    var entry by remember { mutableStateOf("") }
    var quantity by remember { mutableStateOf("") }
    var stop by remember { mutableStateOf("") }
    var target by remember { mutableStateOf("") }
    var multiplier by remember { mutableStateOf("1") }
    var notes by remember { mutableStateOf("") }
    var confirm by remember { mutableStateOf(false) }
    var journalKey by remember(ticket) { mutableStateOf(model.selectedBroker.takeIf { ticket == null }) }
    val selectedAccountId = journalKey?.id
    var accountMenu by remember { mutableStateOf(false) }
    var officialDraft by remember { mutableStateOf(false) }
    val availableAccounts = accountPages(model.brokers.orEmpty(), false).filter { account ->
        if (ticket?.movementAccount != null && (ticket.movementAccount != account.id ||
                ticket.movementConnection != account.connectionId)) return@filter false
        when (ticket?.provider) {
            null -> true
            "match_trader" -> RoomBroker.AQUA.matches(account.broker)
            "ibkr" -> RoomBroker.IBKR.matches(account.broker)
            else -> account.broker.equals(ticket.provider, true)
        }
    }
    val selectedAccount = resolveSelection(availableAccounts, journalKey)
    val officialAccount = selectedAccount?.takeIf { model.customer?.isAdmin == true && model.customer?.isBanned == false &&
        RoomBroker.AQUA.matches(it.broker) &&
        it.connectionMode == "official_trader_api" && it.connectionId != null }
    val entryNumber = entry.toDoubleOrNull()?.takeIf { it.isFinite() && it > 0 }
    val quantityNumber = quantity.toDoubleOrNull()?.takeIf { it.isFinite() && it > 0 }
    val stopNumber = if (stop.isBlank()) null else stop.toDoubleOrNull()?.takeIf { it.isFinite() && it > 0 }
    val targetNumber = if (target.isBlank()) null else target.toDoubleOrNull()?.takeIf { it.isFinite() && it > 0 }
    val valid = (selectedAccountId == null || selectedAccount != null) &&
        symbol.trim().matches(Regex("[A-Za-z0-9^._=-]{1,20}")) &&
        entryNumber != null && quantityNumber != null && (stop.isBlank() || stopNumber != null) &&
        (target.isBlank() || targetNumber != null)
    if (officialDraft && officialAccount != null) {
        OfficialOrderDraftPane(model, officialAccount, symbol) { officialDraft = false }
        return
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text("Quick Trade Entry", color = SoftGold, fontSize = 27.sp, fontWeight = FontWeight.Black)
        ChaseCard {
            Text("Manual trade journal", color = SoftGold, fontWeight = FontWeight.Bold)
            Text("This records a trade in ChaseINGreen. It does not send a broker order.", color = Color.LightGray)
        }
        Box {
            OutlinedButton(onClick = { accountMenu = true }) {
                Text(selectedAccount?.let(::roomAccountLabel) ?: if (journalKey != null) "Selected account unavailable" else "Manual · no connected account")
            }
            DropdownMenu(expanded = accountMenu, onDismissRequest = { accountMenu = false }) {
                DropdownMenuItem(text = { Text("Manual · no connected account") }, onClick = {
                    journalKey = null; accountMenu = false
                })
                availableAccounts.forEach { account ->
                    DropdownMenuItem(text = { Text("${account.broker} · ${safeAccountLabel(account.displayName ?: account.name)}") },
                        onClick = { journalKey = account.key(); model.selectBroker(account.key()); accountMenu = false })
                }
            }
        }
        if (ticket == null && officialAccount != null) TextButton(onClick = { officialDraft = true }) {
            Text("Open Aqua order draft · review only")
        }
        if (ticket != null) Text(listOfNotNull(marketSource(ticket.provider), ticket.symbol, ticket.product,
            ticket.currency).joinToString(" · "), color = SoftGold)
        OutlinedTextField(symbol, { symbol = it.take(20).uppercase() }, readOnly = ticket != null, label = { Text("Symbol") }, singleLine = true,
            modifier = Modifier.fillMaxWidth())
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf("long", "short").forEach { value ->
                FilterChip(selected = direction == value, onClick = { direction = value },
                    label = { Text(value.replaceFirstChar { it.uppercase() }) })
            }
        }
        OutlinedTextField(entry, { entry = it.take(20) }, label = { Text("Entry price") }, singleLine = true,
            modifier = Modifier.fillMaxWidth())
        OutlinedTextField(quantity, { quantity = it.take(20) }, label = { Text("Quantity") }, singleLine = true,
            modifier = Modifier.fillMaxWidth())
        OutlinedTextField(stop, { stop = it.take(20) }, label = { Text("Stop loss (optional)") }, singleLine = true,
            modifier = Modifier.fillMaxWidth())
        OutlinedTextField(target, { target = it.take(20) }, label = { Text("Take profit (optional)") }, singleLine = true,
            modifier = Modifier.fillMaxWidth())
        OutlinedTextField(multiplier, { multiplier = it.take(16) }, label = { Text("Value per point per unit") },
            singleLine = true, modifier = Modifier.fillMaxWidth())
        if (entryNumber != null && quantityNumber != null && stopNumber != null && targetNumber != null) {
            val risk = estimateRisk(direction, entryNumber, quantityNumber, stopNumber, targetNumber,
                multiplier.toDoubleOrNull() ?: 0.0)
            if (risk == null) Text("Check stop, target and point value for this direction.", color = Warning)
            else ChaseCard {
                Text("PreTrade estimate · instrument currency", color = SoftGold)
                Text("Risk %.2f   Reward %.2f   Reward/risk %.2f×".format(risk.loss, risk.reward, risk.ratio))
                Text("Confirm point value. Excludes fees, gaps and slippage.", fontSize = 12.sp)
            }
        }
        OutlinedTextField(notes, { notes = it.take(1000) }, label = { Text("Notes (optional)") },
            modifier = Modifier.fillMaxWidth())
        Button(onClick = { confirm = true }, enabled = valid && !model.busy,
            modifier = Modifier.fillMaxWidth()) { Text("Review manual trade") }
        model.manualTradeStatus?.let { Text(it, color = SoftGold) }
    }
    if (confirm) AlertDialog(onDismissRequest = { confirm = false },
        title = { Text("Log manual trade?") },
        text = { Text("${symbol.trim()} • ${direction.uppercase()} • quantity $quantity at $entry. Account: ${selectedAccount?.let { safeAccountLabel(it.displayName ?: it.name) } ?: "manual"}. This saves a journal trade only; no broker order is placed.") },
        confirmButton = { TextButton(onClick = {
            confirm = false
            if (valid) model.saveManualTrade(symbol.trim(), direction, entryNumber!!, quantityNumber!!,
                stopNumber, targetNumber, notes, selectedAccount)
        }) { Text("Save journal trade") } },
        dismissButton = { TextButton(onClick = { confirm = false }) { Text("Cancel") } })
}

@Composable
private fun AccountScreen(model: ChaseModel, context: Context, subscriptions: () -> Unit) {
    Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("Account & Settings", color = SoftGold, fontSize = 23.sp, fontWeight = FontWeight.Bold)
        ChaseCard {
            Text("Signed in to ChaseINGreen", fontWeight = FontWeight.Bold)
            Text(model.customer?.email ?: "Email unavailable")
            Text("Sign-in provider: ${model.identityProvider}", color = Color.White.copy(alpha = 0.72f))
            Text("Plan: ${model.customer?.plan ?: "Unknown"}", color = SoftGold)
        }
        Button(onClick = subscriptions) { Text("Subscriptions & privacy") }
        Button(onClick = { model.logout(context) }, enabled = !model.busy) { Text("Logout") }
    }
}

@Composable
private fun Watchlists(model: ChaseModel) {
    val lists = model.watchlists
    LazyColumn(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        item {
            Text("Watchlists", color = SoftGold, fontSize = 23.sp, fontWeight = FontWeight.Bold)
            Text("Select a symbol for its current market context.", color = Color.White.copy(alpha = 0.72f))
        }
        if (lists == null) item { ChaseCard {
            if (model.busy || model.dashboardLoading) Text("Loading watchlists…")
            else {
                Text("Watchlists could not load.")
                TextButton(onClick = { model.refresh(1) }) { Text("Retry") }
            }
        } }
        else if (lists.isEmpty()) item { ChaseCard { Text("No watchlists are available for this account.") } }
        else items(lists) { list ->
            ChaseCard {
                Text(list.title, color = SoftGold, fontSize = 19.sp, fontWeight = FontWeight.Bold)
                list.symbols.forEach { symbol ->
                    Text(symbol, Modifier.fillMaxWidth().clickable { model.openMarket(symbol) }.padding(vertical = 7.dp),
                        color = Color.White)
                }
            }
        }
    }
}

@Composable
private fun BatCave(model: ChaseModel, navigate: (ChaseDestination) -> Unit) {
    BrokerRoomCarousel(model, navigate)
}

@Composable
private fun AdminPanel(model: ChaseModel, navigate: (ChaseDestination) -> Unit) {
    if (model.customer?.isAdmin != true) { ChaseCard { Text("Administrator access required.") }; return }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        Text("Admin Panel", color = SoftGold, fontSize = 27.sp, fontWeight = FontWeight.Black)
        ChaseCard { Text("Customer access", color = SoftGold, fontWeight = FontWeight.Bold)
            val data = model.adminSummary
            if (data == null) Text("Administrator summary unavailable.") else {
                Text("Customers: ${data.users ?: "unknown"} • Gold: ${data.goldUsers ?: "unknown"}")
                Text("Open logged trades: ${data.openTrades ?: "unknown"} • Closed: ${data.closedTrades ?: "unknown"}")
            } }
        ChaseCard { Text("Operations", color = SoftGold, fontWeight = FontWeight.Bold)
            Text("Auto Trader · monitoring", Modifier.fillMaxWidth().clickable { navigate(ChaseDestination.AUTOMATION) },
                color = SoftGold, fontWeight = FontWeight.Bold)
            Text("Read-only owner operating state", color = Color.LightGray, fontSize = 12.sp) }
        ChaseCard { Text("Customer administration", color = SoftGold, fontWeight = FontWeight.Bold)
            Text("Management controls are pending Android parity and authorization review.") }
    }
}

@Composable
private fun AutoTraderMonitor(model: ChaseModel) {
    if (model.customer?.isAdmin != true) { ChaseCard { Text("Administrator access required.") }; return }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        Text("Auto Trader", color = SoftGold, fontSize = 27.sp, fontWeight = FontWeight.Black)
        ChaseCard { Text("Monitoring", color = SoftGold, fontWeight = FontWeight.Bold)
            val state = model.autoTraderSnapshot
            if (state == null) Text("Live operations snapshot unavailable; trading state is unknown.") else {
                Text("Mode: ${state.mode ?: "unknown"}")
                Text("Trading enabled: ${state.tradingEnabled}", color = if (state.tradingEnabled) Warning else Success)
                Text("Risk: ${state.riskStatus ?: "unknown"} • Recovery: ${state.recovery ?: "unknown"}")
                state.blocker?.let { Text(it, color = Warning) }
                state.generatedAt?.let { Text("Snapshot: $it", color = Color.LightGray, fontSize = 12.sp) }
            }
            Text("Execution controls are disabled in Android.", color = Warning) }
    }
}

@Composable
private fun observationFresh(quote: MarketQuote): Boolean {
    var current by remember(quote) { mutableStateOf(System.currentTimeMillis() - quote.receivedAt in 0..59_999) }
    LaunchedEffect(quote) {
        delay((60_000L - (System.currentTimeMillis() - quote.receivedAt)).coerceIn(0L, 60_000L))
        current = false
    }
    return current && quote.freshness.equals("fresh", true)
}

@Composable
internal fun MarketDetail(model: ChaseModel) {
    val listing = model.marketListing
    if (listing != null) {
        if (!ChaseAccessPolicy.discovery(model.customer)) return
        val (source, instrument) = listing
        var now by remember { mutableStateOf(Instant.now().seconds()) }
        LaunchedEffect(listing) { while (true) { delay(1000); now = Instant.now().seconds() } }
        ChaseCard {
            Text(instrument.native, color = SoftGold, fontSize = 25.sp, fontWeight = FontWeight.Bold)
            Text(marketSource(source.provider) + " · " + instrument.product)
            val q = instrument.quote
            if (q != null && source.current(now) && q.current(now)) {
                Text("Reference bid / ask · " + q.bid + " / " + q.ask)
                Text("Observed " + epochLabel(q.at), fontSize = 12.sp)
            } else Text("No current price")
        }
        return
    }
    val exact = model.marketObservation
    if (exact != null) {
        if (!ChaseAccessPolicy.discovery(model.customer)) return
        var now by remember { mutableStateOf(Instant.now()) }
        LaunchedEffect(exact) { while (true) { delay(1000); now = Instant.now() } }
        ChaseCard {
            Text(exact.symbol, color = SoftGold, fontSize = 25.sp, fontWeight = FontWeight.Bold)
            Text(listOfNotNull(marketSource(exact.provider), exact.product, exact.category()).joinToString(" · "))
            if (exact.current(now)) {
                Text(exact.usdLabel(), fontSize = 28.sp)
                if (exact.movement() != null) Text(exact.percentLabel() + " · " + exact.reference())
            } else Text("Price expired")
            Text("Observed " + exact.observed.toString(), color = SoftGold)
        }
        return
    }
    val quote = model.marketQuote
    val candles = model.marketCandles
    var selectedCandle by remember(model.marketSymbol, model.marketTimeframe) { mutableIntStateOf(-1) }
    var showCandles by remember(model.marketSymbol) { mutableStateOf(true) }
    var heikinAshi by remember(model.marketSymbol) { mutableStateOf(false) }
    var expandedChart by remember(model.marketSymbol) { mutableStateOf(false) }
    var aiLevelsVisible by remember(model.marketSymbol) { mutableStateOf(false) }
    val indicators = remember(model.marketSymbol) { mutableStateListOf<String>() }
    var visibleCount by remember(model.marketSymbol, model.marketTimeframe, candles?.size) { mutableIntStateOf(40) }
    var windowEnd by remember(model.marketSymbol, model.marketTimeframe, candles?.size) { mutableIntStateOf(candles?.size ?: 0) }
    var chartWidth by remember { mutableIntStateOf(1) }
    LazyColumn(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        item {
            Text(model.marketSymbol ?: "Market", color = SoftGold, fontSize = 25.sp, fontWeight = FontWeight.Black)
            Text("Market Intelligence · indicative prices only", color = Color.White.copy(alpha = 0.72f))
        }
        item {
            ChaseCard {
                if (quote == null) Text(if (model.chartLoading) "Loading market evidence…" else "Quote unavailable")
                else {
                    val quoteFresh = observationFresh(quote)
                    Text(quote.name ?: quote.symbol, fontWeight = FontWeight.Bold)
                    Text((if (quoteFresh) "" else "Last-known · ") + (quote.price?.let { money(it) } ?: "Price unavailable"), color = SoftGold,
                        fontSize = 28.sp, fontWeight = FontWeight.Black)
                    quote.percentChange?.let { Text("${"%.2f".format(it)}%", color = if (!quoteFresh) Warning else if (it >= 0) Success else Color(0xFFFF8585)) }
                    Text("Source: " + (quote.provider ?: "unknown") + if (quoteFresh) " · Fresh observation" else " · Last known")
                    quote.providerTime?.let { Text("Provider time: $it", color = Color.White.copy(alpha = 0.72f)) }
                    quote.dataStatus?.let { Text("Data status: $it", color = Color.White.copy(alpha = 0.72f)) }
                }
            }
        }
        item {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Text("Interactive chart", Modifier.weight(1f), color = SoftGold, fontSize = 19.sp, fontWeight = FontWeight.Bold)
                TextButton(onClick = { expandedChart = !expandedChart }) { Text(if (expandedChart) "Collapse" else "Expand") }
            }
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                listOf("1m", "5m", "15m", "30m", "1h", "4h").forEach { frame ->
                    FilterChip(selected = model.marketTimeframe == frame,
                        onClick = { model.selectMarketTimeframe(frame) }, label = { Text(frame, fontSize = 10.sp) })
                }
            }
            ChaseCard {
                if (candles.isNullOrEmpty()) {
                    Text(if (model.chartLoading) "Loading chart…" else "Chart unavailable for this interval.")
                    if (!model.chartLoading) TextButton(onClick = { model.marketSymbol?.let(model::openMarket) }) {
                        Text("Retry market data")
                    }
                }
                else {
                    Text("${candles.size} received candles  •  ${if (candles.all { it.open != null && it.high != null && it.low != null }) "observed OHLC" else "observed closes only"}",
                        color = Color.White.copy(alpha = 0.72f))
                    val visible = candles.take(windowEnd.coerceIn(1, candles.size)).takeLast(visibleCount.coerceIn(1, candles.size))
                    val fullOhlc = visible.all { it.open != null && it.high != null && it.low != null }
                    val displayed = if (heikinAshi) ChartIndicators.heikinAshi(candles)?.take(windowEnd.coerceIn(1, candles.size))
                        ?.takeLast(visible.size) ?: visible else visible
                    val prices = displayed.map { it.close }
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        FilterChip(selected = showCandles && !heikinAshi, enabled = fullOhlc, onClick = { showCandles = true; heikinAshi = false }, label = { Text("Candles") })
                        FilterChip(selected = heikinAshi, enabled = fullOhlc, onClick = { showCandles = true; heikinAshi = true }, label = { Text("Heikin Ashi") })
                        FilterChip(selected = !showCandles, onClick = { showCandles = false; heikinAshi = false }, label = { Text("Closes") })
                    }
                    if (!fullOhlc) Text("OHLC evidence unavailable; showing observed closes.", color = Warning, fontSize = 12.sp)
                    val chartTools = ChaseAccessPolicy.chartTools(model.customer)
                    if (chartTools) Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf("EMA", "VWAP", "Bollinger", "RSI", "MACD").forEach { metric ->
                            FilterChip(selected = metric in indicators, onClick = {
                                if (metric in indicators) indicators.remove(metric) else indicators.add(metric)
                            }, label = { Text(metric) })
                        }
                    }
                    val fullCloses = candles.map { it.close }
                    val startIndex = windowEnd.coerceIn(1, candles.size) - visible.size
                    val ema = if ("EMA" in indicators) ChartIndicators.ema(fullCloses, 20) else emptyList()
                    val bands = if ("Bollinger" in indicators) ChartIndicators.bollinger(fullCloses) else null
                    val vwap = if ("VWAP" in indicators) ChartIndicators.vwap(candles) else emptyList()
                    val overlayValues = listOf(ema, vwap, bands?.upper ?: emptyList(), bands?.lower ?: emptyList())
                        .flatMap { it.drop(startIndex).take(visible.size).filterNotNull() }.filter { it.isFinite() }
                    val levels = model.marketContext?.takeIf { ChaseAccessPolicy.basicAI(model.customer) && aiLevelsVisible &&
                        it.evidenceAvailable && it.entryGrade != null && quote?.freshness.equals("fresh", true) &&
                        it.symbol.equals(model.marketSymbol, true) }?.let { listOfNotNull(it.supportLevel, it.resistanceLevel, it.target1, it.breakoutAbove, it.breakdownBelow) }
                        .orEmpty().filter { it.isFinite() && it > 0 }
                    val low = (if (showCandles && fullOhlc) displayed.mapNotNull { it.low } else prices)
                        .plus(overlayValues).plus(levels).minOrNull() ?: 0.0
                    val high = (if (showCandles && fullOhlc) displayed.mapNotNull { it.high } else prices)
                        .plus(overlayValues).plus(levels).maxOrNull() ?: 0.0
                    Canvas(Modifier.fillMaxWidth().height(if (expandedChart) 500.dp else 190.dp).onSizeChanged { chartWidth = it.width }
                        .pointerInput(displayed) { detectTapGestures { offset ->
                            selectedCandle = ((offset.x / chartWidth.coerceAtLeast(1)) * (displayed.size - 1))
                                .toInt().coerceIn(0, displayed.lastIndex)
                        } }
                        .pointerInput(candles.size, visibleCount) { detectTransformGestures { _, pan, zoom, _ ->
                            if (zoom != 1f) visibleCount = (visibleCount / zoom).toInt().coerceIn(5.coerceAtMost(candles.size), candles.size)
                            if (kotlin.math.abs(pan.x) > 2f)
                                windowEnd = (windowEnd - (pan.x / chartWidth.coerceAtLeast(1) * candles.size).toInt())
                                    .coerceIn(visibleCount.coerceAtMost(candles.size), candles.size)
                        } }) {
                        val spread = (high - low).takeIf { it > 0 } ?: 1.0
                        fun y(value: Double) = size.height * (1.0 - (value - low) / spread).toFloat()
                        if (showCandles && fullOhlc) {
                            displayed.forEachIndexed { index, candle ->
                                val x = size.width * (index + 0.5f) / displayed.size
                                val color = if (candle.close >= candle.open!!) Success else Warning
                                drawLine(color, androidx.compose.ui.geometry.Offset(x, y(candle.high!!)),
                                    androidx.compose.ui.geometry.Offset(x, y(candle.low!!)), strokeWidth = 1.dp.toPx())
                                val top = minOf(y(candle.open), y(candle.close))
                                val bodyHeight = kotlin.math.abs(y(candle.open) - y(candle.close)).coerceAtLeast(1.dp.toPx())
                                drawRect(color, androidx.compose.ui.geometry.Offset(x - (size.width / displayed.size * 0.28f), top),
                                    androidx.compose.ui.geometry.Size((size.width / displayed.size * 0.56f).coerceAtLeast(1.dp.toPx()), bodyHeight))
                            }
                        } else {
                            val line = Path()
                            prices.forEachIndexed { index, price ->
                                val x = size.width * index / (prices.size - 1).coerceAtLeast(1)
                                val y = size.height * (1.0 - (price - low) / spread).toFloat()
                                if (index == 0) line.moveTo(x, y) else line.lineTo(x, y)
                            }
                            drawPath(line, SoftGold, style = Stroke(width = 3.dp.toPx()))
                        }
                        fun overlay(series: List<Double?>, color: Color) {
                            val path = Path(); var started = false
                            displayed.indices.forEach { index ->
                                val value = series.getOrNull(startIndex + index)
                                if (value == null || !value.isFinite()) { started = false; return@forEach }
                                val x = size.width * (index + 0.5f) / displayed.size
                                if (!started) { path.moveTo(x, y(value)); started = true } else path.lineTo(x, y(value))
                            }
                            drawPath(path, color, style = Stroke(width = 1.5.dp.toPx()))
                        }
                        if (ema.isNotEmpty()) overlay(ema, SoftGold)
                        if (vwap.isNotEmpty()) overlay(vwap, Color.Cyan)
                        bands?.let { overlay(it.upper, Color.Magenta); overlay(it.middle, Color.Magenta.copy(alpha = 0.5f)); overlay(it.lower, Color.Magenta) }
                        levels.forEach { value -> drawLine(Gold, androidx.compose.ui.geometry.Offset(0f, y(value)),
                            androidx.compose.ui.geometry.Offset(size.width, y(value)), strokeWidth = 1.dp.toPx()) }
                    }
                    if (chartTools) {
                        if ("EMA" in indicators) Text("EMA 20: ${ema.lastOrNull()?.let(::money) ?: "Unavailable · fewer than 20 candles"}")
                        if ("VWAP" in indicators) Text("Session VWAP: ${vwap.lastOrNull()?.let(::money) ?: "Unavailable · closed traded-volume session required"}")
                        if ("Bollinger" in indicators) Text("Bollinger 20: ${bands?.middle?.lastOrNull()?.let(::money) ?: "Unavailable · fewer than 20 candles"}")
                        if ("RSI" in indicators) Text("RSI 14: ${ChartIndicators.rsi(fullCloses)?.let { "%.1f".format(it) } ?: "Unavailable · fewer than 15 candles"}")
                        if ("MACD" in indicators) Text("MACD: ${ChartIndicators.macd(fullCloses)?.let { "%.3f · signal %.3f".format(it.line, it.signal) } ?: "Unavailable · fewer than 35 candles"}")
                        Text("Indicators use received candles only; they do not authorize execution.", color = Color.LightGray, fontSize = 12.sp)
                    }
                    if (ChaseAccessPolicy.basicAI(model.customer)) {
                        val context = model.marketContext
                        val verified = context?.evidenceAvailable == true && context.entryGrade != null &&
                            quote?.freshness.equals("fresh", true) && context.symbol.equals(model.marketSymbol, true)
                        TextButton(onClick = { aiLevelsVisible = true }, enabled = verified && !aiLevelsVisible) { Text("Reveal AI Levels") }
                        Text(if (verified) (if (aiLevelsVisible) "Verified levels shown where supplied by the backend." else "Verified market context available.")
                            else "AI Levels unavailable until fresh, verified market evidence is present.",
                            color = if (verified) SoftGold else Warning, fontSize = 12.sp)
                    }
                    if (selectedCandle in displayed.indices) {
                        val selected = displayed[selectedCandle]
                        Text("${if (heikinAshi) "Heikin Ashi (derived)" else "Selected"} close ${money(selected.close)} • ${selected.timestamp ?: "time unknown"}",
                            color = SoftGold, fontWeight = FontWeight.Bold)
                        if (selected.open != null && selected.high != null && selected.low != null)
                            Text("O ${money(selected.open)} · H ${money(selected.high)} · L ${money(selected.low)}", color = Color.LightGray, fontSize = 12.sp)
                    } else Text("Tap the chart to inspect an observed candle.", color = Color.LightGray, fontSize = 12.sp)
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        TextButton(onClick = { windowEnd = (windowEnd - visibleCount / 2).coerceAtLeast(visibleCount.coerceAtMost(candles.size)); selectedCandle = -1 }) { Text("Earlier") }
                        TextButton(onClick = { windowEnd = (windowEnd + visibleCount / 2).coerceAtMost(candles.size); selectedCandle = -1 }) { Text("Later") }
                        TextButton(onClick = { windowEnd = candles.size; selectedCandle = -1 }) { Text("Latest") }
                    }
                    Text("Visible candles: $visibleCount", color = Color.LightGray, fontSize = 12.sp)
                    if (candles.size > 5) Slider(value = visibleCount.coerceIn(5, candles.size).toFloat(),
                        onValueChange = { visibleCount = it.toInt(); selectedCandle = -1 },
                        valueRange = 5f..candles.size.toFloat())
                    Text("First: ${visible.first().timestamp ?: "unknown"}  •  Last: ${visible.last().timestamp ?: "unknown"}",
                        color = Color.White.copy(alpha = 0.72f), fontSize = 12.sp)
                    Text("Candle source: ${visible.last().provider ?: "unknown"} · ${visible.last().dataStatus ?: "status unknown"} · effective ${visible.last().effectiveTimeframe ?: "timeframe unknown"}",
                        color = Color.LightGray, fontSize = 12.sp)
                }
            }
            model.marketGap?.let { Text(it, color = Color(0xFFFF9E38)) }
        }
        if (ChaseAccessPolicy.chartTools(model.customer)) item { SizingPanel(model) }
        item { Text("Order entry and automated execution are unavailable in this Android build.", color = Color.White.copy(alpha = 0.58f), fontSize = 12.sp) }
    }
}

@Composable
internal fun ManualAccountForm(model: ChaseModel, broker: String) {
    var expanded by remember { mutableStateOf(false) }
    var label by remember { mutableStateOf("") }
    var amount by remember { mutableStateOf("") }
    val id = remember(broker, label) { java.util.UUID.randomUUID().toString() }
    val saved = model.brokers.orEmpty().any { it.id == id }
    OutlinedButton(onClick = { expanded = !expanded }) { Text(if (expanded) "Close form" else "Add manual account") }
    if (expanded) ChaseCard {
        Text("Manual tracking only. Use a nickname and leave out account numbers and credentials.")
        Text(broker)
        OutlinedTextField(label, { label = it.take(48) }, label = { Text("Nickname") }, singleLine = true)
        OutlinedTextField(amount, { amount = it.take(20) }, label = { Text("Balance (USD)") }, singleLine = true)
        val balance = amount.toDoubleOrNull()?.takeIf { it.isFinite() }
        Button(enabled = !saved && !model.busy && label.isNotBlank() && broker.isNotBlank() && balance != null,
            onClick = {
                val name = label
                val firm = broker
                if (balance != null) model.updateBroker { api, token -> api.addManual(token, id, firm, name, balance) }
            }) { Text(if (saved) "Saved" else "Save manual account") }
    }
}

@Composable
private fun GoldAccess(activity: Activity, model: ChaseModel) {
    val billing = remember(model.customer?.userId, model.customer?.isAdmin, model.customer?.isSecret) { if (ChaseAccessPolicy.internal(model.customer)) null else model.billing() }
    var loading by remember { mutableStateOf(billing != null) }
    var attempt by remember { mutableIntStateOf(0) }
    var product by remember { mutableStateOf<ProductDetails?>(null) }
    var confirmDelete by remember { mutableStateOf(false) }
    LaunchedEffect(billing, attempt) {
        if (billing != null) {
            loading = true
            billing.queryProduct { product = it; loading = false }
        }
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
    Text("ChaseINGreen Gold", color = SoftGold, fontSize = 27.sp, fontWeight = FontWeight.Black)
    ChaseCard {
        Text("Your access", color = SoftGold, fontWeight = FontWeight.Bold)
        Text("Current server plan: ${model.customer?.plan ?: "Unknown"}")
        if (!ChaseAccessPolicy.internal(model.customer)) Text("Gold entitlement: ${if (model.customer?.isGold == true) "Active" else "Not active"}",
            color = if (model.customer?.isGold == true) Success else Color.LightGray)
        Text(if (ChaseAccessPolicy.internal(model.customer)) "Internal access is managed separately from Google Play billing."
            else "ChaseINGreen verifies your access. Google Play billing status is shown separately.", color = Color.LightGray, fontSize = 12.sp)
    }
    ChaseCard {
        Text("Trade intelligence", color = SoftGold, fontWeight = FontWeight.Bold)
        Text("Gold includes market context and supported broker account views. Availability depends on your broker and account permissions. Gold does not include Auto Trader.")
    }
    model.storeMessage?.let { Text(it, color = SoftGold) }
    if (model.storeBusy) LinearProgressIndicator(Modifier.fillMaxWidth())
    Button(onClick = { model.refresh(-1) }, enabled = !model.busy && !model.storeBusy) { Text("Refresh access") }
    if (billing != null && !ChaseAccessPolicy.internal(model.customer)) {
        if (model.customer?.isGold == false && model.mayBuy) {
            val offers = product?.subscriptionOfferDetails.orEmpty().filter {
                it.renewalLabel() != null
            }
            if (loading) Text("Checking Google Play prices…")
            else if (offers.isEmpty()) {
                Text("Google Play prices are unavailable.")
                TextButton(onClick = { attempt++ }) { Text("Retry prices") }
            }
            if (!loading && offers.isNotEmpty()) {
                Text("Each plan renews automatically at the price and interval shown until canceled. Cancel in Google Play before the next renewal to avoid another charge.")
            }
            offers.forEach { offer ->
                val price = offer.renewalLabel()
                if (!price.isNullOrBlank()) Button(onClick = {
                    product?.let { model.startPlayPurchase(activity, it, offer.basePlanId) }
                }, enabled = !model.busy && !model.storeBusy) {
                    Text("Gold " + offer.basePlanId.replaceFirstChar { it.uppercase() } + " " + price)
                }
            }
        }
        if (!model.mayBuy && model.customer?.isGold == false && !model.storeBusy) {
            TextButton(onClick = model::checkPurchaseAccess, enabled = !model.busy) { Text("Retry verification") }
        }
        TextButton(onClick = model::restorePlay, enabled = !model.storeBusy && !model.busy) {
            Text("Restore Google Play purchase")
        }
    } else if (!BuildConfig.PLAY_PURCHASES_ENABLED) Text("Google Play purchases and restoration are unavailable in this build. Refresh access to check an existing subscription.")
    if (!ChaseAccessPolicy.internal(model.customer)) {
        var unavailable by remember { mutableStateOf(false) }
        TextButton(onClick = {
            val url = Uri.parse("https://play.google.com/store/account/subscriptions")
            try { activity.startActivity(Intent(Intent.ACTION_VIEW, url)) }
            catch (_: android.content.ActivityNotFoundException) { unavailable = true }
        }) { Text("Manage or cancel Google Play subscriptions") }
        if (unavailable) Text("Open Google Play and select Payments & subscriptions, then Subscriptions.")
    }
    Text("Automated trading remains disabled.", color = Warning)
    TextButton(onClick = {
        activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://otisexecutionsystems.com/privacy")))
    }) { Text("Privacy policy") }
    TextButton(onClick = { confirmDelete = true }) { Text("Delete ChaseINGreen account") }
    }
    if (confirmDelete) AlertDialog(onDismissRequest = { confirmDelete = false },
        title = { Text("Delete account?") },
        text = { Text("Deleting your ChaseINGreen account does not cancel store subscriptions. Cancel them in the store first to avoid renewal charges. Account deletion is permanent. Your identity-provider login may remain.") },
        confirmButton = { TextButton(onClick = { confirmDelete = false; model.deleteAccount() }) { Text("Delete permanently") } },
        dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text("Cancel") } })
}
