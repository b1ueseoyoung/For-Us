package com.b1ueseoyoung.forus.core

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** 말 한마디에서 기억할 것을 찾는다. 모두 휴대폰 안의 규칙이고, 밖으로 보내는 것은 없다 */
object Remember {
    @Serializable
    enum class Kind { @SerialName("taste") TASTE, @SerialName("wish") WISH, @SerialName("plan") PLAN }

    private val allergy = Regex("알레르기|알러지")
    private val taste = Regex("""알레르기|알러지|좋아하|좋아해|좋더라|싫어|[못안]\s?먹(?!었|을래|고 )|최애|취향""")
    private val wish = Regex("""고\s?싶|가\s?보자|가볼|먹어\s?보자|맛집|예쁘더라|갖고파""")
    private val miss = Regex("""^(?:(?:나도|나|너|네가|자기|너무|진짜|벌써|많이|또)[\s.,!~]+)*(?:보고|집에?\s?가고)\s?싶""")
    private val pointing = Regex("여기|거기|저기|[이저그](?:거|건)")
    private val vagueToday = Regex("""오늘(?![\s\S]*\d시)""")

    // 무엇인지 없는 말("싫어", "좋아해")은 적을 것이 없으니 제안하지 않는다. "여기"처럼 앞의 사진이나 링크를 가리키는 말은 둔다
    private fun bare(text: String): Boolean { val n = note(text); return n.list != OTHER && n.title == text && !pointing.test(text) }

    fun detect(raw: String, at: Instant, zone: ZoneId = ZoneId.systemDefault()): Kind? {
        val text = raw.whole
        return when {
            text.isEmpty() -> null
            allergy.test(text) -> Kind.TASTE
            wish.test(text) && !miss.test(text) && !bare(text) -> Kind.WISH
            Dates.read(text, at, zone) != null && !vagueToday.test(text) -> Kind.PLAN
            taste.test(text) && !bare(text) -> Kind.TASTE
            else -> null
        }
    }

    const val OTHER = "기억할 것"
    /** aboutListener: 말한 사람 자신의 얘기인지, 상대("너", "자기")의 얘기인지 */
    data class Note(val list: String, val title: String, val aboutListener: Boolean)
    /** 메모장의 제목이 놓이는 순서 */
    val lists = listOf("좋아하는 거", "싫어하는 거", "못 먹는 거", "먹고 싶은 거", "가고 싶은 곳", "갖고 싶은 거", OTHER)

    // 앞에 있는 규칙이 먼저 걸린다
    private val heads = listOf(
        "못 먹는 거" to Regex("""\s*(?:진짜|아예|잘|절대)?\s*(?:알레르기|알러지|[못안]\s?먹(?!었|을래|고 ))"""),
        "싫어하는 거" to Regex("""\s*(?:진짜|너무|제일|완전)?\s*(?:싫어|별로야)"""),
        "먹고 싶은 거" to Regex("""\s*(?:꼭|진짜|너무|한번)?\s*먹(?:고\s?싶|어\s?보)"""),
        "가고 싶은 곳" to Regex("""\s*(?:꼭|진짜|너무|한번|같이)?\s*(?:놀러\s*)?(?:가\s?보|가고\s?싶|가볼|가\s?보자)"""),
        "갖고 싶은 거" to Regex("""\s*(?:진짜|너무|완전)?\s*(?:갖고|사고\s?싶|예쁘더라)"""),
        "좋아하는 거" to Regex("""\s*(?:진짜|너무|제일|완전|정말)?\s*(?:좋아하|좋아해|좋더라)"""),
    )
    private val toYou = Regex("""^(?:너|넌|네가|자기)(?=[는도]?\s)""")
    private val stop = Regex("""[.!?~\n]\s*""")
    private val lead = Regex("""^(?:(?:나는|나도|난|나|저는|저|너는|너도|넌|너|자기는|자기|우리|사실|근데|다음엔|다음에는|다음에|나중에|언젠가|언제|꼭|진짜|같이)\s+)+""")
    private val only = Regex("^(?:여기|거기|저기|이거|저거|그거|이건|그건|내|네)${'$'}")
    private val toPlace = Regex("""(?<=\S)에${'$'}""")

    internal fun batchim(c: Char?): Boolean = c != null && c in '\uAC00'..'\uD7A3' && (c - '\uAC00') % 28 > 0

    /** "나 복숭아 알레르기 있잖아" → 못 먹는 거 / 복숭아 (알레르기) */
    fun note(raw: String): Note {
        val text = raw.whole
        val (list, hit) = heads.firstNotNullOfOrNull { (list, rx) -> rx.find(text)?.let { list to it } } ?: return Note(OTHER, text, false)
        val about = toYou.test(text)
        var t = text.substring(0, hit.range.first)
        stop.findAll(t).lastOrNull()?.let { t = t.substring(it.range.last + 1) }
        t = lead.swap(t.trim(), "").trim()
        // 조사 은·을·는·를 은 앞 글자의 받침이 맞을 때만 뗀다("노을", "가을" 은 그대로)
        if (t.length > 1) {
            val closed = batchim(t[t.length - 2])
            if ((t.last() in "은을" && closed) || (t.last() in "는를" && !closed)) t = t.dropLast(1)
        }
        if (list == "가고 싶은 곳") t = toPlace.swap(t, "")
        if (t.isEmpty() || only.test(t)) return Note(list, text, about)
        return Note(list, if (allergy.test(hit.value)) "$t (알레르기)" else t, about)
    }

