package com.otisexecutionsystems.chaseingreen

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import java.util.Currency
import java.text.NumberFormat
import org.json.JSONObject

private val roomGold = Color(0xFFDBA640)
private val roomBlack = Color(0xFF080911)
internal fun accountMoney(value: Double?, currency: String?): String {
    if (value == null || currency == null) return "Unavailable"
    return runCatching {
        NumberFormat.getCurrencyInstance().apply { this.currency = Currency.getInstance(currency) }.format(value) + " $currency"
    }.getOrElse { "Unavailable" }
}
internal fun roomAccountLabel(account: BrokerAccount): String {
    val name = safeAccountLabel(account.displayName ?: account.name)
    val lastFour = account.accountId?.takeLast(4)?.takeIf { it.length == 4 && it.all(Char::isDigit) }
    return if (lastFour == null || name.contains(lastFour)) name else "$name · ••••$lastFour"
}

internal enum class RoomBroker(val title: String, val glyph: String, val scope: String,
    val headline: String, val accent: Color) {
    KRAKEN("Kraken", "K", "Digital assets", "The current\nin motion.", Color(0xFFBAABFF)),
    AQUA("Aqua / MatchTrader", "A", "Account-specific trading", "Find your\nflow.", Color(0xFF8CF7EB)),
    IBKR("IBKR", "I", "Brokerage", "Room to\ndecide.", Color(0xFFFFABA3)),
    ROBINHOOD("Robinhood Crypto", "R", "Crypto scope only", "Crypto in\nview.", Color(0xFFB3EF91));

    fun matches(value: String): Boolean = when (this) {
        KRAKEN -> value.contains("kraken", true)
        AQUA -> value.contains("aqua", true) || value.contains("match", true)
        IBKR -> value.contains("ibkr", true) || value.contains("interactive", true)
        ROBINHOOD -> value.contains("robinhood", true)
    }
}

internal fun roomAccounts(all: List<BrokerAccount>, room: RoomBroker, includeHistorical: Boolean): List<BrokerAccount> =
    all.filter { room.matches(it.broker) && (includeHistorical ||
        (it.isActive && !it.participation.equals("ignored", true) &&
            it.accountStatus?.lowercase() !in setOf("deleted", "revoked", "closed")) || it.sourceMode == "manual") }
        .distinctBy { it.id }

internal fun groupRoomAccounts(accounts: List<BrokerAccount>, groups: Map<String, String>, selected: String): List<BrokerAccount> =
    if (selected == "All groups") accounts else accounts.filter { groups[it.id] == selected }

