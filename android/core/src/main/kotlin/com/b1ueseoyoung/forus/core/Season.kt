package com.b1ueseoyoung.forus.core

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import java.util.UUID
import kotlin.math.roundToInt

/** 겨울(12~2월), 봄(3~5월), 여름(6~8월), 가을(9~11월) */
enum class Season(val label: String) { WINTER("겨울"), SPRING("봄"), SUMMER("여름"), AUTUMN("가을") }

/** 계절 하나의 기간. to 는 다음 계절이 시작하는 때이고, 아직 끝나지 않았으면 지금이다 */
data class Term(val season: Season, val year: Int, val from: Instant, val to: Instant) {
    val id: String get() = "$year ${season.name.lowercase()}"
    companion object {
        /** 지금 계절에서 back 번 거슬러 올라간 계절 */
        fun at(now: Instant, back: Int = 0, zone: ZoneId = ZoneId.systemDefault()): Term {
            val d = now.day(zone).withDayOfMonth(1)
            val from = d.minusMonths(d.monthValue % 3 + 3L * back) // 1월과 2월은 지난해 12월에 시작한 겨울이다
            return Term(Season.entries[from.monthValue % 12 / 3], from.year, from.start(zone), minOf(from.plusMonths(3).start(zone), now))
        }
        /** 오늘 하루만 */
        fun today(now: Instant, zone: ZoneId = ZoneId.systemDefault()): Term = at(now, zone = zone).copy(from = now.day(zone).start(zone))
        /** 계절이 바뀌고 두 주 동안만 지난 계절의 리포트를 알린다 */
        fun fresh(now: Instant, zone: ZoneId = ZoneId.systemDefault()): Term? =
            if (now < at(now, zone = zone).from.day(zone).plusDays(14).start(zone)) at(now, 1, zone) else null
        /** 처음 이야기한 때까지의 지난 계절, 가까운 것부터. 아직 끝나지 않은 이번 계절은 뺀다 */
        fun past(now: Instant, since: Instant, zone: ZoneId = ZoneId.systemDefault()): List<Term> =
            generateSequence(1) { it + 1 }.map { at(now, it, zone) }.takeWhile { it.to > since }.toList()
    }
}

/** 리포트가 읽는 말 한마디. 글이 없으면 사진이다. emoji 는 두 사람이 붙인 반응 */
data class Talk(val mine: Boolean, val at: Instant, val text: String? = null, val emoji: List<String> = emptyList(), val id: UUID = UUID.randomUUID())

data class Both<T>(val mine: T, val yours: T) { operator fun get(isMine: Boolean): T = if (isMine) mine else yours }
val Both<Int>.sum: Int get() = mine + yours

/** 한 계절의 대화에서 센 것. 모두 휴대폰 안에서 세고, 나만 보는 메모는 넣지 않는다 */
class Recap(all: List<Talk>, plans: List<Walk>, term: Term, zone: ZoneId = ZoneId.systemDefault()) {
    data class Topic(val label: String, val n: Int)
    data class Day(val at: LocalDate, val n: Both<Int>)
    data class Walk(val at: Instant, val label: String)
    data class Quote(val text: String, val mine: Boolean, val at: Instant, val length: Int, val emoji: String?)
    data class Persona(val name: String, val line: String)

    val count: Int
    val by: Both<Int>
    val topics: List<Topic>
    /** 반응이 많은 사진부터 */
    val photos: List<UUID>
    /** 약속이 있었거나 사진을 남긴 날의 수와, 그 가운데 이름이 있는 날 */
    val days: Int
    val walks: List<Walk>
    val hours: List<Both<Int>>
    val peakHour: Int
    val latest: Instant?
    /** 웃음소리를 모두 이은 것, 상대를 더 웃긴 사람(mine), 제일 많이 한 얘기에 나온 말 */
    val giggle: String
    val funny: Boolean?
    val words: List<String>
    /** 하루의 첫 말, 글자 수, 챙겨 준 말, 답장까지 걸린 분, 자정을 넘긴 밤 */
    val opener: Both<Int>
    val chars: Both<Int>
    val care: Both<Int>
    val warm: List<String>
    val reply: Both<Int?>
    val nights: Int
    val daily: List<Day>
    val weeks: List<Day>
    val hot: Day?
    val hello: Quote?
    val long: Quote?
    val loved: Quote?
    val persona: Persona

