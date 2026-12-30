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

    private const val VERY = "(?:진짜|너무|제일|젤|완전|정말|딱|더)"
    private const val FOOD = "(?:국|탕|찜|전|면|회|밥|빵|떡|볶이|찌개|커피|맥주|소주|막걸리|와인|치킨|피자|족발|보쌈|곱창|초밥|국수|만두|케이크|아이스크림)"
    private val allergy = Regex("""알레르기|알러지""")
    private val taste = Regex("""좋아하|좋아해|좋더라|싫어|싫더라|최애|취향|내\s?스타일|질색|극혐|부담스러|무서워해|(?:은|는)\s(?:식감|냄새|맛|향|느낌)이?\s좀\s?그래|에\s?(?:완전\s?|푹\s?)?(?:빠졌|꽂혔)|(?:먹|마시)으?면\s[^\n]*(?:두드러기|배\s?아|탈\s?나|체해|가려|간지러|토해)|못\s?(?:먹(?!었|겠|을래|고 )|마[셔시](?!었))|안\s?(?:먹(?!었|을|고 |어도|어\?)|마[셔시](?!었))|^(?:나|난|나는|나도)\s[^\n]*별로야""")
    private val good = Regex("""(?:[가-힣][이가]|거|게)\s*${VERY}?\s*좋아(?=[\s.!~ㅎㅋ]*$)""")
    private val mood = Regex("""날씨|기분|컨디션|네가|니가|너가|자기가|이게|그게""")
    private val fact = Regex("""(?:옷|신발|반지|발)\s?사이즈|반지[^\n]{0,4}\d+호|혈액형|왼손잡이|공포증|멀미|이름은\s[가-힣]+야|^(?:나|난|나는)\s[^\n]*[가-힣](?<![고아양대슬])파(?:야|임|이야)?[\s.!~ㅎㅋ]*$|(?<!오늘|지금)[은는]\s[^\n]{1,12}만\s?(?:써|마셔|먹어|입어|신어|발라)[\s.!~ㅎㅋ]*${'$'}""")
    private val wish = Regex("""고\s?싶(?!지)|[가와]\s?보자|가볼(?![게께])|먹어\s?보자|맛집(?![^\n]*\?)|(?:예쁘|이쁘|귀엽|멋지)더라|갖고파|탐[나난]|[땡당](?:긴다|겨|기네)|(?<!약|밥|아침|점심|저녁)\s꼭\s?먹어야|${FOOD}(?:이|가)?\s*(?:진짜|너무|자꾸|또)?\s*생각[나난]|(?:소원|로망)이|(?:예쁘|이쁘|귀엽|멋지)다[\s,!~]*사\s?줘|^(?:우리\s)?(?:언젠가|나중에|다음에|담에|언제)\s[^\n]*가자""")
    private val pointing = Regex("""여기|거기|저기|[이저그](?:거|건)""")

    // 적어 둘 바람이 아닌 말: 보고 싶은 사람, 쉬고 싶은 마음, 묻는 말
    private val miss = Regex("""^(?:(?:나도|나|너|네가|자기|너무|진짜|벌써|많이|또|빨리|얼른|당장|엄청|완전|오늘|이제)[\s.,!~]+)*(?:보고|집에?\s?가고|밥\s?먹고)\s?싶|화장실""")
    private val seeing = Regex("""(?:^|[^가해어아워려타여겨쳐셔러져떠켜서써\s]\s+)보고\s?싶""")
    private val sight = Regex("""(?:영화|전시|전시회|공연|뮤지컬|연극|드라마|콘서트|경기|바다|야경|노을|일출|일몰|해돋이|불꽃놀이|축제|벚꽃|단풍|눈|별|오로라)\s?(?:꼭|진짜|너무|같이)?\s*보고\s?싶""")
    private val feeling = Regex("""(?:^|\s)(?:쉬|자|눕|듣|안|안기|울|죽|말하|얘기하|하|있|주|퇴근하|씻|놀|그만두|끝내|그만하|나가)고\s?싶|(?:^|\s)안\s?[가-힣]{1,2}고\s?싶""")
    private val asking = Regex("""뭐(?!니)|뭘|무슨|어떤|어디|왜|누구|(?:사람|말|거|데|곳)\s?있(?:어|었어|니|나)\??${'$'}""")
    private val denying = Regex("""기\s?${VERY}?\s*싫|(?:좋아|싫어)(?:하니까|하면|하겠|할)|요일|출근|야근|[거건게]\s?아[니닌냐]""")

    // 날짜나 시각이 있어도 약속이 아닌 말: 지난 일, 날씨, 인사, 지금 하는 일
    private val ahead = Regex("""내일|모레|글피|다음|담주|(?<![가-힣])낼(?=\s)""")
    private val before = Regex("""지난|저번|작년|어제|그저께|엊그제|아까|방금|벌써""")
    private val booked = Regex("""예약|예매|잡았|잡혔|정했|약속|끊었|신청|기로\s?[했한]""")
    private val propose = Regex("""(?<![혼남여과피모각의환부])자(?=[\s.,!?~ㅋㅎ]|$)|[갈볼할]래|볼까|갈까|어때""")
    private val idle = Regex("""(?:비|눈)\s?(?:가\s|이\s)?(?:[오온와올]|내[리려])|날씨|추[워울]|춥|더[워울]|덥|싫|그런지|괜찮|힘들|피곤|야근|늦잠|[화파]이팅|내일\s?.요일|언제|몇\s?시""")
    private val open = Regex("""뭐|어디""")
    private val turn = Regex("""(?:뭐|어디)[^\n?]*\?\s*\S""") // 물은 다음에 다른 말을 이었다
    private val later = Regex("""연락|알려|말해|얘기|답장""")
    private val promise = Regex("""(?:연락|전화|톡|카톡)할[게께]|알람|시간\s?(?:돼|되|있|괜찮)""")
    private val bye = Regex("""(?:내일|낼)\s?(?:보자|봐)""")
    private val telling = Regex("""지금|아직|좋아|콜|ㅇㅋ|오케이|알겠|알았|끝|야근|퇴근|도착|시\s?(?:반|\d{1,2}분)?\s?(?:이?야|인데|이?네|이?다)(?=[\s.,!?~]|$)""")

    /** "봤어", "먹었는데"처럼 지난 일을 말하는지. 받침 ㅆ 으로 안다 */
    private fun past(text: String) = text.any { it in '\uAC00'..'\uD7A3' && (it - '\uAC00') % 28 == 20 && it !in "있겠밌" }

    private fun planned(text: String, at: Instant, zone: ZoneId): Boolean {
        val w = Dates.read(text, at, zone) ?: return false
        val today = at.day(zone)
        if (!w.hasTime && w.at.day(zone) == today && "오늘" in text) return false
        if (before.test(text) || (past(text) && !ahead.test(text) && !booked.test(text))) return false
        if (promise.test(text) || (!w.hasTime && (bye.test(text) || (open.test(text) && !(propose.test(text) && turn.test(text))))) || (telling.test(text) && Dates.day(text, today) == null)) return false
        return propose.test(text) || (!idle.test(text) && (w.hasTime || !later.test(text)))
    }

    fun detect(raw: String, at: Instant, zone: ZoneId = ZoneId.systemDefault()): Kind? {
        val text = raw.tidy
        if (text.isEmpty()) return null
        if (allergy.test(text)) return Kind.TASTE
        val plan = planned(text, at, zone)
        if (plan && propose.test(text)) return Kind.PLAN
        // 무엇인지 없는 말("싫어", "좋아해")은 적을 것이 없으니 제안하지 않는다. "여기 가보고 싶다"처럼 앞의 사진이나 링크를 가리키는 말은 둔다
        val ask = asking.test(text); val bare = note(text).let { it.list != OTHER && it.title == text }
        if (!ask && wish.test(text) && (!bare || pointing.test(text)) && !miss.test(text) && !feeling.test(text) && (!seeing.test(text) || sight.test(text))) return Kind.WISH
        if (plan) return Kind.PLAN
        return if (!ask && !bare && !denying.test(text) && (taste.test(text) || (good.test(text) && !mood.test(text)) || fact.test(text))) Kind.TASTE else null
    }

    const val OTHER = "기억할 것"
    /** aboutListener: 말한 사람 자신의 얘기인지, 상대("너", "자기")의 얘기인지 */
    data class Note(val list: String, val title: String, val aboutListener: Boolean)
    /** 메모장의 제목이 놓이는 순서 */
    val lists = listOf("좋아하는 거", "싫어하는 거", "못 먹는 거", "먹고 싶은 거", "가고 싶은 곳", "갖고 싶은 거", OTHER)

    // 앞에 있는 규칙이 먼저 걸린다
    private val heads = listOf(
        "못 먹는 거" to Regex("""\s*(?:(?:진짜|아예|잘|절대)?\s*(?:알레르기|알러지|못\s?(?:먹(?!었|겠|을래|고 )|마[셔시](?!었))|안\s?(?:먹(?!었|을|고 |어도|어\?)|마[셔시](?!었)))|(?:만\s)?(?:먹|마시)으?면\s[^\n]*(?:두드러기|배\s?아|탈\s?나|체해|가려|간지러|토해))"""),
        "싫어하는 거" to Regex("""\s*(?:별로\s)?안\s?좋아[하해]|\s*좋아하지\s?(?:는\s)?않|\s*${VERY}?\s*(?:싫어|싫더라|별로야|질색|극혐|부담스러|무서워해)|\s(?:식감|냄새|맛|향|느낌)이?\s좀\s?그래"""),
        "먹고 싶은 거" to Regex("""\s*(?:꼭|진짜|너무|한번)?\s*(?:먹(?:고\s?싶|어\s?보|으러\s?(?:가고\s?싶|가자|갈래))|먹어야\s?[돼해]|[땡당](?:긴다|겨|기네))|(?<=${FOOD})(?:이|가)?\s*(?:진짜|너무|자꾸|또)?\s*생각[나난]"""),
        "가고 싶은 곳" to Regex("""\s*(?:꼭|진짜|너무|한번|같이)?\s*(?:놀러\s*)?(?:가\s?보|와\s?보[자고]|가고\s?싶|가볼|가는\s?[게거]\s*(?:내\s)?(?:소원|꿈|로망)|가자)"""),
        "갖고 싶은 거" to Regex("""\s*${VERY}?\s*(?:갖고|사고\s?싶|장만하고\s?싶|(?:예쁘|이쁘|귀엽|멋지)더라|탐[나난]|(?:예쁘|이쁘|귀엽|멋지)다[\s,!~]*사\s?줘)"""),
        "좋아하는 거" to Regex("""\s*${VERY}?\s*(?:좋아하|좋아해|좋더라|좋아(?=[\s.!~ㅎㅋ]*$)|내\s?(?:스타일|취향)|취향\s?저격)|에\s?(?:완전\s?|푹\s?)?(?:빠졌|꽂혔)"""),
    )
    private val favorite = Regex("""최애(?:는|가)?\s+([^\n.!?~]+?)(?:이야|야|임|이지|지)?[\s.!~ㅎㅋ]*${'$'}""")
    private val toYou = Regex("""^(?:너|넌|네가|자기)(?=[는도]?\s)""")
    private val stop = Regex("""[.!?~\n]\s*""")
    private val lead = Regex("""^(?:(?:나는|나도|난|나|저는|저|너는|너도|넌|너|자기는|자기|우리|사실|근데|아|요즘|갑자기|다음엔|다음에는|다음에|나중에|언젠가|언제|꼭|진짜|같이|한번|너랑|자기랑|우리랑)\s+)+""")
    private val only = Regex("""^(?:여기|거기|저기|이거|저거|그거|이건|그건|내|네)${'$'}""")
    private val toPlace = Regex("""(?<=\S)에${'$'}""")
    private val subject = Regex("""좋아$|좋더라${'$'}""")
    private val named = Regex("""(?:양|볶|랑|걸|놀|구|숭)이${'$'}""")

    internal fun batchim(c: Char?): Boolean = c != null && c in '\uAC00'..'\uD7A3' && (c - '\uAC00') % 28 > 0

    /** "나 복숭아 알레르기 있잖아" → 못 먹는 거 / 복숭아 (알레르기) */
    fun note(raw: String): Note {
        val text = raw.tidy
        val about = toYou.test(text)
        favorite.find(text)?.let { return Note("좋아하는 거", it.group(1)!!.trim(), about) }
        val (list, hit) = heads.firstNotNullOfOrNull { (list, rx) -> rx.find(text)?.let { list to it } } ?: return Note(OTHER, raw.whole, about)
        var t = text.substring(0, hit.range.first)
        stop.findAll(t).lastOrNull()?.let { t = t.substring(it.range.last + 1) }
        t = lead.swap(t.trim() + " ", "").trim()
        // 조사 은·을·는·를 은 앞 글자의 받침이 맞을 때만 뗀다("노을", "가을" 은 그대로). 이·가 는 "가을이 제일 좋아"에서만 뗀다
        if (t.length > 1) {
            val closed = batchim(t[t.length - 2])
            if ((t.last() in "은을" && closed) || (t.last() in "는를" && !closed)) t = t.dropLast(1)
            else if (subject.test(hit.value) && ((t.last() == '이' && closed && !named.test(t)) || (t.last() == '가' && !closed))) t = t.dropLast(1)
        }
        if (list == "가고 싶은 곳") t = toPlace.swap(t, "")
        if (t.isEmpty() || only.test(t)) return Note(list, raw.whole, about)
        return Note(list, if (allergy.test(hit.value)) "$t (알레르기)" else t, about)
    }

    private val place = Regex("""(성수|연남|한남|망원|을지로|여의도|서울숲|석촌호수|덕수궁|경복궁|강릉|부산|제주|속초|경주|여수|홍대|이태원|[가-힣]{1,5}역(?=\s|에|앞|${'$'}))""")

    /** 말에 나온 곳 이름 */
    internal fun spot(text: String): String? = place.find(text)?.group(1)

    private val at = Regex("""([가-힣A-Za-z0-9]{1,12}\s(?:앞|옆|근처|뒤|입구|정문|로비|집|댁|\d{1,2}번\s?출구|[A-Za-z0-9]{1,12})|[가-힣A-Za-z0-9]{2,12}|집)에서(?=\s|$)""")
    private val site = Regex("""(?:[가-힣]{0,10}[^랑고에서은는이가을를도러야다자어아해지요\s]\s)?[가-힣]{0,10}(?:공항|공원|야구장|축구장|스키장|경기장|영화관|미술관|박물관|시장|백화점|터미널|해수욕장|수목원)""")
    private val more = Regex("""정동진|건대|대학로|동대문|광화문|가로수길|문래|신림|판교|분당|일산|인천|송도|대구|대전|광주|울산|포항|해운대|광안리|서면|강남|잠실|용산|명동|종로|신촌|합정|압구정|북촌|서촌|익선동|남산|한강|수원|전주|춘천|양양|통영|거제|남해|가평|양평|파주|롯데월드|에버랜드|일본|도쿄|오사카|후쿠오카""")

    /** 약속에서 만날 곳: "회사 앞에서", "잠실 야구장" */
    internal fun venue(raw: String): String? {
        val text = plain(raw); val a = at.find(text)?.group(1)
        if (a != null && !pointing.test(a)) return spot(a) ?: a
        return spot(text) ?: site.find(text)?.value?.trim() ?: more.find(text)?.value
    }

    /** list 는 메모장의 제목(약속이면 없다), label 은 AI 가 지은 약속 이름 */
    data class Item(val kind: Kind, val list: String?, val title: String, val aboutListener: Boolean, val time: When?, val place: String?, val label: String? = null)

    fun item(text: String, at: Instant, zone: ZoneId = ZoneId.systemDefault()): Item {
        val kind = detect(text, at, zone) ?: Kind.TASTE
        if (kind == Kind.PLAN) return Item(kind, null, short(text), false, Dates.read(text, at, zone), venue(text))
        val n = note(text)
        return Item(kind, n.list, short(n.title), n.aboutListener, null, spot(text))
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
    private val dayWord = Regex("""(?:(?:이번|다다음|다음)\s?(?:주\s?)?|담\s?주\s?)?[일월화수목금토](?:요일|욜)(?:에|날|부터)?|(?:이번|다다음|다음)\s?(?:주\s)?주말(?:에)?|주말에|오늘|내일|모레|글피|(?<![가-힣])낼(?=\s|\d|$)|\d{4}[-.]\d{1,2}[-.]\d{1,2}(?:에)?|(?<![\d/.])\d{1,2}/\d{1,2}(?=\s|$|에)(?:에)?|^\d{1,2}\.\d{1,2}(?=\s|에)(?:에)?|\d{1,2}월\s?\d{1,2}일(?:에)?|(?:(?:이번|다음|담)\s?달\s?)\d{1,2}일(?:에)?|(?<!\d)\d{1,2}일(?:에(?!\s?(?:한|\d))|날|(?=\s?\d{1,2}시(?!간)|\s[^\n]*(?:예약|예매|약속)))""")
    private val timeWord = Regex("""(?:${Dates.PART}\s?)?(?:\d{1,2}시(?!간)|(?<![가-힣])(?:한|두|세|네|다섯|여섯|일곱|여덟|아홉|열한|열두|열)\s?시(?![간도])|\d{1,2}:\d{2}(?!\d))\s?(?:\d{1,2}분|반(?=에|쯤|까|부|이|인|\s|$|[.,!?~]))?(?:쯤|꺼)?(?:까지|부터|에(?!서)|에서(?=\s*\d))?""")
    private val partWord = Regex("""(?<![가-힣])${Dates.PART}에\s""")
    private val done = Regex("""(예약|예매)\s?(?:했어|할게|해\s?[놨뒀]어|완료)[\s.!~]*${'$'}""")
    private val has = Regex("""\s(?:있어|있대|있음)[\s.!~]*${'$'}""")
    private val ask = Regex("""\s*(?:에서|으로|로|에)?\s*(?:(?:보|먹으|하|마시|놀)러)?\s*(?:갈까|갈래|가자|볼까|볼래|보자|봐|만날까|만나자|만나|어때|할까|할래|하자|먹을까|먹을래|먹자|ㄱㄱ)?\s*[?!.~]*\s*${'$'}""")
    private val gaps = Regex("""\s+""")

    /** 시각을 뺀 이름: "영화 7시" → "영화". 시각뿐이면 그대로 둔다 */
    internal fun timeless(raw: String): String = gaps.swap(timeWord.swap(raw.whole, " "), " ").trim().ifEmpty { raw }

    /** 날짜와 시각을 뺀 말 */
    private fun plain(raw: String): String = gaps.swap(listOf(Dates.not, masked, dayWord, timeWord, partWord).fold(raw.tidy) { s, rx -> rx.swap(s, " ") }, " ").trim()

    /** "내일 5시에 한강 야경 보러 갈까?" → "한강 야경" */
    fun brief(raw: String): String {
        var t = has.swap(done.replace(plain(raw)) { it.group(1)!! }, "")
        ask.find(t)?.let { t = t.substring(0, it.range.first) }
        t = gaps.swap(t, " ").trim()
        if (t.length > 2 && t.endsWith("이야") && batchim(t[t.length - 3])) t = t.dropLast(2)
        return t.ifEmpty { "만난 날" }
    }

    /** 받침에 맞춰 조사를 고른다: josa("지우", "과", "와") → "지우와" */
    fun josa(word: String, closed: String, open: String): String = word + if (batchim(word.whole.lastOrNull())) closed else open
}
