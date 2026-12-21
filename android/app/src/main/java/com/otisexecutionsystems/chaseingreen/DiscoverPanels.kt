package com.otisexecutionsystems.chaseingreen

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.ui.Alignment
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

internal fun discoverFailure(error: Exception) = when (error) {
    is Unauthorized -> "Session expired. Sign in again."
    is AccessDenied -> "Discover access could not be verified. Refresh your account."
    is ApiStatus -> when (error.code) {
        429 -> "Rate limit reached. Wait before refreshing."
        503 -> "The source is unavailable or expired. Refresh markets."
        404 -> "No verified evidence for this selection."
        else -> "Market service returned HTTP " + error.code + "."
    }
    is java.io.IOException -> "Connection interrupted. Retry when connected."
    else -> "Evidence changed or could not be verified. Refresh markets."
}

internal fun accountCoverageFailure(error: Exception) = when {
    error is IncompleteAccountSnapshot -> "The selected account snapshot is stale or incomplete."
    error is ApiStatus && error.code == 503 -> "Current account coverage unavailable."
    error is ApiStatus || error is Unauthorized || error is AccessDenied || error is java.io.IOException ->
        discoverFailure(error)
    else -> "Current account coverage unavailable."
}

@Composable
internal fun DiscoverPicker(label: String, value: String, options: List<String>, select: (String) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        FilterChip(selected = value != options.first(), onClick = { open = true },
            label = { Text(label + " · " + (if (value in listOf("IBKR", "FX", "ETF")) value else value.lowercase().replaceFirstChar(Char::uppercase)) + " ▾") })
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            options.forEach { option ->
                DropdownMenuItem(text = { Text(option) }, onClick = { open = false; select(option) })
            }
        }
    }
}

@Composable
internal fun SelectedDiscoverAccount(model: ChaseModel, binding: DiscoverBinding, now: Double) {
    var expanded by remember(binding) { mutableStateOf(false) }
    TextButton(onClick = { expanded = !expanded }) { Text("Account coverage " + if (expanded) "⌃" else "›") }
    if (!expanded) return
    Text("Execution permissions and protection are unverified.")
    var value by remember(binding) { mutableStateOf<AccountEvidence?>(null) }
    var error by remember(binding) { mutableStateOf<String?>(null) }
    var attempt by remember(binding) { mutableIntStateOf(0) }
    LaunchedEffect(binding, attempt) {
        try { value = model.readSelected(binding) }
        catch (cancel: CancellationException) { throw cancel }
        catch (ex: Exception) {
            error = accountCoverageFailure(ex)
            model.discoveryDenied(binding.owner, ex)
        }
    }
    val read = value
    if (read == null && error == null) {
        Text("Checking selected account…")
        return
    }
    if (read == null || !read.current(now)) Text(error ?: "Account observation expired")
    else {
        Text("Holdings · " + (read.holdings ?: "Unknown") + "   Instruments · " + (read.instruments ?: "Unknown"))
        Text("Received " + epochLabel(read.received), fontSize = 12.sp)
        if (binding.key.broker == "robinhood") {
            val live = read.quotes.filterValues { it.current(now) }
            Text("Robinhood · " + live.size + " verified quotes in this sample. Coverage is limited.")
            live.entries.take(8).forEach { (symbol, q) ->
                Text(symbol + " · " + q.bid + " / " + q.ask + " · reference only")
                Text("Observed " + epochLabel(q.at) + " · expires " + epochLabel(q.expires), fontSize = 12.sp)
            }
        }
        if (binding.key.broker == "ibkr") Text("Contracts with current evidence · " + read.contracts.count { now < it.value })
    }
    TextButton(onClick = { value = null; error = null; attempt++ }) { Text("Refresh selected account") }
    if (BuildConfig.DISCOVER_ACCEPTANCE && binding.key.broker == "robinhood" && ChaseAccessPolicy.discoveryResearch(model.customer)) {
        val scope = rememberCoroutineScope()
        var busy by remember(binding) { mutableStateOf(false) }
        var status by remember(binding) { mutableStateOf("") }
        fun inspect(refresh: Boolean) {
            if (busy) return
            busy = true
            status = "Checking snapshot…"
            scope.launch {
                try {
                    model.checkRobinhood(binding, refresh)
                    status = "Snapshot checked"
                    if (refresh) { value = null; error = null; attempt++ }
                } catch (cancel: CancellationException) { throw cancel }
                catch (e: Exception) {
                    status = accountCoverageFailure(e)
                    model.discoveryDenied(binding.owner, e)
                } finally { busy = false }
            }
        }
        TextButton(enabled = !busy, onClick = { inspect(false) }) { Text("Check retained Robinhood snapshot") }
        TextButton(enabled = !busy, onClick = { inspect(true) }) { Text("Sync Robinhood read-only") }
        if (status.isNotEmpty()) Text(status)
    }
}

