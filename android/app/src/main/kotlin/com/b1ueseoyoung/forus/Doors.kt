package com.b1ueseoyoung.forus

import android.content.Context
import android.location.Address
import android.location.Geocoder
import android.os.Build
import com.b1ueseoyoung.forus.core.Course
import java.time.Instant
import java.util.Locale
import java.util.UUID
import kotlin.coroutines.resume
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

enum class Way(val key: String) { KAKAO("kakao"), GOOGLE("google") }

/** 로그인하는 문 */
interface Door {
    /** 로그인한 사람. 하다가 그만두면 null */
    suspend fun enter(way: Way, from: Context): UUID?
    suspend fun leave()
}

data class Offer(val id: String, val name: String, val price: String, val note: String? = null)

/** 구독 가게. 한 사람이 사면 서버가 두 사람 모두에게 열어 준다 */
interface Shop {
    fun enter(user: UUID)
    fun leave()
    suspend fun offers(): List<Offer>
    /** 산 구독이 끝나는 때. 그만두면 null */
    suspend fun buy(id: String, from: Context): Instant?
    /** 전에 산 구독을 찾는다. 없으면 null */
    suspend fun restore(): Instant?
}

/** 이름으로 장소의 위치를 찾는다. 이름마다 후보 몇 곳을 돌려주고, 찾지 못하면 비워 둔다 */
fun interface Atlas { suspend fun find(names: List<String>): List<List<Course.Point>> }

/** 휴대폰에 있는 지도. 열쇠나 위치 권한이 필요 없다 */
class PhoneAtlas(private val context: Context) : Atlas {
    override suspend fun find(names: List<String>): List<List<Course.Point>> = coroutineScope {
        names.map { n -> async { if (n.isEmpty() || !Geocoder.isPresent()) emptyList() else withTimeoutOrNull(6000) { one(n) }.orEmpty() } }.awaitAll() // 느리면 위치 없이 정한다
    }
    private suspend fun one(name: String): List<Course.Point> {
        val map = Geocoder(context, Locale.KOREA)
        val found = if (Build.VERSION.SDK_INT >= 33) suspendCancellableCoroutine<List<Address>> { c ->
            map.getFromLocationName(name, 5, SOUTH, WEST, NORTH, EAST, object : Geocoder.GeocodeListener {
                override fun onGeocode(addresses: MutableList<Address>) { if (c.isActive) c.resume(addresses) }
                override fun onError(message: String?) { if (c.isActive) c.resume(emptyList()) }
            })
        } else withContext(Dispatchers.IO) { @Suppress("DEPRECATION") runCatching { map.getFromLocationName(name, 5, SOUTH, WEST, NORTH, EAST) }.getOrNull().orEmpty() }
        return found.map { Course.Point(it.latitude, it.longitude) }
    }
    private companion object { const val SOUTH = 33.0; const val WEST = 124.5; const val NORTH = 38.9; const val EAST = 131.9 } // 우리나라
}
