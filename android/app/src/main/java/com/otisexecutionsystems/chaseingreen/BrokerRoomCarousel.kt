package com.otisexecutionsystems.chaseingreen

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.horizontalScroll
import androidx.compose.animation.core.*
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.zIndex
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.semantics.*
import androidx.activity.compose.BackHandler
import kotlin.math.abs
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.repeatOnLifecycle
import kotlinx.coroutines.delay
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.util.Currency
import java.text.NumberFormat
import org.json.JSONObject

private val roomGold = Color(0xFFDBA640)
private val roomBlack = Color(0xFF080911)
private val formatters = ThreadLocal.withInitial {
    mutableMapOf<Pair<java.util.Locale, String>, NumberFormat>()
}

internal fun accountMoney(value: Double?, currency: String?): String {
    if (value == null || !value.isFinite() || currency == null) return "Unavailable"
    return runCatching {
        val locale = java.util.Locale.getDefault(java.util.Locale.Category.FORMAT)
        formatters.get()!!.getOrPut(locale to currency) {
            NumberFormat.getCurrencyInstance(locale).apply { this.currency = Currency.getInstance(currency) }
        }.format(value) + " $currency"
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
        AQUA -> !value.contains("perp", true) && (value.contains("aqua", true) || value.contains("match", true))
        IBKR -> value.contains("ibkr", true) || value.contains("interactive", true)
        ROBINHOOD -> value.contains("robinhood", true)
    }
}

internal fun roomAccounts(all: List<BrokerAccount>, room: RoomBroker, includeHistorical: Boolean): List<BrokerAccount> =
    (if (includeHistorical) all.distinctBy { it.id } else accountPages(all, false))
        .filter { room.matches(it.broker) }

internal fun groupRoomAccounts(accounts: List<BrokerAccount>, groups: Map<String, String>, selected: String): List<BrokerAccount> =
    if (selected == "All groups") accounts else accounts.filter { groups[it.id] == selected }

@Composable
private fun RoomAtmosphere(accent: Color) {
    Canvas(Modifier.fillMaxSize().background(Color(0xFF060911))) {
        val w = size.width
        val h = size.height
        drawRect(Brush.radialGradient(listOf(accent.copy(.38f), accent.copy(.12f), Color.Transparent),
            Offset(w / 2, h * .35f), h * .65f))
        for ((horizontal, vertical, opacity) in listOf(Triple(16,25,.2f), Triple(35,45,.1f))) {
            val x = horizontal.dp.toPx()
            val y = vertical.dp.toPx()
            val r = minOf(w / 2 - x, (h - 2 * y) * .6f).coerceAtLeast(0f)
            val arch = Path().apply {
                moveTo(x, h - y)
                lineTo(x, y + r)
                arcTo(Rect(x, y, x + r*2, y + r*2), 180f, 90f, false)
                lineTo(w-x-r,y)
                arcTo(Rect(w-x-2*r, y, w-x, y+2*r), 270f, 90f, false)
                lineTo(w-x,h-y)
            }
            drawPath(arch, accent.copy(opacity), style = Stroke(1.dp.toPx()))
        }
        val horizon = h * .77f
        for (i in -5..5) drawLine(accent.copy(.1f), Offset(w/2+i*25.dp.toPx(),horizon),
            Offset(w/2+i*140.dp.toPx(),h), .5.dp.toPx())
        for (f in listOf(0f,.1f,.25f,.48f,.75f,1f)) {
            val y = horizon + (h-horizon)*f
            drawLine(accent.copy(.1f), Offset(0f,y), Offset(w,y), .5.dp.toPx())
        }
    }
}

@Composable
private fun RoomOrb(room: RoomBroker, height: androidx.compose.ui.unit.Dp) {
    Box(Modifier.fillMaxWidth().height(height), contentAlignment = Alignment.Center) {
        Canvas(Modifier.requiredSize(140.dp)) {
            val a = room.accent
            drawCircle(Brush.radialGradient(listOf(a.copy(.23f), Color.Transparent), radius = 85.dp.toPx()))
            drawCircle(a.copy(.5f), style = Stroke(1.dp.toPx()))
            fun ring(width: Int, height: Int, degrees: Float) {
                val axes = Size(width.dp.toPx(), height.dp.toPx())
                rotate(degrees) {
                    drawOval(a.copy(.3f), Offset(center.x-axes.width/2, center.y-axes.height/2),
                        axes, style = Stroke(1.dp.toPx()))
                }
            }
            ring(65,155,-23f)
            ring(175,60,-30f)
        }
        Text(room.glyph, color = room.accent, fontSize = 66.sp, fontWeight = FontWeight.Medium)
    }
}

