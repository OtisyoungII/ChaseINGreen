package com.otisexecutionsystems.chaseingreen

import org.junit.Assert.assertEquals
import org.junit.Test

class BrokerRoomCarouselTest {
    private fun account(id: String, broker: String, active: Boolean = true) =
        BrokerAccount(id, broker, "Account", "active", "fresh", null, null, null,
            "active", null, null, null, null, isActive = active)

    @Test fun appleProviderOrderAndStableAccountsRemainSeparate() {
        assertEquals(listOf(RoomBroker.KRAKEN, RoomBroker.AQUA, RoomBroker.IBKR, RoomBroker.ROBINHOOD), RoomBroker.entries)
        val all = listOf(account("personal-a", "IBKR"), account("business", "IBKR"),
            account("personal-b", "Interactive Brokers"), account("historical", "IBKR", false),
            account("funded", "Aqua / MatchTrader"))
        assertEquals(listOf("personal-a", "business", "personal-b"),
            roomAccounts(all, RoomBroker.IBKR, false).map { it.id })
        assertEquals(listOf("personal-a", "business", "personal-b", "historical"),
            roomAccounts(all, RoomBroker.IBKR, true).map { it.id })
        assertEquals(listOf("funded"), roomAccounts(all, RoomBroker.AQUA, false).map { it.id })
        assertEquals(listOf("personal-a", "business"),
            groupRoomAccounts(roomAccounts(all, RoomBroker.IBKR, true),
                mapOf("personal-a" to "Owner", "business" to "Owner", "personal-b" to "Other"), "Owner").map { it.id })
    }

    @Test fun sameNameAccountsShowDifferentMaskedNativeSuffixes() {
        val first = account("first", "IBKR").copy(displayName = "Owner", accountId = "U21161141")
        val second = account("second", "IBKR").copy(displayName = "Owner", accountId = "U21665747")
        assertEquals("Owner · ••••1141", roomAccountLabel(first))
        assertEquals("Owner · ••••5747", roomAccountLabel(second))
    }
}
