package com.b1ueseoyoung.forus

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import com.b1ueseoyoung.forus.core.Answer
import com.b1ueseoyoung.forus.core.Card
import com.b1ueseoyoung.forus.core.Course
import com.b1ueseoyoung.forus.core.Envelope
import com.b1ueseoyoung.forus.core.Play
import com.b1ueseoyoung.forus.core.Plus
import com.b1ueseoyoung.forus.core.Relay
import com.b1ueseoyoung.forus.core.RelayError
import com.b1ueseoyoung.forus.core.Remember
import com.b1ueseoyoung.forus.core.Season
import com.b1ueseoyoung.forus.core.Term
import com.b1ueseoyoung.forus.core.Thought
import com.b1ueseoyoung.forus.core.Tint
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.start
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import java.util.UUID
import kotlin.math.ceil
import kotlinx.coroutines.delay

/**
 * 서버 없이 화면을 볼 때 쓰는 가짜 상대. 배포용 빌드에는 들어가지 않는다.
 * demo 는 어디까지 진행한 상태로 켤지(hello, name, code, chat)이고, 나머지는 켜고 끄는 값이다
 */
fun demo(app: ForUS, intent: Intent?): Store? {
    fun flag(name: String) = intent?.hasExtra(name) == true
    val step = intent?.getStringExtra("demo") ?: "hello"
    Launch.season = intent?.getStringExtra("season")?.let { s -> Season.entries.find { it.name.equals(s, true) } }
    val box = Shelf(app, null, File(app.cacheDir, "demo")).apply { clear() }
    val start = LocalDate.now().minusDays(284).start()
    if (step == "chat") box.all { talk(box); if (flag("past")) past(box, start) }
    val linked = if (step == "chat" && !flag("ended")) start else null
    val s = Store(DemoRelay(linked, flag("ai"), flag("play")), box, null, app.scope, DemoDoor, DemoShop, DemoAtlas)
    if (step != "hello") s.edit { copy(signed = true) }
    if (flag("dark")) s.prefer { copy(shade = Store.Prefs.Shade.DARK) }
    var no = flag("locked") // 처음 한 번은 그만둔 것처럼 해서 잠긴 화면을 보여 준다
    Lock.check = { a, done -> a.window.decorView.postDelayed({ val yes = !no; no = false; done(yes) }, 400) }
    if (no) { s.prefer { copy(lock = true) }; s.shut = true }
    val tints = intent?.getStringExtra("tints").orEmpty().split(",").mapNotNull { t -> Tint.entries.find { it.name.equals(t, true) } } // 나, 상대
    if (step == "code" || step == "chat") s.introduce("지우", tints.firstOrNull() ?: Tint.APRICOT)
    if (step == "chat") s.edit { copy(start = start, you = Card("민호", tints.lastOrNull() ?: Tint.LILAC, "오늘은 칼퇴"), ended = flag("ended")) }
    return s
}

private class DemoRelay(private var day: Instant?, override val thinks: Boolean, play: Boolean) : Relay {
    private val box = mutableListOf<Pair<Instant, Envelope>>()
    private var left = 12
    init { if (play) put(1.0, Envelope.Body.play(Play.wheel(listOf("우동", "마라탕", "치킨", "피자", "김치찌개")))) }
    private fun put(after: Double, body: Envelope.Body) { box += now().plusMillis((after * 1000).toLong()) to Envelope(UUID.randomUUID(), now(), body) }

