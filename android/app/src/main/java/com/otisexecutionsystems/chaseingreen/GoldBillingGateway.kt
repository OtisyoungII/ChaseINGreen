package com.otisexecutionsystems.chaseingreen

import android.content.Context
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.QueryProductDetailsParams

/** Catalog-only Play integration. A device purchase never grants Gold. */
internal class GoldBillingGateway(context: Context) {
    private val client = BillingClient.newBuilder(context.applicationContext)
        .setListener { _, _ -> /* Purchase updates require a verified backend contract. */ }
        .enablePendingPurchases(
            com.android.billingclient.api.PendingPurchasesParams.newBuilder()
                .enableOneTimeProducts().build()
        ).build()

    fun queryProduct(onResult: (ProductDetails?) -> Unit) {
        val productId = BuildConfig.GOLD_PRODUCT_ID
        if (productId.isBlank()) { onResult(null); return }
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingServiceDisconnected() { onResult(null) }
            override fun onBillingSetupFinished(result: BillingResult) {
                if (result.responseCode != BillingClient.BillingResponseCode.OK) {
                    onResult(null)
                    return
                }
                val params = QueryProductDetailsParams.newBuilder().setProductList(
                    listOf(QueryProductDetailsParams.Product.newBuilder()
                        .setProductId(productId)
                        .setProductType(BillingClient.ProductType.SUBS).build())
                ).build()
                client.queryProductDetailsAsync(params) { query, details ->
                    onResult(if (query.responseCode == BillingClient.BillingResponseCode.OK)
                        details.productDetailsList.firstOrNull() else null)
                }
            }
        })
    }

    fun close() = client.endConnection()
}
