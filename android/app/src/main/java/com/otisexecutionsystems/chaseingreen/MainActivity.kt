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
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.Alignment
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.sp
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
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
import kotlinx.coroutines.launch
import java.text.NumberFormat

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { ChaseTheme { ChaseScreen(this) } }
    }
}

private val Gold = Color(0xFFDBA640)
private val SoftGold = Color(0xFFFAD67A)
private val Black = Color(0xFF060609)
private val Surface = Color(0xFF1A1A21)

@Composable
private fun ChaseTheme(content: @Composable () -> Unit) {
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
    var customer by mutableStateOf<Customer?>(null)
        private set
    var portfolio by mutableStateOf<Portfolio?>(null)
        private set
    var watchlists by mutableStateOf<List<Watchlist>?>(null)
        private set
    var brokers by mutableStateOf<List<BrokerAccount>?>(null)
        private set
    var busy by mutableStateOf(false)
        private set
    var message by mutableStateOf<String?>(null)
        private set
    val authConfigured get() = auth != null
    val hasSession get() = customer != null

    fun syncPlayPurchase(purchaseToken: String) = run {
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        if (api.syncPlayPurchase(token, purchaseToken)) {
            customer = api.me(token)
            message = "Google Play subscription verified."
        } else message = "Purchase is not eligible for Gold access."
    }

    fun startPlayPurchase(activity: Activity, gateway: GoldBillingGateway,
                          product: ProductDetails, basePlanId: String) = run {
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        val accountId = api.playAccountId(token)
        if (!gateway.launch(activity, product, basePlanId, accountId))
            message = "Google Play purchasing is not available yet."
    }

    fun deleteAccount() = run {
        val token = credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()
        if (api.deleteAccount(token)) {
            credentials?.clearCredentials()
            clear()
            message = "ChaseINGreen account deleted."
        }
    }

    init { if (credentials?.hasValidCredentials() == true) refresh(0) }

    fun login(context: Context) {
        val account = auth ?: return
        run {
            val result = WebAuthProvider.login(account)
                .withScheme(BuildConfig.APPLICATION_ID)
                .withAudience(BuildConfig.AUTH_AUDIENCE)
                .withScope("openid profile email offline_access")
                .await(context)
            if (!tokenAudienceMatches(result.accessToken)) throw Unauthorized()
            credentials!!.saveCredentials(result)
            load(0, result.accessToken)
        }
    }

    fun logout(context: Context) {
        if (busy) return
        credentials?.clearCredentials()
        clear()
        val account = auth ?: return
        run { WebAuthProvider.logout(account).withScheme(BuildConfig.APPLICATION_ID).await(context) }
    }

    fun refresh(tab: Int) = run { load(tab, credentials?.awaitCredentials()?.accessToken ?: throw Unauthorized()) }

    private suspend fun load(tab: Int, token: String) {
        if (!tokenAudienceMatches(token)) throw Unauthorized()
        // Every tab uses the same Auth0 subject and the existing owner-scoped backend.
        if (customer == null || tab == 0) customer = api.me(token)
        if (customer?.isBanned == true) throw Unauthorized()
        when (tab) {
            0 -> portfolio = api.portfolio(token)
            1 -> watchlists = api.watchlists(token)
            2 -> brokers = api.brokerAccounts(token)
        }
    }

    private fun clear() {
        customer = null
        portfolio = null
        watchlists = null
        brokers = null
    }

    private fun run(action: suspend () -> Unit) {
        if (busy) return
        busy = true
        message = null
        viewModelScope.launch {
            try { action() }
            catch (cancelled: CancellationException) { throw cancelled }
            catch (_: Unauthorized) {
                credentials?.clearCredentials()
                clear()
                message = "Session expired. Sign in again."
            }
            catch (e: AuthenticationException) {
                message = if (BuildConfig.DEBUG) "Auth0 ${e.getCode()}: ${e.getDescription().take(140)}"
                    else "Secure sign-in could not complete. Try again."
            }
            catch (_: Exception) { message = "Unable to load this view. Try again." }
            finally { busy = false }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ChaseScreen(context: Context, model: ChaseModel = viewModel()) {
    var tab by remember { mutableIntStateOf(0) }
    val billing = remember { GoldBillingGateway(context) { purchaseToken -> model.syncPlayPurchase(purchaseToken) } }
    DisposableEffect(billing) { onDispose { billing.close() } }
    val labels = listOf("Trade Home", "Watchlists", "Broker Room", "Account", "Gold")
    Scaffold(topBar = { if (model.hasSession) TopAppBar(title = { Text("ChaseINGreen", color = SoftGold, fontWeight = FontWeight.Black) },
        actions = { if (model.hasSession) TextButton(onClick = { model.logout(context) }) { Text("Log out") } }) },
        bottomBar = { if (model.hasSession) NavigationBar {
            labels.forEachIndexed { index, title ->
                NavigationBarItem(selected = tab == index, onClick = {
                    tab = index
                    if (index < 3) model.refresh(index)
                }, label = { Text(title) }, icon = { Text(if (index == tab) "◆" else "◇") })
            }
        } }) { padding ->
        Column(Modifier.fillMaxSize().padding(padding).background(Brush.linearGradient(listOf(Black, Color(0xFF0E0E13), Color(0xFF1A1306))))) {
            if (!model.hasSession) {
                LoginScreen(context, model)
            } else {
                Column(Modifier.fillMaxSize().padding(16.dp)) {
                when (tab) {
                    0 -> Dashboard(model)
                    1 -> Watchlists(model)
                    2 -> BrokerRoom(model)
                    3 -> AccountScreen(model, context)
                    4 -> GoldAccess(context as Activity, model, billing)
                }
                }
            }
            if (model.busy) LinearProgressIndicator(Modifier.fillMaxWidth())
            model.message?.let { Text(it, color = MaterialTheme.colorScheme.error) }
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
            Image(painterResource(R.drawable.chase_icon), null, Modifier.size(34.dp).clip(RoundedCornerShape(8.dp)))
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text("Otis Execution Systems", color = SoftGold, fontSize = 14.sp, fontWeight = FontWeight.Black)
                Text("OES Secure Access", color = Color.White.copy(alpha = 0.86f), fontSize = 12.sp)
            }
            Text("♢", color = Gold, fontSize = 22.sp)
        }
        Spacer(Modifier.height(16.dp))
        Image(
            painterResource(R.drawable.chase_icon), "ChaseINGreen mark",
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
        model.message?.let { Text(it, color = Color(0xFFFF8585), textAlign = TextAlign.Center) }
        if (!model.authConfigured) Text("Android secure access setup is in progress.", color = SoftGold, textAlign = TextAlign.Center)
        Text("An Otis Execution Systems product.", color = Color.White.copy(alpha = 0.72f), fontSize = 13.sp)
        Text("Cleaner context before every trade decision.", color = Color.White.copy(alpha = 0.58f), fontSize = 13.sp, textAlign = TextAlign.Center)
    }
}

private fun money(value: Double): String = NumberFormat.getCurrencyInstance().format(value)

@Composable
private fun ChaseCard(content: @Composable ColumnScope.() -> Unit) {
    Column(
        Modifier.fillMaxWidth().padding(vertical = 5.dp)
            .clip(RoundedCornerShape(22.dp))
            .background(Brush.linearGradient(listOf(Color.White.copy(alpha = 0.13f), Surface, Gold.copy(alpha = 0.08f))))
            .border(1.dp, Gold.copy(alpha = 0.42f), RoundedCornerShape(22.dp))
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp), content = content
    )
}

@Composable
private fun Dashboard(model: ChaseModel) {
    val snapshot = model.portfolio
    LazyColumn(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        item {
            ChaseCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Image(painterResource(R.drawable.chase_icon), "ChaseINGreen mark", Modifier.size(64.dp).clip(RoundedCornerShape(18.dp)))
                    Spacer(Modifier.width(14.dp))
                    Column {
                        Text("ChaseINGreen", color = SoftGold, fontSize = 26.sp, fontWeight = FontWeight.Black)
                        Text("Trade smarter. Protect profits.", color = Color.White.copy(alpha = 0.86f))
                    }
                }
            }
            Text("Trade Home", color = SoftGold, fontSize = 23.sp, fontWeight = FontWeight.Bold)
        }
        item {
            Text("Portfolio Overview", color = SoftGold, fontSize = 19.sp, fontWeight = FontWeight.Bold)
            ChaseCard {
                if (snapshot == null) Text("Loading account summary…") else {
                    Text("Total Equity", color = Color.White.copy(alpha = 0.72f))
                    Text(money(snapshot.equity), color = Color.White, fontSize = 30.sp, fontWeight = FontWeight.Black)
                    Text("Cash ${money(snapshot.cash)}   •   Today ${money(snapshot.dailyPnl)}", color = SoftGold)
                    if (snapshot.summary.isNotBlank()) Text(snapshot.summary, color = Color.White.copy(alpha = 0.86f))
                }
            }
        }
        item { Text("Grouped Accounts", color = SoftGold, fontSize = 19.sp, fontWeight = FontWeight.Bold) }
        if (snapshot != null) {
            if (snapshot.accounts.isEmpty()) item { ChaseCard { Text("No connected account values are available.") } }
            items(snapshot.accounts) { account ->
                ChaseCard {
                    Text("${account.broker} — ${account.name ?: account.nativeId}", fontWeight = FontWeight.Bold)
                    Text("${account.group}   •   ${account.nativeId}", color = Color.White.copy(alpha = 0.72f))
                    Text(money(account.equity), color = SoftGold, fontSize = 21.sp, fontWeight = FontWeight.Bold)
                }
            }
        }
        item {
            Text("Selected Watchlist", color = SoftGold, fontSize = 19.sp, fontWeight = FontWeight.Bold)
            ChaseCard {
                val selected = model.watchlists?.firstOrNull()
                Text(selected?.title ?: "Open Watchlists to view your symbols", fontWeight = FontWeight.Bold)
                selected?.symbols?.take(8)?.let { Text(it.joinToString("   "), color = SoftGold) }
            }
            Text("Trade alerts, live quotes and open-trade actions require separate verified Android integration.", color = Color.White.copy(alpha = 0.58f), fontSize = 12.sp)
        }
    }
}

