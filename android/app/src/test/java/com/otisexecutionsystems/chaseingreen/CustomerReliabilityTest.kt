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

    @Test fun checkoutRequiresFreeVerifiedCustomerAndClearStoreEvidence() {
        val free = Customer("fixture", null, "free", false, false, false, false)
        assertTrue(canBuyGold(free, true, StoreOutcome.EMPTY))
        assertFalse(canBuyGold(free, false, StoreOutcome.EMPTY))
        for (result in StoreOutcome.entries.filterNot { it == StoreOutcome.EMPTY })
            assertFalse(canBuyGold(free, true, result))
        assertFalse(canBuyGold(free, true, null))
        for (profile in listOf(null, free.copy(isBanned = true), free.copy(isGold = true),
            free.copy(isAdmin = true), free.copy(isSecret = true), free.copy(userId = null)))
            assertFalse(canBuyGold(profile, true, StoreOutcome.EMPTY))
    }

    @Test fun goldRequiresVerifiedProfileForWorkspace() {
        val user = Customer("fixture", null, "gold", false, false, false, false)
        assertFalse(ChaseAccessPolicy.brokerRoom(user))
        assertFalse(ChaseAccessPolicy.chartTools(user))
        assertTrue(ChaseAccessPolicy.brokerRoom(user.copy(isGold = true)))
        assertFalse(ChaseAccessPolicy.discovery(user.copy(isGold = true)))
    }
}