@Composable
internal fun BrokerRoomCarousel(model: ChaseModel, navigate: (ChaseDestination) -> Unit) {
    if (!ChaseAccessPolicy.brokerRoom(model.customer)) {
        Text("Workspace unavailable", color = Color(0xFFFFB067))
        return
    }
    val rooms = RoomBroker.entries
    val context = LocalContext.current
    val ownerKey = model.customer?.userId.orEmpty()
    val prefs = remember(ownerKey) { if (ownerKey.isBlank()) null else context.getSharedPreferences("workspace.account-groups.$ownerKey", 0) }
    val groups = remember(ownerKey) { mutableStateMapOf<String, String>().apply {
        runCatching { JSONObject(prefs?.getString("groups", "{}") ?: "{}").let { saved ->
            saved.keys().forEach { id -> put(id, saved.optString(id)) }
        } }
    } }
    val pager = rememberPagerState(pageCount = { rooms.size })
    val scope = rememberCoroutineScope()
    var expanded by remember { mutableStateOf(false) }
    var includeHistorical by remember { mutableStateOf(false) }
    var selectedGroup by remember(ownerKey) { mutableStateOf("All groups") }
    val selectedByRoom = remember { mutableStateMapOf<RoomBroker, String>() }
    LaunchedEffect(model.customer?.userId) { selectedByRoom.clear(); expanded = false }
    LaunchedEffect(pager.currentPage) { expanded = false }
    Column(Modifier.fillMaxSize().background(roomBlack).verticalScroll(rememberScrollState()),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
        if (!expanded) {
            Text("THE BROKER ROOM", color = rooms[pager.currentPage].accent, fontSize = 12.sp,
                fontWeight = FontWeight.Bold, letterSpacing = 3.sp, modifier = Modifier.padding(top = 14.dp))
            Text("Choose your vantage point.", color = Color.White, fontSize = 29.sp,
                fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
            Text("Move through the room. Tap the closest surface to step inside.",
                color = Color.White.copy(alpha = 0.65f), fontSize = 12.sp, textAlign = TextAlign.Center)
        }
        HorizontalPager(state = pager, modifier = Modifier.fillMaxWidth().height(if (expanded) 650.dp else 410.dp),
            contentPadding = PaddingValues(horizontal = if (expanded) 12.dp else 42.dp),
            pageSpacing = 12.dp, userScrollEnabled = !expanded) { page ->
            val room = rooms[page]
            val visible = groupRoomAccounts(roomAccounts(model.brokers.orEmpty(), room, includeHistorical), groups, selectedGroup)
            val current = selectedByRoom[room]
            val chosen = visible.firstOrNull { it.id == current }
            val front = pager.currentPage == page
            Column(Modifier.fillMaxSize().clip(RoundedCornerShape(25.dp))
                .background(Brush.linearGradient(listOf(Color(0xFF19202B), room.accent.copy(alpha = 0.13f), roomBlack)))
                .border(1.dp, Color.White.copy(alpha = 0.27f), RoundedCornerShape(25.dp))
                .clickable(enabled = front && !expanded) { expanded = true }
                .then(if (expanded) Modifier.verticalScroll(rememberScrollState()) else Modifier)
                .padding(20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(room.glyph, color = roomBlack, fontWeight = FontWeight.Bold,
                        modifier = Modifier.clip(RoundedCornerShape(11.dp)).background(room.accent)
                            .padding(horizontal = 10.dp, vertical = 5.dp))
                    Spacer(Modifier.width(9.dp))
                    Text(room.title, color = Color.White, fontSize = 17.sp, fontWeight = FontWeight.Bold,
                        modifier = Modifier.weight(1f))
                    Text("%02d / %02d".format(page + 1, rooms.size), color = Color.LightGray, fontSize = 10.sp)
                }
                Box(Modifier.fillMaxWidth().height(if (expanded) 95.dp else 135.dp), contentAlignment = Alignment.Center) {
                    Canvas(Modifier.size(125.dp)) {
                        drawCircle(room.accent.copy(alpha = 0.23f), radius = size.minDimension * 0.48f)
                        drawCircle(room.accent.copy(alpha = 0.5f), radius = size.minDimension * 0.43f,
                            style = androidx.compose.ui.graphics.drawscope.Stroke(width = 1.dp.toPx()))
                    }
                    Text(room.glyph, color = room.accent, fontSize = 62.sp, fontWeight = FontWeight.Medium)
                }
                Text(room.scope.uppercase(), color = room.accent, fontSize = 10.sp,
                    fontWeight = FontWeight.Bold, letterSpacing = 1.5.sp)
                Text(room.headline, color = Color.White, fontSize = if (expanded) 34.sp else 28.sp,
                    lineHeight = 36.sp, fontWeight = FontWeight.Medium)
                HorizontalDivider(color = Color.White.copy(alpha = 0.2f))
                if (expanded && front) {
                    TextButton(onClick = { expanded = false }) { Text("‹ Back to room", color = room.accent) }
                    Row(horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                        FilterChip(selected = !includeHistorical, onClick = { includeHistorical = false }, label = { Text("Active") })
                        FilterChip(selected = includeHistorical, onClick = { includeHistorical = true }, label = { Text("All") })
                    }
                    val groupNames = groups.values.filter { it.isNotBlank() }.distinct().sorted()
                    if (groupNames.isNotEmpty()) {
                        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            (listOf("All groups") + groupNames).forEach { name ->
                                FilterChip(selected = selectedGroup == name, onClick = { selectedGroup = name },
                                    label = { Text(name) })
                            }
                        }
                    }
                    if (visible.isEmpty()) Text("No accounts in this view. Use All to review saved records.", color = Color.LightGray)
                    else {
                        var menu by remember(room) { mutableStateOf(false) }
                        val retained = chosen ?: visible.singleOrNull()
                        Box {
                            OutlinedButton(onClick = { menu = true }) {
                                Text(retained?.let(::roomAccountLabel) ?: "Choose an account", color = room.accent)
                            }
                            DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                                visible.forEach { account ->
                                    DropdownMenuItem(text = { Text(roomAccountLabel(account)) },
                                        onClick = { selectedByRoom[room] = account.id; menu = false })
                                }
                            }
                        }
                        if (retained == null && visible.size > 1)
                            Text("Select an account to view its own positions and balances.", color = Color.LightGray)
                        retained?.let { account ->
                            AccountRoomDetail(account, room, model.openTrades.orEmpty())
                            TextButton(onClick = {
                                model.setCalendarScope(account.id)
                                navigate(ChaseDestination.CALENDAR)
                            }) { Text("History · Trading Calendar", color = room.accent) }
                            var editing by remember(account.id) { mutableStateOf(false) }
                            var groupDraft by remember(account.id) { mutableStateOf(groups[account.id].orEmpty()) }
                            TextButton(onClick = { groupDraft = groups[account.id].orEmpty(); editing = !editing }) {
                                Text("Name & group", color = room.accent)
                            }
                            if (editing) {
                                OutlinedTextField(groupDraft, { groupDraft = it.take(80) }, label = { Text("Workspace group") },
                                    singleLine = true)
                                TextButton(onClick = {
                                    val clean = groupDraft.trim().take(80)
                                    if (clean.isEmpty()) groups.remove(account.id) else groups[account.id] = clean
                                    val saved = JSONObject(); groups.forEach { (id, name) -> saved.put(id, name) }
                                    prefs?.edit()?.putString("groups", saved.toString())?.apply()
                                    editing = false
                                }) { Text("Save group", color = room.accent) }
                            }
                        }
                    }
                } else Text(if (model.brokers == null) "Loading account evidence" else if (visible.isEmpty())
                    "Account evidence unavailable" else "${visible.size} retained account${if (visible.size == 1) "" else "s"} · status inside",
                    color = Color.White.copy(alpha = 0.75f), fontSize = 12.sp)
            }
        }
        if (!expanded) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                TextButton(onClick = { scope.launch { pager.animateScrollToPage((pager.currentPage - 1 + rooms.size) % rooms.size) } }) {
                    Text("←", color = Color.White, fontSize = 22.sp)
                }
                rooms.indices.forEach { index ->
                    Box(Modifier.size(width = if (index == pager.currentPage) 22.dp else 6.dp, height = 6.dp)
                        .clip(CircleShape).background(if (index == pager.currentPage) rooms[index].accent else Color.Gray))
                }
                TextButton(onClick = { scope.launch { pager.animateScrollToPage((pager.currentPage + 1) % rooms.size) } }) {
                    Text("→", color = Color.White, fontSize = 22.sp)
                }
            }
            Text("SWIPE TO ROTATE · TAP THE CLOSEST SURFACE", color = Color.LightGray, fontSize = 10.sp,
                letterSpacing = 1.sp)
        }
        TextButton(onClick = { model.refresh(3) }, enabled = !model.busy) {
            Text("Refresh retained account evidence", color = rooms[pager.currentPage].accent)
        }
    }
}