    override suspend fun invite() = "482913"
    override suspend fun accept(code: String) {
        if (code == "482913") throw RelayError(RelayError.Why.OWN)
        if (code == "000000") throw RelayError(RelayError.Why.NOT_FOUND)
        day = now(); put(0.0, Envelope.Body.card(Card("민호", Tint.LILAC, "오늘은 칼퇴")))
    }
    override suspend fun linked() = day
    override suspend fun send(id: UUID, body: Envelope.Body) { if (body.kind == "text" || body.kind == "photo") { put(0.4, Envelope.Body.got(listOf(id), emptyList())); put(1.2, Envelope.Body.read(listOf(id))) } }
    override suspend fun pull(): List<Envelope> = box.filter { it.first <= now() }.map { it.second }
    override suspend fun ack(ids: List<UUID>) { box.removeAll { it.second.id in ids } }
    override suspend fun leave() { day = null }
    override suspend fun erase() { day = null }
    override fun link(code: String) = "https://example.com/join?c=$code"
    override suspend fun plus() = Plus(left, null)
    private suspend fun count() { delay(1200); if (left == 0) throw RelayError(RelayError.Why.USED_UP); left -= 1 }
    /** 진짜 AI 대신 정해 둔 답을 준다 */
    override suspend fun think(text: String, at: Instant): Answer<Thought> {
        count()
        val plan = Remember.detect(text, at) == Remember.Kind.PLAN
        return Answer(Thought(if (plan) "plan" else "note", "기억할 것", if (plan) "성수역에서 저녁 데이트" else "AI가 정리한 메모", "speaker", place = if (plan) "성수역" else null), left)
    }
    /** 받은 순서를 뒤집어서 AI 가 정했다는 것이 보이게 한다 */
    override suspend fun route(places: List<String>, gaps: List<List<Int>>, at: Instant): Answer<List<Course.Leg>> {
        count()
        val tips = listOf("햇살이 좋을 때 걷기 좋아요", "걷고 나서 쉬어 가요", null, "하루를 마무리하기 좋아요")
        return Answer(places.indices.reversed().mapIndexed { n, i -> Course.Leg(i, 70, tips[n % 4]) }, left)
    }
}
private object DemoDoor : Door {
    override suspend fun enter(way: Way, from: Context): UUID? = UUID(0, 1)
    override suspend fun leave() {}
}
/** 이름마다 정해 둔 자리. 모르는 이름은 찾지 못한 것으로 한다 */
private val DemoAtlas = Atlas { names ->
    val known = mapOf("서울숲" to Course.Point(37.5444, 127.0374), "성수 카페" to Course.Point(37.5419, 127.0566), "남산" to Course.Point(37.5512, 126.9882), "우동집" to Course.Point(37.5455, 127.0440))
    names.map { listOfNotNull(known[it]) }
}
private object DemoShop : Shop {
    override fun enter(user: UUID) {}
    override fun leave() {}
    override suspend fun offers() = listOf(Offer("month", "한 달", "₩3,900"), Offer("year", "1년", "₩29,000", "한 달에 ₩2,416"))
    override suspend fun buy(id: String, from: Context): Instant? = LocalDate.now().let { if (id == "year") it.plusYears(1) else it.plusMonths(1) }.start()
    override suspend fun restore(): Instant? = null
}