    private val place = Regex("""(성수|연남|한남|망원|을지로|여의도|서울숲|석촌호수|덕수궁|경복궁|강릉|부산|제주|속초|경주|여수|홍대|이태원|[가-힣]{1,5}역(?=\s|에|앞|${'$'}))""")

    /** 말에 나온 곳 이름 */
    internal fun spot(text: String): String? = place.find(text)?.group(1)

    /** list 는 메모장의 제목(약속이면 없다), label 은 AI 가 지은 약속 이름 */
    data class Item(val kind: Kind, val list: String?, val title: String, val aboutListener: Boolean, val time: When?, val place: String?, val label: String? = null)

    fun item(text: String, at: Instant, zone: ZoneId = ZoneId.systemDefault()): Item {
        val kind = detect(text, at, zone) ?: Kind.TASTE
        val spot = spot(text)
        if (kind == Kind.PLAN) return Item(kind, null, short(text), false, Dates.read(text, at, zone), spot)
        val n = note(text)
        return Item(kind, n.list, short(n.title), n.aboutListener, null, spot)
    }

    /** AI 의 답을 넣을 것으로 바꾼다. 빠지거나 이상한 곳은 휴대폰 안의 규칙으로 채운다 */
    fun item(text: String, at: Instant, t: Thought, zone: ZoneId = ZoneId.systemDefault()): Item {
        val x = item(text, at, zone)
        val title = t.title.trim().cut(60)
        if (title.isEmpty()) return x
        val place = t.place?.trim()?.ifEmpty { null }
        if (t.kind == "plan") {
            val day = t.date?.let { runCatching { LocalDate.parse(it) }.getOrNull() }
            val time = if (day == null) null else t.time?.let(::hm)
            val at2 = day?.let { d -> When(time?.let { d.atTime(it).atZone(zone).toInstant() } ?: d.start(zone), time != null) } ?: Dates.read(text, at, zone) ?: return x
            return Item(Kind.PLAN, null, short(text), false, at2, place ?: x.place, title)
        }
        return x.copy(
            kind = if (t.list in listOf("가고 싶은 곳", "갖고 싶은 거", "먹고 싶은 거")) Kind.WISH else Kind.TASTE,
            list = if (t.list in lists) t.list else OTHER, title = title, aboutListener = t.about == "listener", time = null, place = place)
    }
    private fun short(long: String): String { val s = long.oneLine; return if (s.letters > 60) s.cut(59) + "…" else s }

    private val masked = Regex("""\[[^\]]+\]""")
    private val dayWord = Regex("""(?:(?:이번|다음)\s?주\s?)?[일월화수목금토]요일(?:에|날)?|오늘|내일|모레|\d{4}[-.]\d{1,2}[-.]\d{1,2}|\d{1,2}월\s?\d{1,2}일(?:에)?""")
    private val timeWord = Regex("""(?:오전|오후|아침|점심|저녁|밤)?\s?\d{1,2}시(?!간)\s?(?:\d{1,2}분|반)?(?:쯤)?(?:에)?""")
    private val digital = Regex("""(?:오전|오후|아침|점심|저녁|밤)?\s?\d{1,2}:\d{2}""")
    private val ask = Regex("""\s*(?:에서|으로|로|에)?\s*(?:(?:보|먹으|하|마시|놀)러)?\s*(?:갈까|가자|볼까|보자|봐|만날까|만나자|만나|어때|할까|하자|먹을까|먹자)?\s*[?!.~]*\s*${'$'}""")
    private val gaps = Regex("""\s+""")

    /** 시각을 뺀 이름: "영화 7시" → "영화". 시각뿐이면 그대로 둔다 */
    internal fun timeless(raw: String): String = gaps.swap(timeWord.swap(digital.swap(raw.whole, " "), " "), " ").trim().ifEmpty { raw }

    /** "내일 5시에 한강 야경 보러 갈까?" → "한강 야경" */
    fun brief(raw: String): String {
        var t = listOf(masked, dayWord, timeWord).fold(raw.whole) { s, rx -> rx.swap(s, " ") }
        ask.find(t)?.let { t = t.substring(0, it.range.first) }
        return gaps.swap(t.trim(), " ").ifEmpty { "만난 날" }
    }

    /** 받침에 맞춰 조사를 고른다: josa("지우", "과", "와") → "지우와" */
    fun josa(word: String, closed: String, open: String): String = word + if (batchim(word.whole.lastOrNull())) closed else open
}
