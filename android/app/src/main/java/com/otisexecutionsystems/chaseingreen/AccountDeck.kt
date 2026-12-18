package com.otisexecutionsystems.chaseingreen

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch

internal data class AccountKey(val id: String, val broker: String, val connection: String?,
                               val canonical: String?, val native: String?, val number: String? = null)
internal fun BrokerAccount.key() = AccountKey(id, broker, connectionId, canonicalId, accountId, number)

private val excluded = Regex("(^|[^a-z])(inactive|failed|failure|disconnected|historical|archived|deleted|revoked|closed|expired|disabled|ignored|suspended|blocked|terminated|breached|unlinked|deactivated|offline|error|unavailable)([^a-z]|$)")
internal fun BrokerAccount.inWorkspace(): Boolean = id.isNotBlank() && isActive &&
    participation?.lowercase() != "ignored" &&
    listOfNotNull(accountStatus, status, dataState).none {
        excluded.containsMatchIn(it.lowercase()) || it.lowercase().replace('_', ' ') == "not connected"
    }

internal data class KrakenReceipt(val captured: java.time.Instant, val historyComplete: Boolean, val valued: Boolean)
internal fun BrokerAccount.krakenEligible(subject: String?) =
    !subject.isNullOrBlank() && owner == subject && broker == "kraken" && inWorkspace() &&
        connectionMode == "api" && sourceMode != "manual" && validId(connectionId) &&
        accountId == connectionId && validId(id) && canonicalId == id &&
        accountType in setOf("personal", "business")

internal fun accountPages(rows: List<BrokerAccount>, history: Boolean): List<BrokerAccount> {
    val counts = rows.groupingBy { it.id }.eachCount()
    return rows.filter { it.id.isNotBlank() && counts[it.id] == 1 && it.inWorkspace() != history }
}

internal enum class RoomFilter { Active, Archived, All }

internal fun filterRoom(rows: List<BrokerAccount>, filter: RoomFilter): List<BrokerAccount> {
    val unique = rows.filter { it.id.isNotBlank() }.distinctBy { it.verifiedKey?.let { key -> "verified:$key" } ?: "id:" + it.id }
    return unique.filter { row ->
        val archived = !row.isActive || row.participation == "ignored" ||
            row.accountStatus?.lowercase() in setOf("archived","closed","expired","deleted","revoked","disabled",
                "failed","terminated","inactive","historical","breached")
        val connected = row.workspace !in setOf("UNRESOLVED","UNAVAILABLE") &&
            (row.connectionId != null || row.workspace == "BOUND")
        when (filter) {
            RoomFilter.Active -> !archived && row.inWorkspace() &&
                (connected || row.sourceMode == "manual" || (row.sourceMode == null && row.lastManualUpdate != null))
            RoomFilter.Archived -> archived
            RoomFilter.All -> true
        }
    }
}

internal fun resolveSelection(rows: List<BrokerAccount>, key: AccountKey?) =
    key?.let { chosen -> rows.singleOrNull { it.key() == chosen } }

private val accent = Color(0xFFFFD77A)

@Composable
internal fun AccountDeck(rows: List<BrokerAccount>, selected: AccountKey?, model: ChaseModel,
                         onPick: (AccountKey) -> Unit) {
    if (rows.isEmpty()) {
        Text(if (selected != null) "Selected account unavailable" else "No accounts in this view", color = Color.LightGray)
        return
    }
    val keys = rows.map { it.key() }
    val index = keys.indexOf(selected)
    if (selected != null && index < 0) Text("Selection unavailable · choose an account", color = accent)
    key(keys) {
        val start = index.coerceAtLeast(0)
        val pager = rememberPagerState(initialPage = start, pageCount = { rows.size })
        val scope = rememberCoroutineScope()
        val pick by rememberUpdatedState(onPick)
        var previous by remember { mutableIntStateOf(start) }
        LaunchedEffect(pager) {
            snapshotFlow { pager.settledPage }.collect { page ->
                if (page != previous) {
                    previous = page
                    pick(keys[page])
                }
            }
        }
        HorizontalPager(state = pager, modifier = Modifier.fillMaxWidth(), pageSpacing = 8.dp,
            contentPadding = PaddingValues(horizontal = 13.dp), key = { rows[it].id }) { page ->
            val a = rows[page]
            val chosen = a.key() == selected
            val result = model.aquaReads[a.key()]
            var now by remember(result) { mutableStateOf(java.time.Instant.now()) }
            LaunchedEffect(result) {
                if (result != null) {
                    kotlinx.coroutines.delay(java.time.Duration.between(now, result.observed.plusSeconds(120)).toMillis().coerceIn(0,120000) + 1)
                    now = java.time.Instant.now()
                }
            }
            val direct = result?.takeIf { it.current(a, model.customer?.userId, now) }
            val shape = RoundedCornerShape(18.dp)
            Column(Modifier.fillMaxWidth()
                .background(Brush.linearGradient(listOf(Color(0xFF28231B), Color(0xFF111116))), shape)
                .border(1.dp, accent.copy(alpha = if (chosen) 0.95f else 0.45f), shape)
                .clickable { if (page == pager.settledPage) pick(a.key()) else scope.launch { pager.animateScrollToPage(page) } }
                .padding(horizontal = 14.dp, vertical = 10.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(a.broker.replace('_', ' ').uppercase(), Modifier.weight(1f), color = accent,
                        fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(if (chosen) "✓ Selected" else "Tap to select", color = accent, fontSize = 12.sp)
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(safeAccountLabel(a.displayName ?: a.name), Modifier.weight(1f), fontWeight = FontWeight.Bold,
                        maxLines = 1, overflow = TextOverflow.Ellipsis)
                    val suffix = (a.number ?: a.accountId)?.takeUnless { it.startsWith("manual:") }?.takeIf { it.length > 4 }
                    Text(if (suffix != null) "••••" + suffix.takeLast(4) else "Ref · " + a.id.takeLast(6),
                        color = Color.LightGray, fontSize = 12.sp)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf("Balance" to (direct?.balance ?: a.balance), "Equity" to (direct?.equity ?: a.equity)).forEach { (label, amount) ->
                        Column(Modifier.weight(1f)) {
                            Text(label, color = Color.LightGray, fontSize = 12.sp)
                            Text(accountMoney(amount, a.currency), color = accent, fontWeight = FontWeight.Bold,
                                fontSize = 14.sp)
                        }
                    }
                }
                Text(a.status + " · " + (if (direct != null) "Broker read" else if (a.stale) "Last known" else a.dataState) + " · " +
                    (a.accountStatus ?: a.sourceMode ?: "Status unknown"), color = Color.LightGray,
                    fontSize = 12.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
            }
        }
        if (rows.size > 1) Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.Center) {
            TextButton(enabled = pager.currentPage > 0, onClick = { scope.launch { pager.animateScrollToPage(pager.currentPage - 1) } }) { Text("‹ Prev") }
            Text("  " + (pager.currentPage + 1) + " / " + rows.size + "  ", color = accent, fontSize = 13.sp)
            TextButton(enabled = pager.currentPage < rows.lastIndex, onClick = { scope.launch { pager.animateScrollToPage(pager.currentPage + 1) } }) { Text("Next ›") }
        }
    }
}