    private class Tally { var mine = 0; var yours = 0; fun add(isMine: Boolean, n: Int = 1) { if (isMine) mine += n else yours += n }; val both get() = Both(mine, yours) }
    private class Said(val talk: Talk, val text: String)

    init {
        val talks = all.filter { it.at >= term.from && it.at <= term.to }.sortedBy { it.at }
        val texts = talks.mapNotNull { t -> t.text?.let { Said(t, it.whole) } }
        fun quote(m: Said?): Quote? = m?.let { Quote(Mask.apply(it.text).text, it.talk.mine, it.talk.at, size(it.text), it.talk.emoji.firstOrNull()) }
        count = talks.size

        // 무슨 얘기를 했나
        val ranked = kinds.map { k -> k to texts.count { k.rx.test(it.text) } }.filter { it.second > 0 }.sortedByDescending { it.second }
        topics = ranked.take(5).map { (k, n) -> Topic(k.label, n) }
        words = ranked.firstOrNull()?.let { (top, _) ->
            texts.flatMap { m -> top.rx.findAll(m.text).map { if (miss.test(it.value)) "보고 싶다" else it.value } }.filter { !plain.test(it) }.distinct()
        } ?: emptyList()

        // 어디서 무엇을 했나
        val shots = talks.filter { it.text == null }
        photos = shots.sortedWith(compareByDescending<Talk> { it.emoji.size }.thenByDescending { it.at }).map { it.id }
        val named = mutableMapOf<LocalDate, String>()
        for (p in plans) if (p.at >= term.from && p.at <= term.to) named.getOrPut(p.at.day(zone)) { p.label }
        for (d in shots.map { it.at.day(zone) }.toSet()) named.getOrPut(d) { texts.firstNotNullOfOrNull { m -> if (m.talk.at.day(zone) == d) Remember.spot(m.text) else null } ?: "" }
        days = named.size
        walks = named.filterValues { it.isNotEmpty() }.map { (d, label) -> Walk(d.start(zone), label) }.sortedBy { it.at }

        // 날마다, 때마다
        val first = term.from.day(zone)
        val span = maxOf(ChronoUnit.DAYS.between(first, term.to.minusSeconds(1).day(zone)).toInt(), 0) + 1
        val each = List(span) { Tally() }
        val clock = List(24) { Tally() }
        val total = Tally(); val opened = Tally(); val typed = Tally(); val cared = Tally(); val laughed = Tally()
        val gaps = Both(mutableListOf<Double>(), mutableListOf<Double>())
        val dawn = mutableSetOf<LocalDate>()
        val kindly = linkedSetOf<String>()
        val laughs = StringBuilder()
        val spoke = booleanArrayOf(false, false) // 상대, 나
        var early = 0
        var lateness: Instant? = null
        var last: Talk? = null
        fun late(d: Instant): Int = d.atZone(zone).let { (it.hour + 19) % 24 * 60 + it.minute } // 새벽 5시부터 센 분
        fun shifted(d: Instant): LocalDate = d.minusSeconds(5 * 3600).day(zone) // 하루는 새벽 5시에 바뀐다
        for (t in talks) {
            val h = t.at.hour(zone)
            val text = t.text?.whole ?: ""
            total.add(t.mine); clock[h].add(t.mine)
            each.getOrNull(ChronoUnit.DAYS.between(first, t.at.day(zone)).toInt())?.add(t.mine)
            val before = last
            if (before == null || shifted(before.at) != shifted(t.at)) { opened.add(t.mine); if (h in 5..8) early++ }
            if (before != null && before.mine != t.mine) { val s = ChronoUnit.MILLIS.between(before.at, t.at) / 1000.0; if (s < 6 * 3600) gaps[t.mine].add(s) }
            typed.add(t.mine, size(text))
            val kind = caring.findAll(text).map { it.value }.toList()
            if (kind.isNotEmpty()) { cared.add(t.mine); kindly += kind }
            if (h < 5) dawn += t.at.day(zone)
            if ((h >= 22 || h < 5) && (lateness == null || late(t.at) > late(lateness))) lateness = t.at
            val ha = laugh.findAll(text).joinToString("") { it.value }
            if (ha.isNotEmpty()) { laughs.append(ha); if (spoke[if (t.mine) 0 else 1]) laughed.add(!t.mine) } // 직전에 상대가 한 말이 웃긴 말이다
            spoke[if (t.mine) 1 else 0] = true
            last = t
        }
        by = total.both; opener = opened.both; chars = typed.both; care = cared.both; warm = kindly.toList(); giggle = laughs.toString(); latest = lateness
        hours = clock.map { it.both }
        daily = each.mapIndexed { i, n -> Day(first.plusDays(i.toLong()), n.both) }
        nights = dawn.size
        funny = if (laughed.mine == laughed.yours) null else laughed.mine > laughed.yours
        peakHour = hours.indices.maxByOrNull { hours[it].sum }!!
        hot = daily.maxByOrNull { it.n.sum }
        weeks = daily.chunked(7).map { w -> Day(w[0].at, Both(w.sumOf { it.n.mine }, w.sumOf { it.n.yours })) }
        fun middle(xs: List<Double>): Int? = if (xs.size < 3) null else maxOf(1, (xs.sorted()[xs.size / 2] / 60).roundToInt()) // 답장이 세 번은 넘어야 센다
        reply = Both(middle(gaps.mine), middle(gaps.yours))

        hello = quote(texts.firstOrNull())
        long = quote(texts.maxByOrNull { it.text.letters })
        loved = quote(texts.filter { it.talk.emoji.isNotEmpty() }.maxWithOrNull(compareBy({ it.talk.emoji.size }, { it.talk.at })))

        // 둘의 별명: 보통 커플이 할 만큼보다 제일 유난히 많이 한 것으로 고른다.
        // 말은 주고받은 말의 수에, 산책과 밤은 날수에 견주므로 대화가 많다고 유리하지 않다.
        // 여기 적힌 보통 커플의 비율은 어림한 값이라, 쓰는 사람이 생기면 다시 맞춰야 한다
        val lines = texts.size
        val now = term.season
        fun extra(n: Int, usual: Double, of: Int): Double = n / (of * usual + 3) // 3 은 한두 번 한 것이 뽑히지 않게 한다
        fun quick(xs: List<Double>): Double = extra(xs.count { it <= 60 }, 0.35, xs.size)
        var best = 0.0
        var who = Persona("조용한 단짝", "말은 적어도 매일 찾는 사이")
        fun run(name: String, line: String, score: Double, home: Season? = null, only: Boolean = false) {
            if (only && home != now) return
            val s = if (home == now) score * 1.4 else score // 그 계절다운 별명을 조금 앞세운다
            if (s > best) { best = s; who = Persona(name, line) }
        }
        val strolls = texts.count { "산책" in it.text } // 산책을 자주 하는 것은 운동 메이트가 아니라 산책단이다
        for ((k, n) in ranked) if (k.label != FOOD || now != Season.AUTUMN) run(k.persona.name, k.persona.line, extra(if (k.label == SPORT) maxOf(0, n - strolls) else n, k.usual, lines), if (k.label == LONGING) Season.WINTER else null)
        ranked.firstOrNull { it.first.label == FOOD }?.let { (food, n) ->
            val supper = texts.count { food.rx.test(it.text) && (it.talk.at.hour(zone) + 5) % 24 < 10 } // 저녁 7시부터 새벽 5시
            run("천고마비 클럽", "하늘은 높고 우리는 배부른 사이", extra(n, food.usual, lines), Season.AUTUMN, true)
            run("야식 원정대", "밤이 되면 입맛이 통하는 사이", extra(supper, food.usual / 2, lines))
        }
        run("웃음 버튼 한 쌍", "말끝마다 ㅋ가 붙는 사이", extra(texts.count { giggles.test(it.text) }, 0.25, lines), Season.SUMMER)
        run("봄볕 산책단", "날이 풀리면 신발부터 신는 사이", maxOf(extra(walks.size, 0.1, span), extra(strolls, 0.008, lines)), Season.SPRING, true)
        run("아침 인사 당번", "눈뜨면 서로부터 찾는 사이", extra(early, 0.35, span), Season.SPRING, true)
        run("열대야 수다파", "자정이 지나야 진짜 얘기가 나오는 사이", extra(nights, 0.2, span), Season.SUMMER, true)
        run("번개 답장 듀오", "읽자마자 답이 오는 사이", minOf(quick(gaps.mine), quick(gaps.yours)), Season.SUMMER, true)
        run("가을 편지 동호회", "할 말이 있으면 길게 쓰는 사이", extra(texts.count { size(it.text) > 49 }, 0.006, lines), Season.AUTUMN, true)
        run("인간 핫팩 한 쌍", "서로를 챙기느라 바쁜 사이", extra(care.sum, 0.02, lines), Season.WINTER, true)
        persona = who
    }