@Composable
private fun AccountScreen(model: ChaseModel, context: Context) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("Account & Settings", color = SoftGold, fontSize = 23.sp, fontWeight = FontWeight.Bold)
        ChaseCard {
            Text("Signed in to ChaseINGreen", fontWeight = FontWeight.Bold)
            Text(model.customer?.email ?: "Email unavailable")
            Text("Plan: ${model.customer?.plan ?: "Unknown"}", color = SoftGold)
        }
        Button(onClick = { model.logout(context) }, enabled = !model.busy) { Text("Logout") }
    }
}

@Composable
private fun Watchlists(model: ChaseModel) {
    Text("Watchlist", style = MaterialTheme.typography.headlineSmall, color = Gold)
    Text("Your existing ChaseINGreen watchlists")
    val lists = model.watchlists
    if (lists == null) Text("Loading…") else if (lists.isEmpty()) Text("No watchlists yet")
    else LazyColumn { items(lists) { list ->
        Card(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
            Column(Modifier.padding(12.dp)) {
                Text(list.title, color = Gold)
                Text(list.symbols.joinToString(" · "))
            }
        }
    } }
}

@Composable
private fun BrokerRoom(model: ChaseModel) {
    Text("Broker Room", style = MaterialTheme.typography.headlineSmall, color = Gold)
    Text("Read-only connected account status")
    val accounts = model.brokers
    if (accounts == null) Text("Loading…") else if (accounts.isEmpty()) Text("No active broker accounts")
    else LazyColumn { items(accounts) { account ->
        Card(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
            Column(Modifier.padding(12.dp)) {
                Text("${account.broker} · ${account.name}", color = Gold)
                Text("Connection: ${account.status} · Data: ${account.dataState}")
            }
        }
    } }
}

