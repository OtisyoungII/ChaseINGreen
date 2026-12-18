package com.otisexecutionsystems.chaseingreen

import com.android.billingclient.api.BillingClient.BillingResponseCode
import org.junit.Assert.*
import org.junit.Test

class CustomerReliabilityTest {
    @Test fun playReceiptMustMatchNonEmptyServerBinding() {
        val binding = "ab".repeat(32)
        assertTrue(matchesPlayAccount(binding, binding))
        assertFalse(matchesPlayAccount(binding, "ba".repeat(32)))
        assertFalse(matchesPlayAccount(binding, null))
        assertFalse(matchesPlayAccount("", ""))
        assertFalse(matchesPlayAccount("subject", "subject"))
    }

    @Test fun cancellationAndExistingPurchaseAreDistinct() {
        assertEquals(StoreOutcome.CANCELED, storeFailure(BillingResponseCode.USER_CANCELED))
        assertEquals(StoreOutcome.OWNED, storeFailure(BillingResponseCode.ITEM_ALREADY_OWNED))
        assertEquals(StoreOutcome.FAILED, storeFailure(BillingResponseCode.SERVICE_UNAVAILABLE))
    }

    @Test fun goldRequiresVerifiedProfileForWorkspace() {
        val user = Customer("fixture", null, "gold", false, false, false, false)
        assertFalse(ChaseAccessPolicy.brokerRoom(user))
        assertFalse(ChaseAccessPolicy.chartTools(user))
        assertTrue(ChaseAccessPolicy.brokerRoom(user.copy(isGold = true)))
        assertFalse(ChaseAccessPolicy.discovery(user.copy(isGold = true)))
    }
}