@Composable
internal fun DiscoverCatalog(model: ChaseModel, owner: String, source: VenueSummary, now: () -> Double, query: String) {
    CatalogPages(owner, source, now, query, { offset, previous ->
        model.discoverPage(owner, source, offset, previous)
    }) { model.discoveryDenied(owner, it) }
}

@Composable
private fun CatalogControl(label: String, enabled: Boolean, click: () -> Unit) {
    val interaction = remember { MutableInteractionSource() }
    val pressed by interaction.collectIsPressedAsState()
    val focused by interaction.collectIsFocusedAsState()
    val tint = when {
        !enabled -> MaterialTheme.colorScheme.onSurface.copy(alpha = 0.38f)
        pressed || focused -> MaterialTheme.colorScheme.onSurface
        else -> MaterialTheme.colorScheme.primary
    }
    Box(Modifier.heightIn(min = 48.dp)
        .clickable(interactionSource = interaction, indication = null, enabled = enabled,
            role = Role.Button, onClick = click)
        .padding(horizontal = 12.dp), contentAlignment = Alignment.Center) {
        Text(label, color = tint, style = MaterialTheme.typography.labelLarge)
    }
}

@Composable
internal fun CatalogPages(owner: String, source: VenueSummary, now: () -> Double, query: String,
    read: suspend (Int, InstrumentPage?) -> InstrumentPage, onFailure: (Exception) -> Unit) {
    val name = marketSource(source.provider)
    val current by remember(source, now) { derivedStateOf { source.current(now()) } }
    if (!current) {
        Text("$name catalog expired. Refresh markets.")
        return
    }
    var offset by remember(owner, source) { mutableIntStateOf(-1) }
    var page by remember(owner, source) { mutableStateOf<InstrumentPage?>(null) }
    // Reopen the first page only for the same live, public Kraken instrument catalog.
    // Never retain tickers or account evidence here.
    var krakenFirst by remember(owner, source) { mutableStateOf<InstrumentPage?>(null) }
    var error by remember(owner, source) { mutableStateOf<String?>(null) }
    fun move(to: Int) {
        // Retain the displayed page and its own deadlines while loading. Collapsing it
        // during a request forces LazyColumn to move the controls under the user's finger.
        if (to < 0) page = krakenFirst
        if (offset < 0 && to == 0) page = krakenFirst
        error = null
        offset = to
    }
    LaunchedEffect(owner, source, offset) {
        if (offset >= 0 && page?.offset != offset) try {
            val result = read(offset, page)
            if (source.provider == "kraken" && offset == 0 && result.received == null &&
                result.rows.all { it.quote == null }) krakenFirst = result
            page = result
        } catch (cancel: CancellationException) { throw cancel }
        catch (ex: Exception) {
            page = null
            krakenFirst = null
            error = discoverFailure(ex)
            onFailure(ex)
        }
    }
    Column(Modifier.fillMaxWidth()) {
        val openingKraken = source.provider == "kraken" && offset >= 0 && page == null && error == null
        val label = if (openingKraken) "Kraken · Reading instruments…" else name + " · " + source.count + " instruments"
        val toggle = { move(if (offset < 0) 0 else -1) }
        if (source.provider == "kraken") {
            // Keep visual feedback on the label and chevron. The first full ripple stalled
            // the Motorola render thread even before the catalog request completed.
            val interaction = remember { MutableInteractionSource() }
            val pressed by interaction.collectIsPressedAsState()
            val focused by interaction.collectIsFocusedAsState()
            val angle by animateFloatAsState(if (offset < 0) 0f else -90f, tween(180), label = "Kraken disclosure")
            val tint = if (pressed || focused) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.primary
            Row(Modifier.heightIn(min = 48.dp)
                .semantics { stateDescription = if (offset < 0) "Collapsed" else "Expanded" }
                .clickable(interactionSource = interaction, indication = null, role = Role.Button, onClick = toggle)
                .padding(horizontal = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(label, color = tint, style = MaterialTheme.typography.labelLarge, modifier = Modifier.weight(1f, fill = false))
                Text("›", Modifier.padding(start = 5.dp).graphicsLayer { rotationZ = angle }, color = tint)
            }
        } else TextButton(onClick = toggle) { Text(label + if (offset < 0) " ›" else " ⌃") }
        if ((offset < 0 && page == null) || openingKraken) return@Column
        // Keep the measured first page while collapsed. Unplaced content is neither
        // touchable nor accessible, and is discarded with the catalog or owner.
        val hidden = offset < 0
        val semantics = if (hidden) Modifier.clearAndSetSemantics {} else Modifier
        Column(semantics.layout { child, constraints ->
            val measured = child.measure(constraints)
            layout(measured.width, if (hidden) 0 else measured.height) {
                if (!hidden) measured.placeRelative(0, 0)
            }
        }.padding(top = 8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            val pageStart = offset.coerceAtLeast(0)
            Text("Catalog received " + epochLabel(source.received), fontSize = 12.sp)
            source.freshAtScan?.let { Text("$it verified tickers at scan time") }
            val result = page
            if (result == null && error != null) {
                Text(error.orEmpty())
                if (pageStart > 0) TextButton(onClick = { move(0) }) { Text("Restart from first page") }
                return@Column
            }
            val pending = result?.offset != pageStart
            result?.received?.let { Text("Quotes received " + epochLabel(it), fontSize = 12.sp) }
            if (result != null) Row(Modifier.horizontalScroll(rememberScrollState())) {
                CatalogControl("Previous page", !pending && pageStart > 0) { move(pageStart - DISCOVER_PAGE_SIZE) }
                CatalogControl("Next page", !pending && pageStart + DISCOVER_PAGE_SIZE < source.count) { move(pageStart + DISCOVER_PAGE_SIZE) }
            }
            if (result == null) {
                Text("Reading instruments…")
                return@Column
            }
            val matches = remember(result, query) {
                if (query.isBlank()) result.rows else result.rows.filter { it.native.contains(query.trim(), true) }
            }
            var index by remember(result, query) { mutableIntStateOf(0) }
            Text(if (pending) "Reading instruments…" else
                "Instruments " + (result.offset + 1) + "–" + (result.offset + result.rows.size) + " of " + source.count)
            if (matches.isEmpty()) Text("No matches on this page")
            val visible = remember(matches, index) { matches.subList(index, minOf(index + 8, matches.size)) }
            if (source.provider == "kraken" && visible.isNotEmpty()) {
                // Public Kraken catalog entries have no prices or actions. Lay out the visible
                // group as a single styled paragraph instead of measuring 16 separate nodes.
                val primary = MaterialTheme.colorScheme.primary
                val group = remember(visible, primary) {
                    buildAnnotatedString {
                        visible.forEachIndexed { i, item ->
                            if (i > 0) append('\n')
                            withStyle(SpanStyle(color = primary)) { append(item.native + " · " + item.product) }
                            append('\n')
                            append(item.reason)
                        }
                    }
                }
                Text(group, lineHeight = 28.sp)
            } else visible.forEach { item ->
                val q = item.quote
                Text(item.native + " · " + item.product, color = MaterialTheme.colorScheme.primary)
                when {
                    q == null -> Text(item.reason)
                    !q.current(now()) -> Text("Quote expired")
                    else -> {
                        Text("Reference bid / ask · " + q.bid + " / " + q.ask)
                        Text("Observed " + epochLabel(q.at) + " · expires " + epochLabel(q.expires), fontSize = 12.sp)
                    }
                }
            }
            if (matches.size > 8) Row {
                CatalogControl("Earlier", !pending && index > 0) { index -= 8 }
                CatalogControl("More instruments", !pending && index + 8 < matches.size) { index += 8 }
            }
        }
    }
}
