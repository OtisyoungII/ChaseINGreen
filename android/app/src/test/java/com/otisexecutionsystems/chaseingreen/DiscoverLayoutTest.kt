package com.otisexecutionsystems.chaseingreen

import android.app.Application
import androidx.compose.ui.platform.LocalView
import android.graphics.Bitmap
import android.graphics.Canvas
import android.view.View
import org.robolectric.annotation.GraphicsMode
import java.io.File
import androidx.compose.foundation.layout.*
import androidx.compose.material3.Surface
import androidx.compose.runtime.MutableState
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.unit.dp
import androidx.test.core.app.ApplicationProvider
import java.time.Instant
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

/** Isolated Android runtime, synthetic view state and no sign-in or network requests. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class DiscoverLayoutTest {
    @get:Rule val compose = createComposeRule()

    @Suppress("UNCHECKED_CAST")
    private fun seed(model: ChaseModel, name: String, value: Any) {
        val field = model.javaClass.getDeclaredField(name + "\$delegate").apply { isAccessible = true }
        (field.get(model) as MutableState<Any?>).value = value
    }

    @Test fun pageTransitionKeepsControlsInPlaceAndExpiresOldQuotes() {
        val source = VenueSummary("crypto_com", 101, 990.0, 1290.0, 1)
        val next = kotlinx.coroutines.CompletableDeferred<InstrumentPage>()
        val clock = androidx.compose.runtime.mutableStateOf(1000.0)
        val row = DiscoverInstrument("FIRST", "spot", IndicativeQuote(1.0,2.0,995.0,997.0,1010.0), "")
        val first = InstrumentPage(source, 0, 997.0,
            listOf(row) + List(99) { DiscoverInstrument("N$it", "spot", null, "Catalog only") })
        var opened: DiscoverInstrument? = null
        compose.setContent {
            Column {
                CatalogPages("fixture", source, { clock.value }, "", { offset, previous ->
                    if (offset == 0) first else {
                        check(previous === first && offset == 100)
                        next.await()
                    }
                }, { opened = it }) { throw it }
            }
        }
        compose.onNodeWithText("101 instruments", substring = true).performClick()
        compose.onNodeWithText("FIRST", substring = true).performClick()
        compose.runOnIdle { check(opened === row) }
        val button = compose.onNodeWithText("Next page")
        val position = button.fetchSemanticsNode().boundsInRoot
        button.performClick()
        compose.onNodeWithText("Reading instruments…").assertExists()
        button.assertIsNotEnabled()
        check(position == button.fetchSemanticsNode().boundsInRoot)
        compose.onNodeWithText("Reference bid", substring = true).assertExists()
        compose.runOnIdle { clock.value = 1011.0 }
        compose.onNodeWithText("Quote expired").assertExists()
        compose.onNodeWithText("Reference bid", substring = true).assertDoesNotExist()
        next.complete(InstrumentPage(source,100,997.0,listOf(row.copy(native = "LAST"))))
        compose.onNodeWithText("Instruments 101–101 of 101").assertExists()
        compose.onNodeWithText("FIRST", substring = true).assertDoesNotExist()
        compose.onNodeWithText("Previous page").performClick()
        compose.onNodeWithText("Instruments 1–100 of 101").assertExists()
    }

    @Test fun accountErrorsStayWithinSelectedAccount() {
        check(accountCoverageFailure(IncompleteAccountSnapshot()).contains("stale or incomplete"))
        check(accountCoverageFailure(IllegalArgumentException()) == "Current account coverage unavailable.")
        check(accountCoverageFailure(ApiStatus(503)) == "Current account coverage unavailable.")
        check(accountCoverageFailure(Unauthorized()).contains("Sign in"))
    }

    private lateinit var host: View

    private fun render(gold: Boolean, internal: Boolean = false, banned: Boolean = false) {
        val model = ChaseModel(ApplicationProvider.getApplicationContext<Application>())
        val user = Customer("fixture",null,"gold",gold,banned,internal,false)
        val now = Instant.now()
        val row = ScanRow("TEST/USD", 10.0, now.minusSeconds(1), now.plusSeconds(120), true, "informational",
            null,null,null,null,null,1.25,provider="kraken",session="24h",asset="CRYPTO",product="spot")
        val batch = DiscoverBatch(listOf(row,
            row.copy(symbol="FLAT",identity="flat",momentum=0.0,provider="ibkr",asset="STOCK",product=null),
            row.copy(symbol="DOWN",identity="down",momentum=-0.004,provider="ibkr",asset="STOCK",product=null)),listOf(VenueSummary("crypto_com", 10, now.seconds(),
            now.seconds()+300, 3)), now.plusSeconds(120))
        seed(model,"customer",user)
        movementProviders.forEach { provider ->
            model.movementRetry[provider] = Long.MAX_VALUE
            model.movementCache[provider] = batch.rows.filter { it.provider == provider }
        }
        compose.setContent { host = LocalView.current; ChaseTheme { Surface(Modifier.fillMaxSize().padding(12.dp)) {
            DiscoverOpportunities(model) {}
        } } }
    }

    private fun verifyGold(size: String) {
        render(true)
        compose.onNodeWithText("↑  Going Up").assertIsDisplayed()
        compose.onNodeWithText("Ranked setups").assertDoesNotExist()
        compose.onNodeWithText("Recent opportunities").assertDoesNotExist()
        val output = File("build/reports/discover/$size.png")
        requireNotNull(output.parentFile).mkdirs()
        val image = compose.runOnIdle {
            Bitmap.createBitmap(host.width, host.height, Bitmap.Config.ARGB_8888).also {
                host.draw(Canvas(it))
            }
        }
        output.outputStream().use { check(image.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)) }
        compose.onNodeWithText("→  Neutral").assertIsDisplayed()
        compose.onNodeWithText("↓  Going Down").assertIsDisplayed()
        compose.onNodeWithText("Long").assertIsDisplayed()
        compose.onNodeWithText("Exchange · All", substring = true).performClick()
        compose.onNodeWithText("Kraken").performScrollTo().performClick()
        compose.onNodeWithText("DOWN").assertDoesNotExist()
        compose.onNodeWithText("TEST/USD",substring = true).assertIsDisplayed()
    }

    @Test @Config(qualifiers = "w360dp-h740dp-mdpi")
    fun phoneGold() = verifyGold("phone")

    @Test @Config(qualifiers = "w1024dp-h768dp-land-mdpi")
    fun tabletGold() = verifyGold("tablet")

    @Test fun expiredPlanCannotShowPreviousEvidence() {
        render(false)
        compose.onNodeWithText("Discover requires verified Gold access.").assertIsDisplayed()
        compose.onNodeWithText("↑  Going Up").assertDoesNotExist()
    }

    @Test fun adminResearchIsSeparateFromMarketAndLiveChart() {
        render(false, internal = true)
        compose.onNodeWithText("↑  Going Up").assertIsDisplayed()
        compose.onNodeWithText("Ranked setups").assertDoesNotExist()
        compose.onNodeWithText("Live Market").assertDoesNotExist()
    }

    @Test fun bannedAdminCannotOpenMarket() {
        render(true, internal = true, banned = true)
        compose.onNodeWithText("↑  Going Up").assertDoesNotExist()
    }
}