    /** 제일 많이 이야기한 때. "밤 10시" */
    val peak: String?
        get() {
            val h = peakHour
            val part = if (h < 5) "새벽" else if (h < 9) "아침" else if (h < 12) "오전" else if (h < 17) "낮" else if (h < 21) "저녁" else "밤"
            return if (count == 0) null else "$part ${if (h % 12 == 0) 12 else h % 12}시"
        }

    /** usual 은 보통 커플의 말 가운데 이 얘기의 비율로 어림한 값 */
    private class Kind(val label: String, rx: String, name: String, line: String, val usual: Double) { val rx = Regex(rx); val persona = Persona(name, line) }
    private companion object {
        fun size(s: String): Int = s.filterNot { it.isWhitespace() }.letters

        const val FOOD = "먹는 얘기"
        const val LONGING = "보고 싶다는 말"
        const val SPORT = "운동 얘기"
        // 리포트는 남에게 보일 수 있으므로 건강 얘기처럼 민감한 주제는 일부러 넣지 않았다
        val kinds = listOf(
            Kind(FOOD, "밥|먹|맛집|배고|배불|커피|카페|우동|라면|치킨|피자|고기|김밥|떡볶이|초밥|짜장면|짬뽕|마라탕|파스타|붕어빵|디저트|점심은|저녁은|국물|안주|맥주", "맛집 탐사대", "다음에 뭐 먹을지가 제일 중요한 사이", 0.06),
            Kind("만날 약속", """만나|만날|볼까|보자|갈까|가자|데이트|출발|도착|\d시에""", "번개 모임 회장단", "볼까? 하면 벌써 신발 신는 사이", 0.04),
            Kind("일 얘기", "회의|회사|출근|퇴근|야근|팀장|업무|과제|시험|학교|수업", "퇴근 응원단", "서로의 퇴근을 제일 기다리는 사이", 0.03),
            Kind(LONGING, """(?<![가-힣])보고\s?싶|사랑해|좋아해|안아 ?[줘주]""", "자석 한 쌍", "떨어져 있으면 티가 나는 사이", 0.03),
            Kind("드라마·영화 얘기", "드라마|영화|넷플릭스|시즌|유튜브", "정주행 메이트", "다음 화는 꼭 같이 보는 사이", 0.01),
            Kind("여행 얘기", "여행|비행기|숙소|호텔|제주|바다|기차", "벌써 떠난 둘", "마음은 이미 공항에 있는 사이", 0.008),
            Kind("잠 얘기", "잠이|잠들|졸려|졸리|낮잠|늦잠|일어났|푹 자|잘 자", "새벽 보초병", "잘 자라고 하고 30분 더 얘기하는 사이", 0.03),
            Kind("게임 얘기", "게임|한 판|롤 ", "한 판만 더 클럽", "마지막 판이 늘 마지막이 아닌 사이", 0.005),
            Kind(SPORT, "운동|헬스|러닝|산책|필라테스", "운동 메이트", "한다면 어쨌든 하는 사이", 0.005),
            Kind("쇼핑 얘기", "쇼핑|택배|샀어|살까|세일", "장바구니 공동체", "살까 말까를 같이 고민하는 사이", 0.008),
            Kind("음악 얘기", "노래|음악|콘서트|플레이리스트", "이어폰 한 쪽씩", "노래 한 곡이면 하루가 통하는 사이", 0.004),
        )
        val plain = Regex("""^(?:먹|밥|배고|배불|만나|만날|볼까|보자|갈까|가자|출발|도착|점심은|저녁은|\d시에|잠이|잠들|일어났|푹 자|잘 자|샀어|살까|한 판|롤 )${'$'}""")
        val miss = Regex("""^보고\s?싶${'$'}""")
        val laugh = Regex("[ㅋㅎ]{2,}")
        val giggles = Regex("ㅋㅋ|ㅎㅎ")
        val caring = Regex("따뜻하게 입고|감기 조심(?:해)?|조심히(?: 와| 가| 들어가)?|푹 자|푹 쉬어|잘 자|밥 챙겨(?: 먹어)?|챙겨 먹(?:어|고|자)|약 먹(?:어|고|자|었어)|아프지 마|고생했어|수고했어|천천히 와|도착하면 연락해|우산 챙겨|핫팩|목도리|장갑|무리하지 마|데리러 (?:갈게|갈까|와)|걱정 마")
    }
}
