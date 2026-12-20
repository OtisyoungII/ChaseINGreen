package com.otisexecutionsystems.chaseingreen

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/** Apple official ticket structure, staged locally. Provider preview and submission are intentionally absent. */
@Composable
internal fun OfficialOrderDraftPane(model: ChaseModel, account: BrokerAccount, initialSymbol: String, onManual: () -> Unit) {
    var symbol by remember(account.id) { mutableStateOf(initialSymbol) }
    var side by remember(account.id) { mutableStateOf("BUY") }
    var orderType by remember(account.id) { mutableStateOf("MARKET") }
    var quantity by remember(account.id) { mutableStateOf("") }
    var activation by remember(account.id) { mutableStateOf("") }
    var stop by remember(account.id) { mutableStateOf("") }
    var target by remember(account.id) { mutableStateOf("") }
    var movement by remember(account.id) { mutableStateOf("0") }
    var maxLoss by remember(account.id) { mutableStateOf("") }
    var maxMargin by remember(account.id) { mutableStateOf("") }
    var showFixtureConfirmation by remember(account.id) { mutableStateOf(false) }
    val draft = OfficialOrderDraft(account.id, account.connectionId, account.connectionMode,
        symbol.trim(), side, orderType, quantity.toDoubleOrNull(), activation.toDoubleOrNull(),
        stop.toDoubleOrNull(), target.toDoubleOrNull(), movement.toDoubleOrNull(),
        maxLoss.toDoubleOrNull(), maxMargin.toDoubleOrNull())
    val blockers = OfficialOrderReview.blockers(draft, null, true, System.currentTimeMillis())
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        TextButton(onClick = onManual) { Text("← Manual journal") }
        Text("Aqua manual order ticket · review only", color = Color(0xFFFAD67A))
        Text("Selected account: ${safeAccountLabel(account.displayName ?: account.name)}")
        Text("Exact account and connection scope retained. Copy Trader is off.", color = Color.LightGray)
        OutlinedTextField(symbol, { symbol = it.take(32).uppercase() }, label = { Text("Instrument") }, singleLine = true)
        if (ChaseAccessPolicy.internal(model.customer) && model.selectedBroker == account.key() && account.aquaEligible(model.customer?.userId)) {
            val now by produceState(java.time.Instant.now(), account.key()) {
                while (true) { value = java.time.Instant.now(); kotlinx.coroutines.delay(1000) }
            }
            val catalog = model.catalog?.takeIf { it.current(account, model.customer?.userId, now) }
            if (catalog == null) {
                TextButton(enabled = !model.busy && model.reading == null, onClick = { model.instruments(account) }) {
                    Text("Load account instruments")
                }
                model.message?.let { Text(it, color = Color.LightGray) }
            } else {
                Text("${catalog.symbols.size} instruments · ${catalog.observed}", color = Color.LightGray)
                val results = remember(catalog, symbol) {
                    catalog.symbols.asSequence().filter { it.contains(symbol.trim(), true) }.take(6).toList()
                }
                if (results.isEmpty()) Text("No matching instrument")
                results.forEach { native ->
                    TextButton(onClick = { symbol = native }) { Text(native) }
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            listOf("BUY", "SELL").forEach { value -> FilterChip(selected = side == value, onClick = { side = value }, label = { Text(value) }) }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            listOf("MARKET", "LIMIT", "STOP").forEach { value -> FilterChip(selected = orderType == value,
                onClick = { orderType = value }, label = { Text(value.lowercase().replaceFirstChar(Char::uppercase)) }) }
        }
        OutlinedTextField(quantity, { quantity = it.take(24) }, label = { Text("Quantity / volume") }, singleLine = true)
        if (orderType != "MARKET") OutlinedTextField(activation, { activation = it.take(24) },
            label = { Text("Activation price") }, singleLine = true)
        OutlinedTextField(stop, { stop = it.take(24) }, label = { Text("Stop loss") }, singleLine = true)
        OutlinedTextField(target, { target = it.take(24) }, label = { Text("Take profit") }, singleLine = true)
        OutlinedTextField(movement, { movement = it.take(24) }, label = { Text("Allowed price movement") }, singleLine = true)
        OutlinedTextField(maxLoss, { maxLoss = it.take(24) }, label = { Text("Maximum modeled loss") }, singleLine = true)
        OutlinedTextField(maxMargin, { maxMargin = it.take(24) }, label = { Text("Maximum required margin") }, singleLine = true)
        Text("Review unavailable until fresh broker quote, instrument rules, account equity, risk, margin and unresolved-order recovery are qualified.",
            color = Color(0xFFFFB067))
        blockers.forEach { Text("• $it", color = Color.LightGray) }
        Text("No broker order can be submitted from this Android build.", color = Color(0xFFFFB067))
        if (BuildConfig.DEBUG) {
            HorizontalDivider()
            Text("Synthetic ticket walkthrough", color = Color(0xFFFAD67A))
            Text("Uses invented account, quote and risk evidence. It is separate from the selected account.", color = Color.LightGray)
            Button(onClick = { showFixtureConfirmation = true }) { Text("Preview synthetic order") }
        }
    }
    if (showFixtureConfirmation && BuildConfig.DEBUG) {
        val syntheticAccount = "00000000-0000-4000-8000-000000000001"
        val syntheticConnection = "00000000-0000-4000-8000-000000000002"
        val syntheticDraft = OfficialOrderDraft(syntheticAccount, syntheticConnection, "official_trader_api",
            "DEMO", "BUY", "LIMIT", 1.0, 100.0, 95.0, 110.0, 0.5, 10.0, 20.0)
        val syntheticEvidence = OfficialTicketEvidence(syntheticAccount, syntheticConnection, "DEMO",
            99.0, 100.0, System.currentTimeMillis(), 1.0, 1.0, "USD", 1000.0, 5.0, 10.0)
        val preview = OfficialOrderReview.fixturePreview(syntheticDraft, syntheticEvidence, true,
            System.currentTimeMillis()) ?: "Fixture rejected by review rules"
        AlertDialog(onDismissRequest = { showFixtureConfirmation = false },
            title = { Text("SYNTHETIC · non-executing preview") },
            text = { Text("$preview\n\nConfirmation is a local UI demonstration. No account, backend or broker request will be sent.") },
            confirmButton = { TextButton(onClick = { showFixtureConfirmation = false }) { Text("Confirm fixture only") } },
            dismissButton = { TextButton(onClick = { showFixtureConfirmation = false }) { Text("Cancel") } })
    }
}
