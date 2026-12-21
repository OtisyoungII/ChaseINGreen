package com.otisexecutionsystems.chaseingreen

import java.time.Instant
import org.junit.Assert.*
import org.junit.Test

class DiscoverMovementsTest {
    private val now = Instant.parse("2026-12-21T12:00:00Z")
    private val row = ScanRow("TEST", 0.000013, now, now.plusSeconds(15), true, "informational",
        null, null, null, null, null, 1.0, provider="kraken", product="spot", direction="SHORT", source="Founder")
    @Test fun signOnlyAndMissingIsNotFlat() {
        assertEquals(Movement.UP, row.movement())
        assertEquals(Movement.FLAT, row.copy(momentum=-0.0).movement())
        assertEquals(Movement.DOWN, row.copy(momentum=-0.0004).movement())
        assertNull(row.copy(momentum=null).movement())
        assertNull(row.copy(momentum=Double.NaN).movement())
        assertEquals("$0.000013", row.usdLabel())
    }
    @Test fun keepOrderWithoutResearchOrAccountRequirements() {
        val second = row.copy(symbol="TEST2", momentum=22.0, delivery="delayed")
        val expired = row.copy(expires=now)
        assertEquals(listOf(row,second),movementRows(listOf(row,expired,second,row.copy(observed=now.plusSeconds(1))),now))
        assertTrue(movementRows(listOf(row), now.plusSeconds(15)).isEmpty())
    }
}