private val roomCurve = CubicBezierEasing(.18f,.8f,.16f,1f)

@Composable
internal fun BrokerRoomCarousel(model: ChaseModel, navigate: (ChaseDestination) -> Unit) {
    if (!ChaseAccessPolicy.brokerRoom(model.customer)) return
    val rooms = RoomBroker.entries
    val owner = model.customer?.userId ?: return
    val context = LocalContext.current
    val prefs = remember(owner) { context.getSharedPreferences("workspace.account-groups.$owner", 0) }
    val groups = remember(owner) { mutableStateMapOf<String, String>() }
    var groupsLoaded by remember(owner) { mutableStateOf(false) }
    LaunchedEffect(owner) {
        val saved = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
            runCatching {
                val json = JSONObject(prefs.getString("groups", "{}") ?: "{}")
                json.keys().asSequence().associateWith { json.optString(it) }
            }.getOrNull()
        }
        if (saved != null) { groups.putAll(saved); groupsLoaded = true }
    }
    val entering = remember(owner) { model.enterAccount }
    LaunchedEffect(owner) { model.enterAccount = null }
    var turn by rememberSaveable(owner) { mutableIntStateOf(rooms.indexOfFirst {
        it.matches(model.selectedBroker?.broker.orEmpty())
    }.coerceAtLeast(0)) }
    var expanded by rememberSaveable(owner) { mutableStateOf(entering != null) }
    val lifecycle = (context as androidx.activity.ComponentActivity).lifecycle
    LaunchedEffect(owner, lifecycle) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            while (true) {
                delay(30_000)
                if (!model.busy && model.accountsDue()) model.refresh(3)
            }
        }
    }
    LaunchedEffect(expanded) {
        if (expanded && model.accountsDue() && !model.busy) model.refresh(3)
    }
    val selected = Math.floorMod(turn, rooms.size)
    val broker = rooms[selected]
    // Prepare only the centered Kraken workspace after rotation settles. Clear the
    // preparation flag on entry so leaving always disposes forms and dialogs.
    var prepared by remember(turn) { mutableStateOf(false) }
    LaunchedEffect(turn, expanded) {
        prepared = false
        if (!expanded && broker == RoomBroker.KRAKEN) {
            delay(900)
            prepared = true
        }
    }
    val color = broker.accent
    val rotation = animateFloatAsState(turn.toFloat(), tween(850, easing = roomCurve), label = "Rotation")
    val depth = animateFloatAsState(if (expanded) 1f else 0f, tween(850, easing = roomCurve), label = "Enter room")
    BackHandler(enabled = expanded) { expanded = false }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        RoomAtmosphere(color)
        val w = maxWidth
        val h = maxHeight
        val cardHeight = maxOf(380.dp, h - 240.dp)
        val workspaceHeight = maxOf(300.dp, h - 12.dp)
        val stageHeight = if (expanded) workspaceHeight else cardHeight
        val cardWidth = minOf(280.dp, w * .72f)
        val heading = rememberScrollState()
        LaunchedEffect(expanded) { heading.scrollTo(0) }
        Column(Modifier.fillMaxSize().verticalScroll(heading, enabled = !expanded),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
            if (!expanded) Column(Modifier.padding(horizontal = 32.dp).padding(top = 16.dp),
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("THE BROKER ROOM", color = color, fontWeight = FontWeight.Bold, letterSpacing = 3.sp, fontSize = 11.sp)
                Text("Choose your vantage point.", color = Color.White, fontSize = 31.sp, lineHeight = 34.sp,
                    letterSpacing = (-1.4).sp, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
                Text("Move through the room. Tap the closest surface to step inside.",
                    color = Color.White.copy(.65f), fontSize = 12.sp, lineHeight = 16.sp, textAlign = TextAlign.Center)
            }
            Box(Modifier.fillMaxWidth().height(stageHeight).pointerInput(expanded) {
                if (!expanded) {
                    var delta = Offset.Zero
                    detectHorizontalDragGestures(onDragStart = { delta = Offset.Zero }, onDragEnd = {
                        if (abs(delta.x) >= 35.dp.toPx() && abs(delta.x) > abs(delta.y)*1.2f)
                            turn += if (delta.x < 0) 1 else -1
                    }) { change, _ -> delta += change.position - change.previousPosition }
                }
            }, contentAlignment = Alignment.Center) {
                rooms.forEachIndexed { index, room ->
                    val front = selected == index
                    val offset = Math.floorMod(index - selected + 2, 4) - 2
                    val entered = expanded && front
                    val cardShape = remember { RoundedCornerShape(25.dp) }
                    var filter by remember { mutableStateOf(RoomFilter.Active) }
                    var reviewKey by remember { mutableStateOf(entering?.takeIf { room.matches(it.broker) }) }
                    LaunchedEffect(model.selectedBroker) {
                        if (reviewKey != model.selectedBroker && reviewKey?.let { key ->
                            resolveSelection(filterRoom(model.brokers.orEmpty(), RoomFilter.Active), key)
                        } != null) reviewKey = null
                    }
                    val roster = remember(model.brokers, room) { model.brokers.orEmpty().filter { room.matches(it.broker) } }
                    val prepare = prepared && front && !entered && reviewKey == null
                    val faces = if (prepare) listOf(false, true) else listOf(entered)
                    faces.forEach { inside -> key(inside) {
                    val entries = remember(roster, inside, filter) { filterRoom(roster, if (inside) filter else RoomFilter.Active) }
                    val scroll = rememberScrollState()
                    val density = androidx.compose.ui.platform.LocalDensity.current
                    LaunchedEffect(inside, reviewKey) {
                        if (!inside) scroll.scrollTo(0)
                        else if (reviewKey != null) {
                            // Keep the chosen card and first details together on short screens.
                            val target = with(density) { 500.dp.roundToPx() }
                            if (scroll.value < target) scroll.animateScrollTo(target)
                        }
                    }
                    Column(Modifier.zIndex(if (front) 5f else 1f)
                        .layout { measurable, constraints ->
                            val hidden = inside && !entered
                            val size = if (inside) constraints.copy(maxHeight = workspaceHeight.roundToPx()) else constraints
                            val child = measurable.measure(size)
                            // No placement, drawing, focus or input for the prepared face.
                            if (hidden) layout(0, 0) {} else layout(child.width, child.height) { child.place(0, 0) }
                        }
                        // Fading neighbors keep their measured size and cached surface during entry.
                        .width(if (inside) w - 24.dp else cardWidth)
                        .height(if (inside) workspaceHeight else cardHeight)
                        .graphicsLayer {
                            // Cache the visible card during both rotation and entry, including its gradients.
                            compositingStrategy = CompositingStrategy.Offscreen
                            shadowElevation = 16.dp.toPx()
                            this.shape = cardShape
                            clip = true
                            val step = ((index - rotation.value + 2f) % 4f + 4f) % 4f - 2f
                            val distance = abs(step).coerceAtMost(1f)
                            transformOrigin = TransformOrigin(.5f, 1f)
                            val zoom = if (inside) depth.value else 1f
                            scaleX = (1f - .30f * distance) * (if (inside) .74f + .26f*zoom else 1f)
                            scaleY = (1f - .30f * distance) * (if (inside) .65f + .35f*zoom else 1f)
                            cameraDistance = size.width / .35f
                            rotationY = -20f * step
                            translationX = step * w.toPx() * .525f
                            translationY = -20.dp.toPx() * distance
                            alpha = (2f - abs(step)).coerceIn(0f,1f) * (1f - .1f * distance) *
                                (if (front) 1f else 1f - depth.value)
                        }
                        .background(room.accent.copy(.12f).compositeOver(Color(0xFF090B13)))
                        .background(Brush.linearGradient(listOf(Color.White.copy(.10f),Color.Transparent)))
                        .background(Brush.radialGradient(listOf(room.accent.copy(.15f),Color.Transparent),
                            center = Offset(Float.POSITIVE_INFINITY, 0f), radius = with(androidx.compose.ui.platform.LocalDensity.current) { 350.dp.toPx() }))
                        .border(1.dp, Color.White.copy(.27f), cardShape)
                        // The entry transform itself provides feedback. A ripple invalidates the
                        // entire cached surface on every frame of the expansion.
                        .clickable(interactionSource = remember { MutableInteractionSource() }, indication = null,
                            enabled = !expanded && abs(offset) <= 1) {
                            if (front) {
                                expanded = true
                            } else turn += offset
                        }
                        .verticalScroll(scroll, enabled = inside)
                        .padding(if (inside) 25.dp else 22.dp),
                        verticalArrangement = Arrangement.spacedBy(18.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Box(Modifier.size(33.dp).background(room.accent, RoundedCornerShape(11.dp)), contentAlignment = Alignment.Center) {
                                Text(room.glyph, color = Color.Black, fontWeight = FontWeight.Bold)
                            }
                            Text(room.title, Modifier.weight(1f), color = Color.White, fontSize = 17.sp,
                                lineHeight = 19.sp, fontWeight = FontWeight.Bold, maxLines = 2)
                            Text("%02d / %02d".format(index + 1, rooms.size), color = Color.White.copy(.5f), fontSize = 9.sp)
                        }
                        RoomOrb(room, if (inside) 190.dp else 135.dp)
                        Text(room.scope.uppercase(), color = room.accent, fontSize = 10.sp, lineHeight = 12.sp,
                            letterSpacing = 1.5.sp, fontWeight = FontWeight.Bold)
                        Text(room.headline, color = Color.White, fontSize = if (inside) 43.sp else 29.sp,
                            lineHeight = if (inside) 46.sp else 32.sp, letterSpacing = (-1.3).sp, fontWeight = FontWeight.Medium)
                        HorizontalDivider(color = Color.White.copy(.2f))
                        if (!inside) {
                            Row {
                                Text(if (model.brokers == null) (if (model.dashboardLoading || model.busy) "Loading accounts…" else "Account data unavailable") else
                                    entries.size.toString() + " active · status inside", Modifier.weight(1f),
                                    fontSize = 11.sp, color = Color.White.copy(.75f))
                                Text("↗", color = room.accent)
                            }
                        } else {
                            TextButton(onClick = { expanded = false }) { Text("‹ Back to room", color = room.accent) }
                            BrokerConnections(model, room)
                            var selectedGroup by remember { mutableStateOf("All groups") }
                            val activeAccounts = remember(roster) { filterRoom(roster, RoomFilter.Active) }
                            val visible = groupRoomAccounts(entries, groups, selectedGroup)
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                RoomFilter.entries.forEach { value ->
                                    FilterChip(filter == value, { filter = value; reviewKey = null }, { Text(value.name) })
                                }
                            }
                            val chosen = reviewKey
                            val account = resolveSelection(visible, chosen)
                            if (groups.isNotEmpty()) Row(Modifier.horizontalScroll(rememberScrollState())) {
                                (listOf("All groups") + groups.values.distinct().sorted()).forEach { name ->
                                    FilterChip(selectedGroup == name, { selectedGroup = name; reviewKey = null }, { Text(name) })
                                }
                            }
                            if (model.brokers == null) {
                                Text(if (model.dashboardLoading || model.busy) "Loading accounts…" else "Accounts unavailable. Refresh to retry.")
                            } else if (visible.isEmpty() && filter == RoomFilter.Active && roster.isNotEmpty()) {
                                Text("No active accounts. Choose All to review existing records.", color = Color.LightGray)
                            } else AccountDeck(visible, chosen ?: model.selectedBroker?.takeIf { key -> visible.any { it.key() == key } },
                                model, expanded = chosen, activeAccounts = activeAccounts, onBrowse = { reviewKey = null }) { choice ->
                                val active = resolveSelection(activeAccounts, choice)
                                if (active != null) model.selectBroker(choice)
                                reviewKey = choice
                            }
                            if (account != null) {
                                val active = resolveSelection(activeAccounts, account.key()) != null &&
                                    model.selectedBroker == account.key()
                                if (room == RoomBroker.AQUA && active && account.sourceMode != "manual") {
                                    androidx.compose.runtime.DisposableEffect(account.key()) {
                                        onDispose { if (model.reading == account.key()) model.stopPassiveRead() }
                                    }
                                    LaunchedEffect(account.key(), account.status, account.participation, model.reading, model.busy) {
                                        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
                                            while (true) {
                                                if (ChaseAccessPolicy.internal(model.customer) && !model.busy && model.reading == null) model.readAqua(account)
                                                delay(30_000)
                                            }
                                        }
                                    }
                                    AquaEvidence(model, account)
                                } else {
                                    AccountRoomDetail(account, room, if (active) model.scopedTrades() else emptyList())
                                    if (active && room == RoomBroker.ROBINHOOD) {
                                        val binding = discoverBinding(model.brokers.orEmpty(), account.key(), model.customer?.userId)
                                        if (binding?.key?.broker == "robinhood") {
                                            TextButton(enabled = !model.busy && model.reading == null,
                                                onClick = { model.syncRobinhood(binding) }) {
                                                Text("Sync selected Robinhood connection", color = room.accent)
                                            }
                                        }
                                    }
                                    if (active && room == RoomBroker.KRAKEN && account.krakenEligible(model.customer?.userId)) {
                                        TextButton(enabled = !model.busy && model.reading == null,
                                            onClick = { model.syncKraken(account) }) {
                                            Text("Sync selected Kraken connection", color = room.accent)
                                        }
                                    }
                                    Text("Reported pending orders · " + (account.pendingOrders?.toString() ?: "Unconfirmed"), color = room.accent)
                                }
                                if (active) Button(onClick = { navigate(ChaseDestination.NEW_TRADE) }) { Text("New Trade") }
                                TextButton(enabled = !model.busy, onClick = {
                                    model.setCalendarScope(account.id)
                                    navigate(ChaseDestination.CALENDAR)
                                }) { Text("History · Trading Calendar", color = room.accent) }
                            }
                            var records by remember(account?.key()) { mutableStateOf(false) }
                            TextButton(onClick = { records = !records }) {
                                Text("Account records & settings", color = room.accent)
                            }
                            if (records) ManualAccountForm(model, room.title)
                            if (records && account == null) Text("Tap an account to manage its record.")
                            if (records && account != null) {
                                Text(roomAccountLabel(account), color = room.accent)
                                Text("Participation · " + (account.participation ?: "Unknown"))
                                if (account.isActive && account.participation in listOf("active", "available")) {
                                    val next = if (account.participation == "active") "available" else "active"
                                    TextButton(enabled = !model.busy, onClick = {
                                        model.updateBroker { api, token -> api.participation(token, account.id, next) }
                                    }) { Text("Mark " + next) }
                                }
                                var confirmArchive by remember(account.key()) { mutableStateOf(false) }
                                val restore = account.participation == "ignored"
                                val action = if (restore) "Restore to workspace" else "Archive from workspace"
                                TextButton(onClick = { confirmArchive = true }, enabled = !model.busy) { Text(action) }
                                if (confirmArchive) AlertDialog(onDismissRequest = { confirmArchive = false },
                                    title = { Text(action) }, text = { Text(roomAccountLabel(account)) },
                                    dismissButton = { TextButton(onClick = { confirmArchive = false }) { Text("Cancel") } },
                                    confirmButton = { TextButton(onClick = {
                                        confirmArchive = false
                                        model.updateBroker { api, token -> api.participation(token, account.id, if (restore) "available" else "ignored") }
                                    }) { Text(action) } })
                                var draft by remember(account.id, groupsLoaded) { mutableStateOf(groups[account.id].orEmpty()) }
                                OutlinedTextField(draft, { draft = it.take(80) }, enabled = groupsLoaded, label = { Text("Workspace group") })
                                TextButton(enabled = groupsLoaded, onClick = {
                                    if (draft.isBlank()) groups.remove(account.id) else groups[account.id] = draft.trim()
                                    prefs.edit().putString("groups", JSONObject(groups.toMap()).toString()).apply()
                                }) { Text("Save group", color = room.accent) }
                            }
                            TextButton(enabled = !model.busy, onClick = { model.refresh(3) }) { Text("Refresh accounts") }
                        }
                    }
                    } }
                }
            }
            if (!expanded) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(25.dp)) {
                    fun buttonStyle() = Modifier.size(44.dp).background(Color.White.copy(.07f), CircleShape)
                        .border(1.dp, Color.White.copy(.25f), CircleShape)
                    IconButton(onClick = { turn-- }, modifier = buttonStyle().semantics { contentDescription = "Previous broker" }) { Text("←", fontSize = 22.sp) }
                    Canvas(Modifier.size(58.dp, 5.dp)) {
                        var left = 0f
                        rooms.indices.forEach { i ->
                            val step = abs(((i - rotation.value + 2f) % 4f + 4f) % 4f - 2f)
                            val weight = (1f - step).coerceIn(0f, 1f)
                            val width = (5 + 17 * weight).dp.toPx()
                            drawRoundRect(lerp(Color.White.copy(.3f), color, weight), Offset(left, 0f),
                                Size(width, 5.dp.toPx()), CornerRadius(3.dp.toPx()))
                            left += width + 7.dp.toPx()
                        }
                    }
                    IconButton(onClick = { turn++ }, modifier = buttonStyle().semantics { contentDescription = "Next broker" }) { Text("→", fontSize = 22.sp) }
                }
                Text("SWIPE TO ROTATE · TAP THE CLOSEST SURFACE", fontSize = 9.sp, color = Color.White.copy(.5f), letterSpacing = 1.1.sp)
            }
        }
    }
}

