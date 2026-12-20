package com.otisexecutionsystems.chaseingreen

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import java.time.ZoneId
import java.time.Instant
import java.time.format.DateTimeFormatter

private val stamp = DateTimeFormatter.ofPattern("MMM d, h:mm:ss a").withZone(ZoneId.systemDefault())
private fun timeText(at: Instant) = stamp.format(at)

@Composable
internal fun RecentObservations(model: ChaseModel) {
    if (!ChaseAccessPolicy.discoveryResearch(model.customer)) return
    var query by remember { mutableStateOf("") }
    val page = model.recentPage
    LazyColumn(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        item {
            Text(if (page == null) "Recent opportunities" else if (page.local) "Recent observations · this session"
                else "Historical observations · last 7 days", color = MaterialTheme.colorScheme.primary)
            Text("OES Scanner observations only. Confirm a fresh broker quote before trading.")
            TextButton(enabled = !model.busy, onClick = { model.loadRecent() }) { Text("Refresh history") }
            OutlinedTextField(query, { query = it.take(24) }, label = { Text("Symbol on this page") }, singleLine = true)
            if (page == null) Text(if (model.busy) "Loading history…" else "Recent observations unavailable")
            else if (page.items.isEmpty()) Text("No observations recorded")
        }
        if (page != null) {
            items(page.items.filter { it.row.symbol.contains(query.trim(), true) }) { item ->
                val row = item.row
                Card(Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(row.symbol + " · " + (row.venue ?: "Venue unavailable") +
                            "   %+.2f%%".format((item.latest / row.price - 1) * 100), color = MaterialTheme.colorScheme.primary)
                        Text("Detected " + timeText(row.evaluated) + " · USD " + row.price)
                        Text("Last observed " + timeText(item.at) + " · USD " + item.latest)
                        Text("Momentum " + (row.momentum?.let { "$it%" } ?: "—") + " · Session volume " + (row.sessionVolume ?: "—"))
                        Text("Regular volume " + (row.volume ?: "—") + " · RVOL " + (row.relativeVolume ?: "—"))
                        Text(item.reason, color = Color.LightGray)
                    }
                }
            }
            item {
                Row {
                    if (model.cursors.isNotEmpty()) TextButton(onClick = { model.loadRecent(model.cursors.dropLast(1)) },
                        enabled = !model.busy) { Text("Newer") }
                    page.before?.let { before -> TextButton(onClick = { model.loadRecent(model.cursors + before) },
                        enabled = !model.busy) { Text("Older") } }
                }
            }
        }
    }
}

internal fun validPlan(side: String, entry: Double, stop: Double) =
    entry.isFinite() && stop.isFinite() && entry > 0 && stop > 0 &&
        ((side == "buy" && stop < entry) || (side == "sell" && stop > entry))

@Composable
internal fun SizingPanel(model: ChaseModel) {
    val symbol = model.marketSymbol ?: return
    val account = resolveSelection(accountPages(model.brokers.orEmpty(), false), model.selectedBroker)
    var expanded by remember { mutableStateOf(false) }
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        TextButton(onClick = { expanded = !expanded }) { Text("Position sizing & risk preview") }
        if (!expanded) return@Column
        if (account == null) {
            Text("Select an active account before opening this instrument.")
            return@Column
        }
        key(account.key(), symbol) {
            Text(roomAccountLabel(account))
            Text("Educational preview only. No order will be placed.")
            var side by remember { mutableStateOf("buy") }
            var entry by remember { mutableStateOf("") }
            var stop by remember { mutableStateOf("") }
            val result = remember(side, entry, stop) { mutableStateOf<String?>(null) }
            Row { listOf("buy","sell").forEach { value ->
                FilterChip(side == value, { side = value }, { Text(value.replaceFirstChar { it.uppercase() }) })
            } }
            OutlinedTextField(entry, { entry = it.take(20) }, label = { Text("Planned entry price") })
            OutlinedTextField(stop, { stop = it.take(20) }, label = { Text("Invalidation / stop price") })
            val a = entry.toDoubleOrNull() ?: 0.0
            val b = stop.toDoubleOrNull() ?: 0.0
            Button(enabled = validPlan(side, a, b) && !model.busy, onClick = {
                result.value = null
                model.requestSize(account.key(), symbol, side, a, b) { result.value = it }
            }) { Text("Calculate preview") }
            result.value?.let { Text(it) }
        }
    }
}
