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
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import androidx.compose.foundation.text.selection.SelectionContainer
import org.json.JSONObject
import java.util.UUID

internal data class BrokerInventory(val records: List<String>, val onboardingOwner: String? = null,
    val retries: Map<Int, String> = emptyMap(), val verified: Boolean = false)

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
    var status by remember { mutableStateOf<BrokerInventory?>(null) }
    val result = model.connectionResults[room]
    LaunchedEffect(owner, room, refresh, result) {
        status = null
        if (result == "Awaiting broker confirmation…") return@LaunchedEffect
        status = try {
            model.connectionStatus(room, owner)
        } catch (cancel: CancellationException) { throw cancel }
        catch (_: AccessDenied) { BrokerInventory(listOf("Access denied for this connection. Check your account permissions.")) }
        catch (_: Unauthorized) { BrokerInventory(listOf("Session expired. Sign in again.")) }
        catch (_: Exception) { BrokerInventory(listOf("Saved status unavailable")) }
    }
    result?.let { Text(it, color = room.accent) }
    if (status == null) Text("Checking saved connections…")
    else {
        var index by remember(status) { mutableIntStateOf(0) }
        val lines = status?.records.orEmpty().ifEmpty { listOf("No saved connections") }
        lines.getOrNull(index)?.let { Text(it) }
        if (lines.size > 1) Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically) {
            TextButton(enabled = index > 0, onClick = { index-- }) { Text("‹ Prev") }
            Text("${index + 1} / ${lines.size}", color = room.accent)
            TextButton(enabled = index < lines.lastIndex, onClick = { index++ }) { Text("Next ›") }
        }
        status?.retries?.get(index)?.let { id ->
            TextButton(enabled = !model.busy, onClick = {
                model.connectBroker(room, owner, JSONObject().put("intake_id", id).put("retry", true))
            }) { Text("Retry saved verification") }
        }
        TextButton(onClick = { refresh++ }) { Text("Refresh saved status") }
    }
    when (room) {
        RoomBroker.IBKR -> Text("Use the IBKR bridge for enrollment. Android can review existing connections.")
        else -> {
            val binding = status?.onboardingOwner
            if (room == RoomBroker.ROBINHOOD && binding == null) {
                if (status != null) Text("Robinhood pairing requires a verified setup session.")
                return
            }
            var adding by remember { mutableStateOf(false) }
            TextButton(enabled = adding || status?.verified == true, onClick = { adding = !adding }) { Text(if (adding) "Cancel" else "Add connection") }
            if (adding) ConnectionForm(room, binding, !model.busy && status?.verified == true) {
                adding = false
                model.connectBroker(room, owner, it)
            }
        }
    }
}

@Composable
private fun ConnectionForm(room: RoomBroker, binding: String?, ready: Boolean, submit: (JSONObject) -> Unit) {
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
    val robinhood = room == RoomBroker.ROBINHOOD
    var publicKey by remember(binding) { mutableStateOf<String?>(null) }
    var readPermission by remember(binding) { mutableStateOf(false) }
    var fees by remember(binding) { mutableStateOf(false) }
    if (robinhood) {
        val context = LocalContext.current.applicationContext
        var create by remember(binding) { mutableStateOf(false) }
        var loading by remember(binding) { mutableStateOf(true) }
        var failed by remember(binding) { mutableStateOf(false) }
        LaunchedEffect(binding, create) {
            loading = true
            try {
                publicKey = withContext(Dispatchers.IO) { RobinhoodDraft(context, checkNotNull(binding)).publicKey(create) }
            } catch (e: CancellationException) { throw e }
            catch (_: Exception) { failed = true }
            finally { loading = false }
        }
        if (loading) { Text("Checking device key…"); return }
        if (failed) { Text("Could not open the saved setup key. Reopen setup before registering another key."); return }
        if (publicKey == null) {
            Button(onClick = { create = true }) { Text("Generate Robinhood public key") }
            return
        }
        Text("In Robinhood, open Crypto → API Trading → Add key. Paste this public key.")
        SelectionContainer { Text(publicKey.orEmpty()) }
        Text("Enable read access for crypto accounts, holdings, orders, products and quotes.")
        Row { Checkbox(readPermission, { readPermission = it }); Text("I enabled all five read permissions") }
        Row { Checkbox(fees, { fees = it }); Text("I enabled fee-tier order permission (optional)") }
        Text("Connecting does not authorize an order.")
    }
    if (kraken || robinhood) {
        OutlinedTextField(label, { label = it.take(48) }, label = { Text("Connection name") }, singleLine = true)
    }
    if (kraken) {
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
    Button(enabled = ready && apiKey.isNotBlank() &&
        (!robinhood || publicKey != null && readPermission && label.isNotBlank() && apiKey.trim().length <= 500) &&
        (!kraken || kind != null && label.isNotBlank() && secret.isNotBlank()),
        onClick = {
            val body = if (kraken) JSONObject().put("connection_name", label.trim()).put("ownership_type", kind)
                .put("api_key", apiKey.trim()).put("api_secret", secret.trim())
            else if (robinhood) JSONObject().put("connection_name", label.trim()).put("api_key", apiKey.trim())
                .put("onboarding_owner", binding).put("public_key", publicKey)
                .put("fee_tier_order_permission_confirmed", fees)
            else JSONObject().put("intake_id", UUID.randomUUID().toString()).put("token", apiKey.trim())
            apiKey = ""
            secret = ""
            submit(body)
        }) { Text("Connect " + room.title) }
}
