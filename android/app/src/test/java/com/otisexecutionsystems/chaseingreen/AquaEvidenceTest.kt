package com.otisexecutionsystems.chaseingreen

import java.time.Instant
import org.junit.Assert.*
import org.junit.Test

class AquaEvidenceTest {
    private val at = Instant.parse("2026-12-17T15:30:00Z")
    private val uuid = "00000000-0000-0000-0000-000000000001"
    private val row = BrokerAccount(uuid, "aqua_funded", "A", "connected", "stale", uuid, null, null,
        "active", null, null, "2026-12-13T12:00:00Z", "USD", owner = "user", number = "test",
        sourceMode = "broker_confirmed", connectionMode = "official_trader_api",
        connectionId = "00000000-0000-0000-0000-000000000002")
    private val read = AquaSnapshot(row.key(), at, "USD", 1.0, 2.0, emptyList(), emptyList(), null)
    private val limits = Limits(at, at.plusSeconds(120), at.plusSeconds(100), "USD", "TRAILING",
        30.0, 60.0, false, 10.0, 12.0, null, null, null)

    @Test fun exactAccountOnly() {
        assertTrue(read.current(row, "user", at))
        for (other in listOf(row.copy(owner = "other"), row.copy(number = "other"), row.copy(connectionId = uuid),
            row.copy(canonicalId = null), row.copy(status = "disconnected"), row.copy(participation = "ignored"),
            row.copy(isActive = false), row.copy(currency = "CAD"), row.copy(sourceMode = "manual")))
            assertFalse(read.current(other, "user", at))
    }
    @Test fun neverOverrideNewerEvidence() {
        assertFalse(read.current(row.copy(snapshotAt = at.plusSeconds(1).toString()), "user", at.plusSeconds(2)))
        assertFalse(read.current(row, "user", at.plusSeconds(120)))
        assertFalse(read.current(row, "user", at.minusSeconds(1)))
    }
    @Test fun emptyRequiresExplicitConfirmation() {
        assertTrue(completeItems(emptyList(), "CONFIRMED_EMPTY"))
        assertFalse(completeItems(emptyList(), "CURRENT"))
        assertFalse(completeItems(listOf("a","a"), "CURRENT"))
        assertFalse(completeItems(listOf("a"), "UNKNOWN"))
        assertTrue(completeItems(listOf("a","b"), "CURRENT"))
    }
    @Test fun trailingLimitExpiresIndependently() {
        assertTrue(limits.current(at,"USD",at.plusSeconds(19)))
        assertFalse(limits.current(at,"USD",at.plusSeconds(20)))
        assertFalse(limits.current(at.minusSeconds(1),"USD",at))
        assertFalse(limits.current(at,"GBP",at))
        assertFalse(limits.copy(rule = "STATIC").current(at,"USD",at.plusSeconds(100)))
    }
    @Test fun workspaceFilterSeparatesUnboundAndArchived() {
        val archived = row.copy(id = "old", participation = "ignored")
        val unbound = row.copy(id = "unknown", connectionId = null)
        val roster = listOf(row, archived, unbound)
        assertEquals(listOf(row), filterRoom(roster, RoomFilter.Active))
        assertEquals(listOf(archived), filterRoom(roster, RoomFilter.Archived))
        assertEquals(roster, filterRoom(roster, RoomFilter.All))
    }
}
