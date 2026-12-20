package com.otisexecutionsystems.chaseingreen

import android.app.Activity
import android.content.Context
import com.android.billingclient.api.*

internal enum class StoreOutcome(val text: String) {
    CANCELED("Purchase canceled."),
    PENDING("Payment pending. Gold access updates after Google Play confirms payment."),
    EMPTY("No Gold subscription found for this Google Play account."),
    OWNED("Already subscribed through Google Play. Restore your purchase to check access."),
    FAILED("Google Play could not complete the request. Try again."),
    WRONG_ACCOUNT("This purchase belongs to a different ChaseINGreen account."),
    AMBIGUOUS("Multiple subscriptions need verification. Contact support before buying again.")
}

internal data class PlayVerification(val success: Boolean, val gold: Boolean,
                                     val active: Boolean, val status: String) {
    fun delivered(owner: String, profile: Customer) =
        success && gold && active && status in setOf("active", "test_active") &&
            profile.userId == owner && owner.isNotBlank() && profile.isGold &&
            !profile.isBanned && !ChaseAccessPolicy.internal(profile)
}

internal fun recurringPeriod(plan: String, period: String, recurring: Boolean): String? = when {
    !recurring -> null
    plan == "monthly" && period == "P1M" -> "month"
    plan == "yearly" && period == "P1Y" -> "year"
    else -> null
}

internal fun ProductDetails.SubscriptionOfferDetails.renewalLabel(): String? {
    if (offerId != null) return null
    val phase = pricingPhases.pricingPhaseList.singleOrNull() ?: return null
    val unit = recurringPeriod(basePlanId, phase.billingPeriod,
        phase.recurrenceMode == ProductDetails.RecurrenceMode.INFINITE_RECURRING) ?: return null
    if (phase.priceAmountMicros <= 0 || phase.formattedPrice.isBlank()) return null
    return phase.formattedPrice + " per " + unit
}

internal class PlayReceipt(val token: String, val account: String?)
internal fun storeFailure(code: Int) = when (code) {
    BillingClient.BillingResponseCode.USER_CANCELED -> StoreOutcome.CANCELED
    BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED -> StoreOutcome.OWNED
    else -> StoreOutcome.FAILED
}

internal fun validPlayBinding(value: String) = value.matches(Regex("[0-9a-f]{64}"))
internal fun matchesPlayAccount(expected: String, received: String?) =
    validPlayBinding(expected) && expected == received

internal fun canBuyGold(profile: Customer?, contextReady: Boolean, store: StoreOutcome?): Boolean =
    profile != null && !profile.userId.isNullOrBlank() && !profile.isBanned && !profile.isGold &&
        !ChaseAccessPolicy.internal(profile) && contextReady && store == StoreOutcome.EMPTY

/** The Play client only reports receipts. Access always comes from the signed-in server profile. */
internal class GoldBillingGateway(context: Context,
    private val outcome: (StoreOutcome) -> Unit,
    private val receipt: (PlayReceipt) -> Unit) {
    @Volatile private var closed = false
    private var purchaseUpdates = 0L
    private val client = BillingClient.newBuilder(context.applicationContext)
        .setListener { result, purchases ->
            purchaseUpdates++
            finish(result, purchases.orEmpty(), false)
        }
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .enableAutoServiceReconnection()
        .build()

    private fun finish(result: BillingResult, purchases: List<Purchase>, restoring: Boolean) {
        if (closed || !BuildConfig.PLAY_PURCHASES_ENABLED) return
        if (result.responseCode != BillingClient.BillingResponseCode.OK) {
            outcome(storeFailure(result.responseCode))
            return
        }
        val gold = purchases.filter { BuildConfig.GOLD_PRODUCT_ID in it.products }
        val paid = gold.filter { it.purchaseState == Purchase.PurchaseState.PURCHASED }
            .distinctBy { it.purchaseToken }
        when {
            paid.size > 1 -> outcome(StoreOutcome.AMBIGUOUS)
            paid.size == 1 -> {
                val p = paid.single()
                receipt(PlayReceipt(p.purchaseToken, p.accountIdentifiers?.obfuscatedAccountId))
            }
            gold.any { it.purchaseState == Purchase.PurchaseState.PENDING } -> outcome(StoreOutcome.PENDING)
            gold.isEmpty() && restoring -> outcome(StoreOutcome.EMPTY)
            else -> outcome(StoreOutcome.FAILED)
        }
    }

    private val waiting = mutableListOf<(Boolean) -> Unit>()
    private fun connect(callback: (Boolean) -> Unit) {
        if (closed || !BuildConfig.PLAY_PURCHASES_ENABLED) { callback(false); return }
        if (client.isReady) { callback(true); return }
        waiting.add(callback)
        if (waiting.size > 1) return
        fun complete(ok: Boolean) {
            val callbacks = waiting.toList()
            waiting.clear()
            if (!closed) callbacks.forEach { it(ok) }
        }
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingServiceDisconnected() = complete(false)
            override fun onBillingSetupFinished(result: BillingResult) =
                complete(result.responseCode == BillingClient.BillingResponseCode.OK)
        })
    }

    fun queryProduct(onResult: (ProductDetails?) -> Unit) {
        val id = BuildConfig.GOLD_PRODUCT_ID
        connect { ready ->
            if (!ready) { onResult(null); return@connect }
            val params = QueryProductDetailsParams.newBuilder().setProductList(
                listOf(QueryProductDetailsParams.Product.newBuilder()
                    .setProductId(id).setProductType(BillingClient.ProductType.SUBS).build())
            ).build()
            client.queryProductDetailsAsync(params) { query, details ->
                if (!closed) onResult(if (query.responseCode == BillingClient.BillingResponseCode.OK)
                    details.productDetailsList.singleOrNull { it.productId == id } else null)
            }
        }
    }

    fun launch(activity: Activity, product: ProductDetails, basePlanId: String, account: String): BillingResult? {
        if (closed || !validPlayBinding(account) || !BuildConfig.PLAY_PURCHASES_ENABLED || !client.isReady || activity.isFinishing || activity.isDestroyed) return null
        if (product.productId != BuildConfig.GOLD_PRODUCT_ID || basePlanId !in setOf("monthly", "yearly")) return null
        val offer = product.subscriptionOfferDetails.orEmpty()
            .singleOrNull { it.basePlanId == basePlanId && it.renewalLabel() != null } ?: return null
        val params = BillingFlowParams.ProductDetailsParams.newBuilder()
            .setProductDetails(product).setOfferToken(offer.offerToken).build()
        return client.launchBillingFlow(activity, BillingFlowParams.newBuilder()
            .setProductDetailsParamsList(listOf(params)).setObfuscatedAccountId(account).build())
    }

    fun restore() {
        connect { ready ->
            if (!ready) { outcome(StoreOutcome.FAILED); return@connect }
            val params = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.SUBS).build()
            val update = purchaseUpdates
            client.queryPurchasesAsync(params) { result, purchases ->
                // A newer checkout callback supersedes an inventory query already in flight.
                if (purchaseUpdates == update) finish(result, purchases, true)
            }
        }
    }

    fun close() {
        closed = true
        waiting.clear()
        client.endConnection()
    }
}
