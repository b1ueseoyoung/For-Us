package com.b1ueseoyoung.forus.core

import java.time.Instant
import java.time.ZoneId
import kotlinx.serialization.Serializable

/** 위젯과 알림이 보는 요약 */
@Serializable
data class Glance(
    val partner: String, val me: Tint, val you: Tint, @Serializable(AppleTime::class) val start: Instant,
    /** 상대의 마지막 말 */
    val last: Said? = null,
    /** 앞으로의 약속, 가까운 것부터 */
    val plans: List<Coming> = emptyList(),
) {
    @Serializable
    data class Said(val text: String, @Serializable(AppleTime::class) val at: Instant)
    @Serializable
    data class Coming(val name: String, val time: When)

    fun days(now: Instant, zone: ZoneId = ZoneId.systemDefault()): Int = Dates.count(start, now, zone)
    /** 다음 약속. 시간이 있으면 한 시간이 지날 때까지, 없으면 그날 내내 보인다 */
    fun next(now: Instant, zone: ZoneId = ZoneId.systemDefault()): Coming? = plans.firstOrNull { end(it, zone) > now }
    private fun end(p: Coming, zone: ZoneId): Instant = if (p.time.hasTime) p.time.at.plusSeconds(3600) else p.time.at.day(zone).plusDays(1).start(zone)
    /** 앱이 켜지지 않아도 위젯이 바뀌어야 하는 때: 지금, 다가오는 자정들, 약속이 끝나는 때 */
    fun moments(now: Instant, zone: ZoneId = ZoneId.systemDefault()): List<Instant> {
        val nights = (1L..7L).map { now.day(zone).plusDays(it).start(zone) }
        return listOf(now) + (nights + plans.map { end(it, zone) }.filter { it > now && it < nights.last() }).toSortedSet()
    }
    /** 알림으로 온 말을 적는다. 약속은 앱이 열릴 때 바뀐다 */
    fun hear(kind: String, text: String, at: Instant): Glance = if (kind == "text" || kind == "photo") copy(last = Said(text.ifEmpty { "사진을 보냈어요" }, at)) else this
}