@Composable
private fun AccountRoomDetail(account: BrokerAccount, room: RoomBroker, trades: List<OpenTrade>) {
    val positions = trades.filter { it.brokerAccountId == account.id && showsPositionSnapshot(it) }
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(5.dp)) {
        Text(roomAccountLabel(account), color = room.accent,
            fontSize = 20.sp, fontWeight = FontWeight.Bold)
        Text("${account.accountMode ?: account.sourceMode ?: "Account mode unknown"} · ${account.accountType ?: "type unknown"}", color = Color.LightGray)
        Text("${account.accountStatus ?: account.status} · ${account.dataState}",
            color = if (account.stale || account.dataState.contains("stale", true)) Color(0xFFFFB067) else Color.White)
        Text(if (account.stale) "Last-known equity: ${accountMoney(account.equity, account.currency)}"
            else "Equity: ${accountMoney(account.equity, account.currency)}")
        Text("Positions: ${account.positionsCount ?: "unknown"}", color = Color.LightGray)
        Text("Observed: ${account.lastSync ?: account.lastManualUpdate ?: "time unavailable"}", color = Color.LightGray, fontSize = 12.sp)
        if (positions.isNotEmpty()) {
            HorizontalDivider(color = room.accent.copy(alpha = 0.35f))
            positions.forEach { position ->
                Text("${position.symbol} · ${position.direction.uppercase()}", color = room.accent, fontSize = 12.sp)
                Text("Quantity ${position.quantity ?: "unknown"} · ${if (position.brokerConfirmed && position.freshness.equals("fresh", true)) accountMoney(position.unrealizedPnl, position.currency) else "P/L unavailable"}", color = Color.LightGray, fontSize = 11.sp)
            }
        }
        if (account.participation == "ignored" || !account.isActive)
            Text("Historical / inactive record", color = Color(0xFFFFB067), fontSize = 12.sp)
        if (room == RoomBroker.ROBINHOOD)
            Text("Crypto scope only. Empty crypto holdings do not describe the full Robinhood portfolio.", color = Color.LightGray, fontSize = 12.sp)
    }
}
