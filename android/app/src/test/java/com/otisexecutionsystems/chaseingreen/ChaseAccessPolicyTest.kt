package com.otisexecutionsystems.chaseingreen

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ChaseAccessPolicyTest {
    private fun user(plan: String, gold: Boolean = false, secret: Boolean = false,
        admin: Boolean = false, banned: Boolean = false) =
        Customer("fixture-user", null, plan, gold, banned, admin, secret)

    @Test fun freeUserWithoutBrokerRetainsGeneralMarketButNotPaidFeatures() {
        val free = user("free")
        assertFalse(ChaseAccessPolicy.brokerRoom(free))
        assertFalse(ChaseAccessPolicy.basicAI(free))
        assertFalse(ChaseAccessPolicy.paidAlerts(free))
        assertFalse(ChaseAccessPolicy.discovery(free))
    }

    @Test fun goldGetsAppleBasicAiAndAlertsButNotInternalDiscovery() {
        val gold = user("gold", gold = true)
        assertTrue(ChaseAccessPolicy.brokerRoom(gold))
        assertTrue(ChaseAccessPolicy.chartTools(gold))
        assertFalse(ChaseAccessPolicy.quantWorkbench(gold))
        assertTrue(ChaseAccessPolicy.basicAI(gold))
        assertTrue(ChaseAccessPolicy.paidAlerts(gold))
        assertFalse(ChaseAccessPolicy.discovery(gold))
    }

    @Test fun adminGetsInternalFeaturesAndBannedUserGetsNone() {
        assertTrue(ChaseAccessPolicy.discovery(user("free", admin = true)))
        assertTrue(ChaseAccessPolicy.quantWorkbench(user("free", admin = true)))
        val banned = user("gold", gold = true, admin = true, banned = true)
        assertFalse(ChaseAccessPolicy.discovery(banned))
        assertFalse(ChaseAccessPolicy.paidAlerts(banned))
        assertFalse(ChaseAccessPolicy.brokerRoom(banned))
    }
}