@Composable
private fun AccountRoomDetail(account: BrokerAccount, room: RoomBroker, trades: List<OpenTrade>) {
    val positions = trades.filter(::showsPositionSnapshot)
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(5.dp)) {
        Text(roomAccountLabel(account), color = room.accent,
            fontSize = 20.sp, fontWeight = FontWeight.Bold)
        Text("${account.accountMode ?: account.sourceMode ?: "Account mode unknown"} · ${account.accountType ?: "type unknown"}", color = Color.LightGray)
        Text("${account.accountStatus ?: account.status} · ${account.dataState}",
            color = if (account.stale || account.dataState.contains("stale", true)) Color(0xFFFFB067) else Color.White)
        Text((if (account.stale) "Stale observation" else "Last reported") + " · " +
            (account.snapshotAt ?: account.lastSync ?: account.lastManualUpdate ?: "Time unknown"),
            color = Color.LightGray, fontSize = 12.sp)
        Text(account.balanceLabel() + "  " + accountMoney(account.balance, account.currency))
        Text("Account equity  " + accountMoney(account.equity, account.currency))
        account.personalCash()?.let { Text("Personal cash  " + accountMoney(it, account.currency)) }
        account.buyingPower?.let { Text("Buying power  " + accountMoney(it, account.currency)) }
        Text("Reported positions · " + (account.positionsCount ?: "Unknown"), color = Color.LightGray)
        if (positions.isNotEmpty()) {
            HorizontalDivider(color = room.accent.copy(alpha = 0.35f))
            positions.forEach { position ->
                Text("${position.symbol} · ${position.direction.uppercase()}", color = room.accent, fontSize = 12.sp)
                Text("Quantity ${position.quantity ?: "unknown"} · ${if (position.brokerConfirmed && position.freshness.equals("fresh", true)) accountMoney(position.unrealizedPnl, position.currency) else "P/L unavailable"}", color = Color.LightGray, fontSize = 11.sp)
            }
        }
        if (account.participation == "ignored" || !account.isActive)
            Text("Historical / inactive record", color = Color(0xFFFFB067), fontSize = 12.sp)
        if (room == RoomBroker.KRAKEN && account.sourceMode != "manual") {
            Text("Spot capital · " + roomAccountLabel(account), color = room.accent)
            Text("Last reported units by asset. Confirm spending limits separately.")
            val balances = positions.filter { it.activitySubtype == "spotHolding" }
            if (balances.isEmpty()) Text("Currency balances unavailable")
            balances.forEach { Text(it.symbol + " · " + (it.availableQuantity ?: "Unavailable")) }
            if (account.stale || balances.any { it.freshness != "fresh" })
                Text("Retained evidence · sizing blocked", color = Color(0xFFFF9E38))
        }
        if (room == RoomBroker.ROBINHOOD)
            Text("Crypto scope only. Empty crypto holdings do not describe the full Robinhood portfolio.", color = Color.LightGray, fontSize = 12.sp)
    }
}
