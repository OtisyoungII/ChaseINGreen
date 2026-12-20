package com.otisexecutionsystems.chaseingreen

import com.android.billingclient.api.BillingClient.BillingResponseCode
import org.junit.Assert.*
import org.junit.Test

class CustomerReliabilityTest {
    @Test fun renewalLabelsRequireExactRecurringPlan() {
        assertEquals("month", recurringPeriod("monthly", "P1M", true))
        assertEquals("year", recurringPeriod("yearly", "P1Y", true))
        assertNull(recurringPeriod("yearly", "P1M", true))
        assertNull(recurringPeriod("monthly", "P1M", false))
        assertNull(recurringPeriod("weekly", "P1W", true))
    }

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

    @Test fun verifiedPlayRequiresReceiptAndSameOrdinaryGoldProfile() {
        val profile = Customer("subject", null, "gold", true, false, false, false)
        val receipt = PlayVerification(true, true, true, "active")
        assertTrue(receipt.delivered("subject", profile))
        assertTrue(receipt.copy(status = "test_active").delivered("subject", profile))
        for (invalid in listOf(receipt.copy(success = false), receipt.copy(active = false),
            receipt.copy(gold = false), receipt.copy(status = "inactive"), receipt.copy(status = "identity_mismatch")))
            assertFalse(invalid.delivered("subject", profile))
        for (invalid in listOf(profile.copy(isBanned = true), profile.copy(isGold = false),
            profile.copy(isSecret = true), profile.copy(isAdmin = true), profile.copy(userId = "another")))
            assertFalse(receipt.delivered("subject", invalid))
    }

    @Test fun robinhoodPublicKeyMatchesStandardEd25519Encoding() {
        val pair = java.security.KeyPairGenerator.getInstance("Ed25519").generateKeyPair()
        val seed = pair.private.encoded.takeLast(32).toByteArray()
        val expected = java.util.Base64.getEncoder().encodeToString(pair.public.encoded.takeLast(32).toByteArray())
        assertEquals(expected, robinhoodPublicKey(seed))
        assertTrue(runCatching { robinhoodPublicKey(ByteArray(31)) }.isFailure)
    }

    @Test fun goldRequiresVerifiedProfileForWorkspace() {
        val user = Customer("fixture", null, "gold", false, false, false, false)
        assertFalse(ChaseAccessPolicy.brokerRoom(user))
        assertFalse(ChaseAccessPolicy.chartTools(user))
        assertTrue(ChaseAccessPolicy.brokerRoom(user.copy(isGold = true)))
        assertFalse(ChaseAccessPolicy.discovery(user))
        assertTrue(ChaseAccessPolicy.discovery(user.copy(isGold = true)))
    }
}
