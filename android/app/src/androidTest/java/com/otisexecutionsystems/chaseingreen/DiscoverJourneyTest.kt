package com.otisexecutionsystems.chaseingreen

import android.app.Application
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.unit.dp
import androidx.test.core.app.ApplicationProvider
import java.time.Instant
import org.junit.Rule
import org.junit.Test

/** Isolated rendering journey. Test data only. No account, network or order access. */
class DiscoverJourneyTest {
    @get:Rule val compose = createComposeRule()

    @Suppress("UNCHECKED_CAST")
    private fun seed(model: ChaseModel, name: String, value: Any) {
        val field = model.javaClass.getDeclaredField(name + "\$delegate").apply { isAccessible = true }
        (field.get(model) as MutableState<Any?>).value = value
    }

    @Test fun openFilterAndTap() {
        val model = ChaseModel(ApplicationProvider.getApplicationContext<Application>())
        val now = Instant.now()
        val first = ScanRow("TEST/USD", 12.5, now, now.plusSeconds(180), true,"informational",
            null,null,null,null,null,1.2,provider="kraken",identity="kraken:TESTUSD:spot",product="spot",asset="CRYPTO")
        val rows = listOf(first,
            first.copy(symbol="EVEN",identity="yahoo:EVEN",provider="yahoo",product=null,asset="STOCK",momentum=0.0),
            first.copy(symbol="FALL",identity="yahoo:FALL",provider="yahoo",product=null,asset="STOCK",momentum=-1.25))
        seed(model,"customer",Customer("fixture",null,"gold",true,false,false,false))
        seed(model,"discoveryBatch",DiscoverBatch(rows,emptyList(),now.plusSeconds(180)))
        seed(model,"marketScan",rows)
        compose.setContent {
            ChaseTheme {
                var open by remember { mutableStateOf(false) }
                Surface(Modifier.fillMaxSize().systemBarsPadding().padding(12.dp)) {
                    if (!open) Button(onClick = { model.discoverOpened = elapsed(); open = true }) { Text("Discover") }
                    else if (model.marketSymbol != null) MarketDetail(model)
                    else DiscoverOpportunities(model) {}
                }
            }
        }
        compose.onNodeWithText("Discover").performClick()
        compose.onNodeWithText("TEST/USD").assertIsDisplayed()
        compose.onNodeWithText("EVEN").assertIsDisplayed()
        compose.onNodeWithText("FALL").performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("Long").assertDoesNotExist()
        compose.onNodeWithText("Exchange · All",substring=true).performClick()
        compose.onNodeWithText("Kraken").performClick()
        compose.onNodeWithText("EVEN").assertDoesNotExist()
        compose.onNodeWithText("TEST/USD").performClick()
        compose.onNodeWithText("Kraken · spot · Crypto").assertIsDisplayed()
        compose.runOnIdle { check(model.marketObservation === first) }
    }
}
