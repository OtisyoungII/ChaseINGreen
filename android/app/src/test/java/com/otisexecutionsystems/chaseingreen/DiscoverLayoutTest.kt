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

    private lateinit var host: View

    private fun render(gold: Boolean, internal: Boolean = false, banned: Boolean = false) {
        val model = ChaseModel(ApplicationProvider.getApplicationContext<Application>())
        val user = Customer("fixture",null,"gold",gold,banned,internal,false)
        val now = Instant.now()
        val row = ScanRow("BTC/USD", 10.0, now.minusSeconds(1), now.plusSeconds(120), true, "informational",
            null,null,null,null,null,null,provider="kraken",session="24h",asset="CRYPTO")
        val batch = DiscoverBatch(listOf(row),listOf(VenueSummary("crypto_com", 10, now.seconds(),
            now.seconds()+300, 3)), now.plusSeconds(120))
        seed(model,"customer",user)
        seed(model,"discoveryBatch",batch)
        seed(model,"marketScan",batch.rows)
        compose.setContent { host = LocalView.current; ChaseTheme { Surface(Modifier.fillMaxSize().padding(12.dp)) {
            DiscoverOpportunities(model) {}
        } } }
    }

    private fun verifyGold(size: String) {
        render(true)
        compose.onNodeWithText("Market movers").assertIsDisplayed()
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
        compose.onNodeWithText("Broker · All", substring = true).performClick()
        compose.onNodeWithText("Kraken").performClick()
        compose.onNodeWithText("Refresh markets").performScrollTo().assertIsDisplayed()
        compose.onNode(hasScrollToIndexAction()).performScrollToNode(hasText("BTC/USD", substring = true))
        compose.onNodeWithText("BTC/USD",substring = true).assertIsDisplayed()
    }

    @Test @Config(qualifiers = "w360dp-h740dp-mdpi")
    fun phoneGold() = verifyGold("phone")

    @Test @Config(qualifiers = "w1024dp-h768dp-land-mdpi")
    fun tabletGold() = verifyGold("tablet")

    @Test fun expiredPlanCannotShowPreviousEvidence() {
        render(false)
        compose.onNodeWithText("Discover requires verified Gold access.").assertIsDisplayed()
        compose.onNodeWithText("Market movers").assertDoesNotExist()
    }

    @Test fun bannedAdminCannotOpenMarket() {
        render(true, internal = true, banned = true)
        compose.onNodeWithText("Market movers").assertDoesNotExist()
    }
}
