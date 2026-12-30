package com.b1ueseoyoung.forus.core

import java.time.Instant
import java.time.ZoneId
import kotlin.math.PI
import kotlin.math.asin
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt
import kotlinx.serialization.Serializable

/** 데이트 코스. 순서와 머무는 시간은 AI 나 가까운 순서로 정하고, 이동 시간과 시각은 언제나 여기서 셈한다 */
object Course {
    data class Point(val lat: Double, val lng: Double) {
        fun km(o: Point): Double {
            val r = PI / 180
            val a = sin((o.lat - lat) * r / 2).pow(2) + cos(lat * r) * cos(o.lat * r) * sin((o.lng - lng) * r / 2).pow(2)
            return 12742 * asin(min(1.0, sqrt(a)))
        }
    }
    /** 순서를 정하는 동안의 장소 하나 */
    data class Place(val name: String, val point: Point? = null, val stay: Int = stay(name), val tip: String? = null)
    /** AI 의 답. i 는 보낸 장소의 번호 */
    @Serializable
    data class Leg(val i: Int, val stay: Int, val tip: String? = null)
    /** 다 짠 코스의 한 곳. 대화로 보내는 것은 이것뿐이고 위치는 들어 있지 않다. move 는 앞의 곳에서 오는 데 걸리는 분, 위치를 찾지 못했으면 null */
    @Serializable
    data class Stop(val name: String, @Serializable(AppleTime::class) val at: Instant, val tip: String? = null, val move: Int? = null, val walk: Boolean? = null)
    data class Trip(val minutes: Int, val walk: Boolean)

    const val MOST = 6
    const val LONGEST = 20

    private val show = Regex("영화|뮤지컬|연극|공연|콘서트|경기|야구|축구")
    private val park = Regex("놀이공원|롯데월드|에버랜드|아쿠아리움")
    private val art = Regex("전시|미술관|박물관|방탈출|노래방|보드게임|볼링")
    private val meal = Regex("밥|식당|맛집|고기|초밥|파스타|우동|라멘|브런치|레스토랑|술집|와인|포차")
    internal fun stay(name: String): Int = if (park.test(name)) 240 else if (show.test(name)) 130 else if (art.test(name)) 90 else if (meal.test(name)) 75 else 60

    /** 두 곳 사이를 가는 데 걸리는 시간. 곧은 거리로 어림한다 */
    fun travel(a: Point?, b: Point?): Trip? {
        if (a == null || b == null) return null
        val km = a.km(b) * 1.3 // 길은 곧지 않다
        if (km < 1.6) return Trip(maxOf(1, ceil(km / 4.2 * 60).toInt()), true)
        val m = if (km < 40) 12 + km / 22 * 60 else 40 + km / 70 * 60
        return Trip(ceil(m / 5).toInt() * 5, false)
    }
    /** AI 에 보내는 표. 모르면 -1 */
    fun gaps(xs: List<Place>): List<List<Int>> = xs.map { a -> xs.map { b -> if (a == b) 0 else travel(a.point, b.point)?.minutes ?: -1 } }

    /** 같은 이름이 여럿이면 다른 곳들과 가까운 것을 고른다. 100km 넘게 떨어졌으면 엉뚱한 곳을 찾은 것으로 보고 비워 둔다 */
    fun settle(found: List<List<Point>>): List<Point?> {
        fun far(c: Point) = found.sumOf { xs -> min(100.0, xs.minOfOrNull { it.km(c) } ?: 0.0) }
        val hub = found.flatten().minByOrNull(::far) ?: return found.map { null }
        return found.map { xs -> xs.minByOrNull { it.km(hub) }?.takeIf { it.km(hub) <= 100 } }
    }

    /**
     * AI 없이 정하는 순서. 이름에 시각이 있으면 그 순서를 지키고, 나머지는 이동 시간의 합이 가장 짧게.
     * 위치를 모르는 곳은 아는 곳들 사이에 끼우지 않는다
     */
    fun near(xs: List<Place>, from: Instant, zone: ZoneId = ZoneId.systemDefault()): List<Int> {
        val gap = gaps(xs).map { row -> row.map { if (it < 0) 1000 else it } }
        val clock = xs.map { fixed(it.name, from, zone) }
        var best = xs.indices.toList()
        var least = Int.MAX_VALUE
        fun walk(path: List<Int>, cost: Int) {
            if (cost >= least) return
            if (path.size == xs.size) { best = path; least = cost; return }
            for (i in xs.indices) if (i !in path) {
                val late = clock[i]?.let { t -> path.any { p -> clock[p]?.let { it > t } ?: false } } ?: false
                walk(path + i, cost + (path.lastOrNull()?.let { gap[it][i] } ?: 0) + if (late) 10_000 else 0)
            }
        }
        walk(emptyList(), 0)
        return best
    }
    private fun fixed(name: String, start: Instant, zone: ZoneId): Instant? =
        Dates.clock(name)?.takeIf { it.first < 24 }?.let { (h, m) -> start.day(zone).atTime(h, m).atZone(zone).toInstant() }

    /** 달력에 적을 이름. 첫 장소에 함께 적은 시각은 뺀다: "영화 7시" → "영화 데이트" */
    fun title(first: String): String = Remember.timeless(first).let { if (it.endsWith("데이트")) it else "$it 데이트" }

    /** 정한 순서대로 시각을 적는다. 이름에 시각이 있으면 그때까지 기다리고, 나머지는 10분 단위로 올린다 */
    fun build(xs: List<Place>, from: Instant, zone: ZoneId = ZoneId.systemDefault()): List<Stop> {
        var now = from
        var last: Place? = null
        return xs.map { x ->
            val way = last?.let { travel(it.point, x.point) }
            last?.let { now = up(now.plusSeconds((it.stay + (way?.minutes ?: 20)) * 60L)) }
            fixed(x.name, from, zone)?.let { if (it > now) now = it }
            last = x
            Stop(x.name, now, x.tip, way?.minutes, way?.walk)
        }
    }
    private fun up(d: Instant): Instant = Instant.ofEpochSecond(ceil(d.toEpochMilli() / 600_000.0).toLong() * 600)

    /** AI 의 답을 장소에 옮긴다. 하나라도 빠지거나 겹치면 쓰지 않는다 */
    fun order(xs: List<Place>, legs: List<Leg>): List<Place>? {
        if (legs.map { it.i }.sorted() != xs.indices.toList()) return null
        return legs.map { l -> xs[l.i].copy(stay = l.stay.coerceIn(20, 300), tip = l.tip?.oneLine?.trim()?.cut(40)?.ifEmpty { null }) }
    }
}
