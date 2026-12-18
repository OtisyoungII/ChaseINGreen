package com.otisexecutionsystems.chaseingreen

import android.app.Activity
import android.content.Context
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingFlowParams
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.Purchase
import com.android.billingclient.api.QueryProductDetailsParams
import com.android.billingclient.api.QueryPurchasesParams

/** Play is only a purchase transport. The backend alone determines Gold access. */
internal class GoldBillingGateway(context: Context, private val onPurchaseToken: (String) -> Unit) {
    private val client = BillingClient.newBuilder(context.applicationContext)
        .setListener { result, purchases ->
            if (result.responseCode == BillingClient.BillingResponseCode.OK)
                purchases.orEmpty().filter { BuildConfig.PLAY_PURCHASES_ENABLED && BuildConfig.GOLD_PRODUCT_ID in it.products && it.purchaseState == Purchase.PurchaseState.PURCHASED }
                    .forEach { onPurchaseToken(it.purchaseToken) }
        }
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .build()

    private fun connect(onReady: () -> Unit, onFailure: () -> Unit) {
        if (client.isReady) { onReady(); return }
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingServiceDisconnected() = onFailure()
            override fun onBillingSetupFinished(result: BillingResult) {
                if (result.responseCode == BillingClient.BillingResponseCode.OK) onReady()
                else onFailure()
            }
        })
    }

    fun queryProduct(onResult: (ProductDetails?) -> Unit) {
        val productId = BuildConfig.GOLD_PRODUCT_ID
        if (productId.isBlank()) { onResult(null); return }
        connect({
            val params = QueryProductDetailsParams.newBuilder().setProductList(
                listOf(QueryProductDetailsParams.Product.newBuilder()
                    .setProductId(productId)
                    .setProductType(BillingClient.ProductType.SUBS).build())
            ).build()
            client.queryProductDetailsAsync(params) { query, details ->
                onResult(if (query.responseCode == BillingClient.BillingResponseCode.OK)
                    details.productDetailsList.firstOrNull() else null)
            }
        }, { onResult(null) })
    }

    fun launch(activity: Activity, product: ProductDetails, basePlanId: String,
               obfuscatedAccountId: String): Boolean {
        if (!BuildConfig.PLAY_PURCHASES_ENABLED || !client.isReady) return false
        if (product.productId != BuildConfig.GOLD_PRODUCT_ID || basePlanId !in setOf("monthly", "yearly")) return false
        val offer = product.subscriptionOfferDetails.orEmpty()
            .firstOrNull { it.basePlanId == basePlanId && it.offerId == null } ?: return false
        val productParams = BillingFlowParams.ProductDetailsParams.newBuilder()
            .setProductDetails(product).setOfferToken(offer.offerToken).build()
        val flow = BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(productParams))
            .setObfuscatedAccountId(obfuscatedAccountId).build()
        return client.launchBillingFlow(activity, flow).responseCode == BillingClient.BillingResponseCode.OK
    }

    fun restore() {
        if (!BuildConfig.PLAY_PURCHASES_ENABLED) return
        connect({
            val params = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.SUBS).build()
            client.queryPurchasesAsync(params) { result, purchases ->
                if (result.responseCode == BillingClient.BillingResponseCode.OK)
                    purchases.filter { BuildConfig.PLAY_PURCHASES_ENABLED && BuildConfig.GOLD_PRODUCT_ID in it.products && it.purchaseState == Purchase.PurchaseState.PURCHASED }
                        .forEach { onPurchaseToken(it.purchaseToken) }
            }
        }, {})
    }

    fun close() = client.endConnection()
}