/** 시제품의 예시 대화 가운데 최근 며칠 */
private fun talk(c: Shelf) {
    val now = now()
    fun at(ago: Int, h: Int, m: Int) = LocalDate.now().minusDays(ago.toLong()).atTime(h, m).atZone(ZoneId.systemDefault()).toInstant()
    fun say(mine: Boolean, t: Instant, text: String?, your: String? = null): Message {
        val m = Message(mine = mine, at = t, text = text, ratio = if (text == null) 1.25 else 1.0, stage = Message.Stage.READ, yourEmoji = your, seen = true)
        if (text == null) c.save(m.id, sky(0))
        c.put(m); return m
    }
    fun keep(m: Message, mine: Boolean) { val i = Remember.item(m.text!!, m.at); c.put(Memory(mine = mine, at = m.at, from = m.id, title = i.title, list = i.list, aboutMe = i.aboutListener != m.mine, time = i.time, place = i.place)) }
    say(true, at(3, 15, 10), "회의가 끝나질 않아"); say(false, at(3, 15, 14), "퇴근하고 커피 사 줄게"); say(true, at(3, 15, 15), "ㅋㅋㅋ 딱 기다려")
    keep(say(false, at(2, 13, 0), "내일 저녁 7시에 우동 먹으러 가자"), false); say(true, at(2, 13, 4), "우동 좋지")
    say(true, at(1, 19, 24), null, "❤️"); say(false, at(1, 19, 30), "국물 미쳤다"); say(true, at(1, 19, 31), "여기 맛집 인정")
    keep(say(false, at(1, 21, 50), "다음엔 성수에 새로 생긴 카페 가보고 싶다"), true); say(true, at(1, 21, 52), "고생했어 푹 자", "❤️")
    fun ago(min: Long) = now.minusSeconds(min * 60)
    say(true, ago(95), "점심에 후식으로 복숭아 나왔는데 못 먹었어"); say(true, ago(94), "나 복숭아 알레르기 있잖아"); say(false, ago(90), "아 맞다 기억할게")
    say(false, ago(22), "토요일 7시에 성수역에서 볼까?"); say(true, ago(20), "좋아")
    listOf(Triple("좋아하는 거", false, "산미 없는 커피"), Triple("좋아하는 거", false, "참치김밥"), Triple("좋아하는 거", false, "밤에 드라이브"), Triple("못 먹는 거", false, "고수"), Triple("갖고 싶은 거", true, "필름 카메라"))
        .forEachIndexed { i, (list, about, title) -> c.put(Memory(mine = true, at = ago(1000L - i), title = title, list = list, aboutMe = about)) }
}

// 계절 리포트를 볼 수 있게 채우는 지난 계절. 시제품의 예시를 줄인 것이다
private val common = listOf("일어났어?|방금 일어났어", "점심 뭐 먹었어?|김치찌개|맛있겠다", "퇴근했다|고생했어", "지금 지하철|조심히 와", "뭐 해?|드라마 보는 중|ㅋㅋ 나도", "회의 언제 끝나|이제 시작이야 ㅠㅠ|힘내", "집 도착|푹 쉬어", "저녁은?|아직|밥 챙겨 먹어", "보고 싶다|나도", "오늘 너무 웃겼어 ㅋㅋㅋㅋ|ㅋㅋㅋㅋㅋ 그만해", "자?|아니 아직|잘 자")
private val more = mapOf(
    Season.SPRING to listOf("오늘 날씨 미쳤다|산책 갈까?|좋아", "새로 생긴 카페 가 봤어?|아직. 같이 가자", "딸기 샀어|나도 줘"), Season.SUMMER to listOf("더워서 잠이 안 와|나도. 선풍기 틀었어|아이스크림 먹을까", "냉면 먹고 싶다|지금?|지금 ㅋㅋㅋ", "맥주 한 캔?|콜 ㅋㅋㅋ"),
    Season.AUTUMN to listOf("군고구마 샀어|한 입만|두 개 샀지", "떡볶이 먹을까|순대도|튀김도", "김치찌개 끓였다|밥 먹으러 갈게 ㅋㅋ", "하늘 봐|진짜 높다"), Season.WINTER to listOf("춥다|감기 조심해", "손 시려|장갑 어디 뒀어", "집에 왔어|고생했어. 푹 쉬어"),
)
private val hours = mapOf(Season.SPRING to listOf(8, 9, 12, 13, 18, 20, 22), Season.SUMMER to listOf(12, 18, 21, 22, 23, 0, 0, 1, 2), Season.AUTUMN to listOf(8, 12, 18, 19, 20, 22), Season.WINTER to listOf(8, 18, 21, 22, 22, 23))

