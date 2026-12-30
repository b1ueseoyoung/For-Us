package com.b1ueseoyoung.forus

import android.app.Activity
import android.content.Context
import com.b1ueseoyoung.forus.core.RelayError
import com.revenuecat.purchases.CustomerInfo
import com.revenuecat.purchases.LogLevel
import com.revenuecat.purchases.Package
import com.revenuecat.purchases.PackageType
import com.revenuecat.purchases.PurchaseParams
import com.revenuecat.purchases.Purchases
import com.revenuecat.purchases.PurchasesConfiguration
import com.revenuecat.purchases.PurchasesException
import com.revenuecat.purchases.PurchasesTransactionException
import com.revenuecat.purchases.awaitLogIn
import com.revenuecat.purchases.awaitLogOut
import com.revenuecat.purchases.awaitOfferings
import com.revenuecat.purchases.awaitPurchase
import com.revenuecat.purchases.awaitRestore
import java.time.Instant
import java.util.UUID
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

/** RevenueCat 으로 여는 구독 가게. 결제는 Google Play 가 한다 */
class CatShop(context: Context, key: String, user: UUID?, private val scope: CoroutineScope) : Shop {
    private var packages: List<Package> = emptyList()
    private val cat get() = Purchases.sharedInstance

    init {
        Purchases.logLevel = LogLevel.ERROR
        Purchases.configure(PurchasesConfiguration.Builder(context, key).appUserID(user?.toString()).build())
    }

    override fun enter(user: UUID) { scope.launch { try { cat.awaitLogIn(user.toString()) } catch (_: PurchasesException) {} } }
    override fun leave() { scope.launch { try { cat.awaitLogOut() } catch (_: PurchasesException) {} } }
    override suspend fun offers(): List<Offer> = reach {
        packages = cat.awaitOfferings().current?.availablePackages.orEmpty()
        packages.mapNotNull { p ->
            val price = p.product.price.formatted
            when (p.packageType) {
                PackageType.MONTHLY -> Offer(p.identifier, "한 달", price)
                PackageType.ANNUAL -> Offer(p.identifier, "1년", price, p.product.pricePerMonth()?.let { "한 달에 ${it.formatted}" })
                else -> null
            }
        }
    }
    override suspend fun buy(id: String, from: Context): Instant? {
        val p = packages.firstOrNull { it.identifier == id } ?: return null
        return try { until(cat.awaitPurchase(PurchaseParams.Builder(from as Activity, p).build()).customerInfo) } catch (e: PurchasesTransactionException) { if (e.userCancelled) null else throw RelayError(RelayError.Why.OFFLINE) }
    }
    override suspend fun restore(): Instant? = reach { until(cat.awaitRestore()) }

    private fun until(c: CustomerInfo): Instant? = c.entitlements["pro"]?.takeIf { it.isActive }?.let { it.expirationDate?.toInstant() ?: FOREVER }
    private companion object { val FOREVER: Instant = Instant.parse("9999-12-31T00:00:00Z") }
    private inline fun <T> reach(ask: () -> T): T = try { ask() } catch (_: PurchasesException) { throw RelayError(RelayError.Why.OFFLINE) }
}
