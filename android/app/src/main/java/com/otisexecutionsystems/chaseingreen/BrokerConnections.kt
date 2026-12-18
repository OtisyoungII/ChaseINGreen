package com.otisexecutionsystems.chaseingreen

import android.app.Activity
import android.view.WindowManager
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import kotlinx.coroutines.CancellationException
import org.json.JSONObject
import java.util.UUID

internal val RoomBroker.inventoryPath get() = when (this) {
    RoomBroker.KRAKEN -> "/crypto-brokers/kraken/connections"
    RoomBroker.AQUA -> "/match-trader/readonly/intakes"
    RoomBroker.IBKR -> "/ibkr/enrollment/connections"
    RoomBroker.ROBINHOOD -> "/crypto-brokers/robinhood/connections"
}

@Composable
internal fun BrokerConnections(model: ChaseModel, room: RoomBroker) {
    val owner = model.customer?.userId ?: return
    if (!ChaseAccessPolicy.brokerRoom(model.customer)) return
    var open by remember(owner, room) { mutableStateOf(false) }
    TextButton(onClick = { open = !open }) { Text("Connect / manage broker", color = room.accent) }
    if (!open) return
    var refresh by remember { mutableIntStateOf(0) }
    var status by remember { mutableStateOf<List<String>?>(null) }
    val result = model.connectionResults[room]
    LaunchedEffect(owner, room, refresh, result) {
        status = null
        if (result == "Awaiting broker confirmation…") return@LaunchedEffect
        status = try {
            model.connectionStatus(room, owner).ifEmpty { listOf("No saved connections") }
        } catch (cancel: CancellationException) { throw cancel }
        catch (_: Exception) { listOf("Saved status unavailable") }
    }
    result?.let { Text(it, color = room.accent) }
    if (status == null) Text("Checking saved connections…")
    else {
        var index by remember(status) { mutableIntStateOf(0) }
        val lines = status.orEmpty()
        lines.getOrNull(index)?.let { Text(it) }
        if (lines.size > 1) Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically) {
            TextButton(enabled = index > 0, onClick = { index-- }) { Text("‹ Prev") }
            Text("${index + 1} / ${lines.size}", color = room.accent)
            TextButton(enabled = index < lines.lastIndex, onClick = { index++ }) { Text("Next ›") }
        }
        TextButton(onClick = { refresh++ }) { Text("Refresh saved status") }
    }
    when (room) {
        RoomBroker.IBKR -> Text("Use the IBKR bridge for enrollment. Android can review existing connections.")
        RoomBroker.ROBINHOOD -> Text("Crypto only. New key pairing requires the Apple setup flow.")
        else -> {
            var adding by remember { mutableStateOf(false) }
            TextButton(onClick = { adding = !adding }) { Text(if (adding) "Cancel" else "Add connection") }
            if (adding) ConnectionForm(room, !model.busy && status != null) {
                adding = false
                model.connectBroker(room, owner, it)
            }
        }
    }
}

@Composable
private fun ConnectionForm(room: RoomBroker, ready: Boolean, submit: (JSONObject) -> Unit) {
    val window = (LocalContext.current as Activity).window
    DisposableEffect(window) {
        val flag = WindowManager.LayoutParams.FLAG_SECURE
        val previous = window.attributes.flags and flag != 0
        window.addFlags(flag)
        onDispose { if (!previous) window.clearFlags(flag) }
    }
    var label by remember { mutableStateOf("") }
    var kind by remember { mutableStateOf<String?>(null) }
    var apiKey by remember { mutableStateOf("") }
    var secret by remember { mutableStateOf("") }
    val kraken = room == RoomBroker.KRAKEN
    if (kraken) {
        OutlinedTextField(label, { label = it.take(48) }, label = { Text("Connection name") }, singleLine = true)
        Row {
            listOf("personal", "business").forEach { type ->
                FilterChip(kind == type, { kind = type }, { Text(type.replaceFirstChar { it.uppercase() }) })
            }
        }
    }
    Text("Use the official broker API key. Never enter your broker password.")
    val keyboard = KeyboardOptions(keyboardType = KeyboardType.Password)
    OutlinedTextField(apiKey, { apiKey = it }, label = { Text("API key") }, singleLine = true,
        keyboardOptions = keyboard, visualTransformation = PasswordVisualTransformation())
    if (kraken) OutlinedTextField(secret, { secret = it }, label = { Text("API secret") }, singleLine = true,
        keyboardOptions = keyboard, visualTransformation = PasswordVisualTransformation())
    Button(enabled = ready && apiKey.isNotBlank() && (!kraken || kind != null && label.isNotBlank() && secret.isNotBlank()),
        onClick = {
            val body = if (kraken) JSONObject().put("connection_name", label.trim()).put("ownership_type", kind)
                .put("api_key", apiKey.trim()).put("api_secret", secret.trim())
            else JSONObject().put("intake_id", UUID.randomUUID().toString()).put("token", apiKey.trim())
            apiKey = ""
            secret = ""
            submit(body)
        }) { Text("Connect " + room.title) }
}
