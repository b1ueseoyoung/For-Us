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
    internal const val PART = "(?:오전|오후|새벽|아침|점심|저녁|밤)"
    internal val not = Regex("""\S{1,12}\s?말고\s*""") // "5시 말고 6시"의 앞쪽은 없는 셈 친다
    private val full = Regex("""(\d{4})[-.](\d{1,2})[-.](\d{1,2})""")
    private val monthDay = Regex("""(\d{1,2})월\s?(\d{1,2})일""")
    private val slash = Regex("""(?<![\d/.])(\d{1,2})/(\d{1,2})(?=\s|$|에|날|\()""")
    private val dot = Regex("""^(\d{1,2})\.(\d{1,2})(?=\s|에|\()""")
    private val inMonth = Regex("""(?:(이번|다음|담)\s?달\s?)(\d{1,2})일|(?<![\d월~-])(\d{1,2})일(?=에(?!\s?(?:한|\d))|날|부터|까지|\s?(?:오전|오후|새벽|아침|점심|저녁|밤)|\s?\d{1,2}시(?!간)|\s[^\n]*(?:예약|예매|약속))""")
    private val weekday = Regex("""(이번\s?주|다다음\s?주|다음\s?주|담\s?주)?\s?([일월화수목금토])(?:요일|욜)""")
    private val weekend = Regex("""(이번|다다음|다음|담)\s?(?:주\s)?주말|주말에""")
    private val tomorrow = Regex("""내일|(?<![가-힣])낼(?=\s|\d|$|은|도)""")
    private val feasts = listOf(
        Triple(Regex("""크리스마스\s?이브"""), 12, 24),
        Triple(Regex("""크리스마스|성탄절"""), 12, 25),
        Triple(Regex("""발렌타인|밸런타인"""), 2, 14),
        Triple(Regex("""화이트\s?데이"""), 3, 14),
        Triple(Regex("""빼빼로\s?데이"""), 11, 11),
        Triple(Regex("""할로윈|핼러윈"""), 10, 31),
        Triple(Regex("""어린이날"""), 5, 5),
        Triple(Regex("""새해\s?첫날|신정"""), 1, 1),
    )
    // 음력 명절은 해마다 날이 달라 적어 둔다
    private val lunar = listOf(
        Regex("""설날|구정|설\s?연휴""") to "2026-02-17 2027-02-07 2028-01-27 2029-02-13 2030-02-03 2031-01-23 2032-02-11 2033-01-31 2034-02-19 2035-02-08",
        Regex("추석|한가위") to "2026-09-25 2027-09-15 2028-10-03 2029-09-22 2030-09-12 2031-10-01 2032-09-19 2033-09-08 2034-09-27 2035-09-16",
    )
    private val time = Regex("""(?:(오전|오후|새벽|아침|점심|저녁|밤)\s?)?(?:(\d{1,2})시(?!간)|(?<![가-힣])(한|두|세|네|다섯|여섯|일곱|여덟|아홉|열한|열두|열)\s?시(?![간도])|(\d{1,2}):(\d{2})(?!\d))\s?(?:(\d{1,2})분|(반)(?=에|쯤|까|부|이|인|\s|$|[.,!?~]))?""")
    private val night = Regex("""영화|공연|콘서트|뮤지컬|연극|야구|술|한잔|맥주|소주|치맥|회식|퇴근""") // 8시부터 11시까지는 이런 말이 있으면 밤으로 읽는다
    private val hours = listOf("한", "두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉", "열", "열한", "열두")

    fun read(text: String, from: Instant, zone: ZoneId = ZoneId.systemDefault()): When? {
        val today = from.day(zone); val day = day(text, today)
        val clock = clock(text) ?: return day?.let { When(it.start(zone), false) }
        return When((day ?: today).plusDays(clock.first / 24L).atTime(clock.first % 24, clock.second).atZone(zone).toInstant(), true)
    }

    /** 말에 적힌 날. 해가 없으면 앞으로 올 가장 가까운 날이다 */
    internal fun day(raw: String, today: LocalDate): LocalDate? {
        val text = not.swap(raw.tidy, "")
        fun make(y: Int, m: Int, d: Int): LocalDate? = if (m in 1..12 && d in 1..31) LocalDate.of(y, m, 1).plusDays(d - 1L) else null
        fun next(m: Int, d: Int): LocalDate? = make(today.year, m, d)?.let { if (it < today) make(today.year + 1, m, d) else it }
        full.find(text)?.let { make(it.int(1)!!, it.int(2)!!, it.int(3)!!) }?.let { return it }
        for (rx in listOf(monthDay, slash, dot)) rx.find(text)?.let { next(it.int(1)!!, it.int(2)!!) }?.let { return it }
        inMonth.find(text)?.let { h ->
            val d = h.int(2) ?: h.int(3)!!; val month = h.group(1)
            if (d in 1..31) for (k in (if (month != null && month != "이번") 1 else 0)..3) { // 그 날이 없는 달은 건너뛴다
                val first = today.withDayOfMonth(1).plusMonths(k.toLong())
                if (d <= first.lengthOfMonth()) first.withDayOfMonth(d).let { if (it >= today || month != null) return it }
            }
        }
        when {
            "글피" in text -> return today.plusDays(3)
            "모레" in text -> return today.plusDays(2)
            tomorrow.test(text) -> return today.plusDays(1)
            "오늘" in text -> return today
        }
        val now = today.dayOfWeek.value % 7; val monday = today.minusDays((now + 6L) % 7) // 한 주는 월요일에 시작한다
        fun week(w: String): Long = if (w.startsWith("다다음")) 14 else if (w[0] in "다담") 7 else 0
        weekday.find(text)?.let { h ->
            val target = "일월화수목금토".indexOf(h.group(2)!!)
            return h.group(1)?.let { monday.plusDays((target + 6) % 7 + week(it)) } ?: today.plusDays((target - now + 7L) % 7)
        }
        weekend.find(text)?.let { h -> return maxOf(monday.plusDays(5 + (h.group(1)?.let(::week) ?: 0L)), today) }
        feasts.firstOrNull { it.first.test(text) }?.let { return next(it.second, it.third) }
        return lunar.firstOrNull { it.first.test(text) }?.second?.split(' ')?.map(LocalDate::parse)?.firstOrNull { it >= today }
    }

    /** 말에 적힌 시각. 오전, 오후가 없으면 1~7시는 오후로 본다. 밤 12시부터는 다음 날이라 24가 넘는다 */
    internal fun clock(raw: String): Pair<Int, Int>? {
        val text = not.swap(raw.tidy, "")
        val t = time.find(text) ?: return null
        val h = t.int(2) ?: t.group(3)?.let { hours.indexOf(it) + 1 } ?: t.int(4)!!
        if (h > 24) return null
        val hour = when (t.group(1)) {
            "새벽", "오전" -> h % 12 + if (h > 12) 12 else 0
            "밤" -> if (h == 12) 24 else if (h < 5) h + 24 else if (h < 12) h + 12 else h
            "아침" -> h
            null -> if (h in 1..7 || (h in 8..11 && night.test(text))) h + 12 else h
            else -> if (h < 12) h + 12 else h
        }
        return hour to if (t.group(7) != null) 30 else minOf(t.int(6) ?: t.int(5) ?: 0, 59)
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
