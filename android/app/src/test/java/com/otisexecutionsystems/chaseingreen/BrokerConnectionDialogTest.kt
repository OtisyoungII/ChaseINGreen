package com.otisexecutionsystems.chaseingreen

import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createComposeRule
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** Synthetic credentials only. No network, store purchase or provider writes. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], qualifiers = "w360dp-h740dp-mdpi")
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class BrokerConnectionDialogTest {
    @get:Rule val compose = createComposeRule()

    @Test fun aquaCanEnterKeyBeforeInventoryRecoversButCannotSubmit() {
        val ready = mutableStateOf(false)
        var submitted: JSONObject? = null
        compose.setContent {
            ChaseTheme {
                BrokerConnectionDialog(RoomBroker.AQUA, false, {}) {
                    ConnectionForm(RoomBroker.AQUA, null, ready.value) { submitted = it }
                }
            }
        }
        compose.onNodeWithTag("broker-api-key").assertIsDisplayed().performTextInput("synthetic-aqua-key")
        val connect = compose.onNodeWithText("Connect Aqua / MatchTrader")
        connect.performScrollTo().assertIsNotEnabled()
        compose.runOnIdle { assertNull(submitted); ready.value = true }
        connect.assertIsEnabled().performClick()
        compose.runOnIdle {
            assertEquals("synthetic-aqua-key", submitted?.getString("token"))
            assertNotNull(java.util.UUID.fromString(submitted?.getString("intake_id")))
        }
    }

    @Test fun krakenRequiresOwnershipNameKeyAndSecret() {
        var submitted: JSONObject? = null
        compose.setContent {
            ChaseTheme {
                BrokerConnectionDialog(RoomBroker.KRAKEN, false, {}) {
                    ConnectionForm(RoomBroker.KRAKEN, null, true) { submitted = it }
                }
            }
        }
        val submit = compose.onNodeWithText("Connect Kraken")
        submit.performScrollTo().assertIsNotEnabled()
        compose.onNodeWithTag("broker-connection-name").performScrollTo().performTextInput("Fixture")
        compose.onNodeWithText("Personal").performScrollTo().performClick()
        compose.onNodeWithTag("broker-api-key").performScrollTo().performTextInput("synthetic-key")
        submit.performScrollTo().assertIsNotEnabled()
        compose.onNodeWithTag("broker-api-secret").performScrollTo().performTextInput("synthetic-secret")
        submit.performScrollTo().assertIsEnabled().performClick()
        compose.runOnIdle {
            assertEquals("Fixture", submitted?.getString("connection_name"))
            assertEquals("personal", submitted?.getString("ownership_type"))
            assertEquals("synthetic-key", submitted?.getString("api_key"))
            assertEquals("synthetic-secret", submitted?.getString("api_secret"))
        }
    }
}