private fun past(c: Shelf, start: Instant) {
    val zone = ZoneId.systemDefault()
    val end = now().minus(4, ChronoUnit.DAYS)
    var seed = 7L
    var shots = 0
    fun rnd(): Double { seed = seed * 16807 % 2147483647; return seed / 2147483647.0 }
    fun put(mine: Boolean, at: Instant, text: String?, love: Int = 0): Message? {
        if (at < start || at >= end) return null
        if (text == null) shots += 1
        val m = Message(mine = mine, at = at, text = text, ratio = if (shots % 3 == 2) 0.8 else 1.25, stage = Message.Stage.READ, myEmoji = if (love > 1) "❤️" else null, yourEmoji = if (love > 0) "❤️" else null, seen = true)
        if (text == null) c.save(m.id, sky(shots))
        c.put(m); return m
    }
    put(true, start.plusSeconds(60), "우리 오늘부터 1일이다", 1); put(false, start.plusSeconds(120), "ㅋㅋㅋ 아직 실감 안 나")
    for (term in listOf(Term.at(now())) + Term.past(now(), start)) {
        val pool = common + more[term.season]!! + more[term.season]!!
        val span = ChronoUnit.DAYS.between(term.from, term.to).toInt()
        val first = term.from.day()
        for (i in 0 until span) repeat(3) {
            if (rnd() < 0.5) {
                val hs = hours[term.season]!!
                val h = hs[(rnd() * hs.size).toInt()]
                var at = first.plusDays(i + if (h < 5) 1L else 0L).atTime(h, (rnd() * 59).toInt()).atZone(zone).toInstant()
                var mine = rnd() < 0.45
                for (line in pool[(rnd() * pool.size).toInt()].split("|")) { put(mine, at, line); mine = !mine; at = at.plusSeconds(ceil(rnd() * if (mine) 4 else 8).toLong() * 60) }
            }
        }
        listOf("여의도", "석촌호수", "서울숲", "연남").forEachIndexed { n, place ->
            if (n * 18 + 12 < span) { // 약속과 그날 사진
                val at = first.plusDays(n * 18L + 12).atTime(20, 0).atZone(zone).toInstant()
                put(n % 2 == 0, at, "내일 8시에 $place 산책 가자")?.let { m -> val i = Remember.item(m.text!!, m.at); c.put(Memory(mine = m.mine, at = m.at, from = m.id, title = i.title, time = i.time, place = i.place)) }
                put(n % 2 == 1, at.plusSeconds(86400), null, n % 3)
            }
        }
        put(false, first.plusDays(40).atTime(23, 0).atZone(zone).toInstant(), "오늘 네가 데리러 와 줘서 진짜 고마웠어. 비 오는 날 우산 하나로 걷는 것도 좋더라", 2)
    }
}

/** 사진 자리를 채우는 하늘 그림. 번호마다 하늘빛이 다르고, 세 번째마다 세로 사진이다 */
private fun sky(n: Int): ByteArray {
    val skies = listOf(listOf(0x29336B, 0xD97375, 0xFFC785), listOf(0x5AA9E6, 0xA9D8F5, 0xF4F1DE), listOf(0x1B1F3B, 0x53487A, 0xE8A0BF), listOf(0x2A6F6B, 0x9CCB9A, 0xF6E7A1))
    val w = if (n % 3 == 2) 800f else 1000f
    val h = if (n % 3 == 2) 1000f else 800f
    val low = h * 0.7f
    fun solid(c: Int) = c or (0xFF shl 24)
    val b = Bitmap.createBitmap(w.toInt(), h.toInt(), Bitmap.Config.ARGB_8888)
    val g = Canvas(b)
    val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { shader = LinearGradient(0f, 0f, 0f, low, skies[n % 4].map(::solid).toIntArray(), floatArrayOf(0f, 0.65f, 1f), Shader.TileMode.CLAMP) }
    g.drawRect(0f, 0f, w, low, p); p.shader = null
    p.color = solid(0xFFEDCC); g.drawCircle(w * 0.64f + 60, low - 120, 60f, p)
    p.color = solid(0x212645); g.drawRect(0f, low, w, h, p)
    listOf(0 to 90, 120 to 150, 210 to 70, 330 to 190, 420 to 110, 560 to 60, 800 to 130, 900 to 80).forEach { (x, tall) -> g.drawRect(x.toFloat(), low - tall, x + 80f, low, p) }
    return Shrink.jpeg(b, 80)
}
