package com.otisexecutionsystems.chaseingreen

import org.junit.Assert.*
import org.junit.Test

class DiscoverClockTest {
    @Test fun boundedWaitUsesRealTimeAndOriginalDeadline() {
        assertEquals(463L, receiptWaitMs(1000.4629, 1000.0))
        assertEquals(1000L, receiptWaitMs(1001, 1000.0))
        for (invalid in listOf(null, 999, 1000, 1001.001, Double.NaN, Double.POSITIVE_INFINITY))
            assertEquals(0L, receiptWaitMs(invalid, 1000.0))
        assertFalse(validWindow(999.0, 1000.4629, 1001.0, 1000.0, 15))
        assertTrue(validWindow(999.0, 1000.4629, 1001.0, 1000.463, 15))
        assertFalse(validWindow(999.0, 1000.4629, 1001.0, 1001.0, 15))
    }
}
