package com.b1ueseoyoung.forus.core

import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import kotlinx.serialization.Serializable

@Serializable
data class When(@Serializable(AppleTime::class) val at: Instant, val hasTime: Boolean)

fun Instant.day(zone: ZoneId = ZoneId.systemDefault()): LocalDate = atZone(zone).toLocalDate()
fun Instant.hour(zone: ZoneId = ZoneId.systemDefault()): Int = atZone(zone).hour
fun LocalDate.start(zone: ZoneId = ZoneId.systemDefault()): Instant = atStartOfDay(zone).toInstant()

/** 말에서 날짜를 읽고, 사귄 날을 센다 */
object Dates {
    private val iso = Regex("""(\d{4})[-.](\d{1,2})[-.](\d{1,2})""")
    private val monthDay = Regex("""(\d{1,2})월\s?(\d{1,2})일""")
    private val weekday = Regex("""(이번\s?주|다음\s?주)?\s?([일월화수목금토])요일""")
    private val time = Regex("""(오전|오후|아침|점심|저녁|밤)?\s?(\d{1,2})시(?!간)\s?(?:(\d{1,2})분|(반))?""")

    fun read(text: String, from: Instant, zone: ZoneId = ZoneId.systemDefault()): When? {
        val today = from.day(zone)
        fun make(y: Int, m: Int, d: Int): LocalDate? = if (m in 1..12 && d in 1..31) LocalDate.of(y, m, 1).plusDays(d - 1L) else null
        val day: LocalDate? = iso.find(text)?.let { make(it.int(1)!!, it.int(2)!!, it.int(3)!!) }
            ?: monthDay.find(text)?.let { h -> make(today.year, h.int(1)!!, h.int(2)!!)?.let { if (it < today) make(today.year + 1, h.int(1)!!, h.int(2)!!) else it } }
            ?: when {
                "모레" in text -> today.plusDays(2)
                "내일" in text -> today.plusDays(1)
                "오늘" in text -> today
                else -> weekday.find(text)?.let { h ->
                    val target = "일월화수목금토".indexOf(h.group(2)!!)
                    val now = today.dayOfWeek.value % 7
                    val week = h.group(1)
                    // 한 주는 월요일에 시작한다
                    if (week != null) today.plusDays((-((now + 6) % 7) + (target + 6) % 7 + if (week.startsWith("다음")) 7 else 0).toLong())
                    else today.plusDays(((target - now + 7) % 7).toLong())
                }
            }
        val clock = clock(text) ?: return day?.let { When(it.start(zone), false) }
        val d = (day ?: today).plusDays(if (clock.first == 24) 1 else 0)
        return When(d.atTime(clock.first % 24, clock.second).atZone(zone).toInstant(), true)
    }

    /** 말에 적힌 시각. 오전, 오후가 없으면 1~7시는 오후로 본다 */
    internal fun clock(text: String): Pair<Int, Int>? {
        val t = time.find(text) ?: return null
        val hour = t.int(2)!!
        if (hour > 24) return null
        val pm = t.group(1)?.let { it in "오후점심저녁밤" } ?: (hour in 1..7)
        return (if (hour < 12 && pm) hour + 12 else hour) to if (t.group(4) != null) 30 else minOf(t.int(3) ?: 0, 59)
    }

    /** 사귄 날이 1일 */
    fun count(from: Instant, to: Instant, zone: ZoneId = ZoneId.systemDefault()): Int = count(from.day(zone), to.day(zone))
    fun count(from: LocalDate, to: LocalDate): Int = ChronoUnit.DAYS.between(from, to).toInt() + 1

    /** 만 18세가 되는 날. AI 는 이날부터 쓸 수 있다. 2월 29일에 태어났으면 평년에는 3월 1일이다 */
    fun grown(born: LocalDate): LocalDate = born.plusYears(18).let { if (it.dayOfMonth == born.dayOfMonth) it else it.plusDays(1) }

    data class Birthday(val label: String, val date: LocalDate)
    data class Milestone(val label: String, val at: LocalDate, val left: Int)

    /** 다가오는 기념일: 100일 단위, 주년, 생일을 가까운 순서로 */
    fun milestones(start: LocalDate, today: LocalDate, births: List<Birthday> = emptyList()): List<Milestone> {
        val hundred = (maxOf(count(start, today), 1) + 99) / 100 * 100
        fun yearly(d: LocalDate, least: Int): Pair<Int, LocalDate> {
            val years = maxOf(least, today.year - d.year)
            return d.plusYears(years.toLong()).let { if (it < today) years + 1 to d.plusYears(years + 1L) else years to it }
        }
        val out = mutableListOf("${hundred}일" to start.plusDays(hundred - 1L))
        yearly(start, 1).let { (n, at) -> out += "${n}주년" to at }
        births.forEach { out += it.label to yearly(it.date, 0).second }
        return out.map { (label, at) -> Milestone(label, at, ChronoUnit.DAYS.between(today, at).toInt()) }.sortedBy { it.at }
    }

    data class Day(val date: LocalDate, val together: Int, val marks: List<String>) { val number: Int get() = date.dayOfMonth }
    /** blanks 는 1일 앞의 빈칸 수(일요일 시작) */
    data class Month(val blanks: Int, val days: List<Day>)

    fun month(of: LocalDate, start: LocalDate?, births: List<Birthday> = emptyList()): Month {
        val first = of.withDayOfMonth(1)
        fun same(a: LocalDate, b: LocalDate) = a.month == b.month && a.dayOfMonth == b.dayOfMonth
        return Month(first.dayOfWeek.value % 7, (0 until first.lengthOfMonth()).map { i ->
            val d = first.plusDays(i.toLong())
            val marks = mutableListOf<String>()
            var n = 0
            if (start != null) {
                n = count(start, d)
                val years = d.year - start.year
                if (n == 1) marks += "사귄 날"
                if (n > 0 && n % 100 == 0) marks += "${n}일"
                if (years > 0 && same(d, start)) marks += "${years}주년"
            }
            births.filter { same(d, it.date) }.forEach { marks += it.label }
            Day(d, n, marks)
        })
    }
}

/** 시각을 분까지 */
internal fun hm(raw: String): LocalTime? = Regex("""(\d{1,2}):(\d{2})""").matchEntire(raw)?.let { h -> if (h.int(1)!! < 24 && h.int(2)!! < 60) LocalTime.of(h.int(1)!!, h.int(2)!!) else null }
