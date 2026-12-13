package com.otisexecutionsystems.chaseingreen

import org.junit.Assert.*
import org.junit.Test

class OfficialOrderDraftTest {
    private val account = "11111111-1111-4111-8111-111111111111"
    private val connection = "22222222-2222-4222-8222-222222222222"
    private val draft = OfficialOrderDraft(account, connection, "official_trader_api", "BTCUSD", "BUY",
        "LIMIT", 0.02, 50000.0, 49000.0, 52000.0, 0.0, 50.0, 100.0)
    private val evidence = OfficialTicketEvidence(account, connection, "BTCUSD", 49999.0, 50001.0,
        1_000_000L, 0.01, 0.01, "USD", 5000.0, 20.0, 75.0)

    @Test fun exactFreshQualifiedFixtureCanReachReviewOnly() {
        assertTrue(OfficialOrderReview.blockers(draft, evidence, true, 1_005_000L).isEmpty())
        assertTrue(OfficialOrderReview.fixturePreview(draft, evidence, true, 1_005_000L)!!.contains("BTCUSD"))
        assertNull(OfficialOrderReview.fixturePreview(draft, evidence, true, 1_016_000L))
    }

    @Test fun absentOrStaleEvidenceAndAccountMismatchFailClosed() {
        assertTrue(OfficialOrderReview.blockers(draft, null, true, 1_005_000L).isNotEmpty())
        assertTrue(OfficialOrderReview.blockers(draft, evidence, true, 1_016_000L).contains("Broker quote is stale"))
        assertTrue(OfficialOrderReview.blockers(draft.copy(accountId = connection), evidence, true, 1_005_000L)
            .any { it.contains("scope") })
    }

    @Test fun protectionAndLimitsNeverGrantAnUnauthorizedDraft() {
        assertTrue(OfficialOrderReview.blockers(draft, evidence, false, 1_005_000L)
            .contains("Owner administration required"))
        assertTrue(OfficialOrderReview.blockers(draft.copy(quantity = 0.015), evidence, true, 1_005_000L)
            .any { it.contains("increment") })
        assertTrue(OfficialOrderReview.blockers(draft.copy(maxLoss = 10.0), evidence, true, 1_005_000L)
            .any { it.contains("risk") })
        assertTrue(OfficialOrderReview.blockers(draft.copy(activationPrice = null), evidence, true, 1_005_000L)
            .any { it.contains("activation") })
    }
}