@Composable
private fun GoldAccess(activity: Activity, model: ChaseModel, billing: GoldBillingGateway) {
    var product by remember { mutableStateOf<ProductDetails?>(null) }
    var confirmDelete by remember { mutableStateOf(false) }
    LaunchedEffect(BuildConfig.PLAY_PURCHASES_ENABLED, BuildConfig.GOLD_PRODUCT_ID) {
        if (BuildConfig.PLAY_PURCHASES_ENABLED) billing.queryProduct { product = it }
    }
    Text("ChaseINGreen Gold", style = MaterialTheme.typography.headlineSmall, color = Gold)
    Text("Current server access: ${if (model.customer?.isGold == true) "Gold" else "Free"}")
    if (BuildConfig.PLAY_PURCHASES_ENABLED && product != null) {
        for (plan in listOf("monthly", "yearly")) {
            val offer = product!!.subscriptionOfferDetails.orEmpty()
                .firstOrNull { it.basePlanId == plan && it.offerId == null }
            if (offer != null) {
                val price = offer.pricingPhases.pricingPhaseList.lastOrNull()?.formattedPrice ?: ""
                Button(onClick = { model.startPlayPurchase(activity, billing, product!!, plan) },
                    enabled = !model.busy) { Text("Gold ${plan.replaceFirstChar { it.uppercase() }} $price") }
            }
        }
        TextButton(onClick = { billing.restore() }) { Text("Restore Google Play purchase") }
    } else Text("Google Play purchasing is being prepared. Gold access is granted only after server verification.")
    Text("Automated trading remains disabled.")
    TextButton(onClick = {
        activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://otisexecutionsystems.com/privacy")))
    }) { Text("Privacy policy") }
    TextButton(onClick = { confirmDelete = true }) { Text("Delete ChaseINGreen account") }
    if (confirmDelete) AlertDialog(onDismissRequest = { confirmDelete = false },
        title = { Text("Delete account?") },
        text = { Text("This permanently removes your ChaseINGreen application account and associated data. Your identity-provider login may still exist.") },
        confirmButton = { TextButton(onClick = { confirmDelete = false; model.deleteAccount() }) { Text("Delete permanently") } },
        dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text("Cancel") } })
}
