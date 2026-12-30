package com.b1ueseoyoung.forus.core

import java.text.Normalizer
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import java.util.UUID
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

internal val seoul: ZoneId = ZoneId.of("Asia/Seoul")
internal fun at(y: Int, m: Int, d: Int, h: Int = 0, min: Int = 0): Instant = LocalDateTime.of(y, m, d, h, min).atZone(seoul).toInstant()

/** 아이폰의 RulesTests.swift, 웹 시제품의 logic.test.js 와 같은 경우를 검사한다 */
class RulesTest {
    private val base = at(2026, 12, 24, 13) // 목요일

    @Test fun masksPersonalInfo() {
        for ((s, kind) in listOf("내 번호 010-1234-5678" to "전화번호", "01012345678 로 해" to "전화번호", "국민 123456-78-901234" to "계좌번호", "1234-5678-9012-3456" to "카드번호",
            "900101-1234567" to "주민등록번호", "성수이로 88 302호로 와" to "상세 주소", "101동 1203호" to "상세 주소",
            "현관 비번 1234*" to "비밀번호", "현관 비밀번호는 *1234# 이야" to "비밀번호", "와이파이 비번 abc12345" to "비밀번호", "비번이 뭐였지? 0412야" to "비밀번호",
            "010/1234/5678" to "전화번호", "공일공 1234 5678이야" to "전화번호", "공동현관 #1234# 누르고 들어와" to "비밀번호", "국민은행 123456 78 901234" to "계좌번호", "앞자리 900101" to "주민등록번호")) {
            val r = Mask.apply(s)
            assertEquals(listOf(kind), r.found, s)
            assertTrue(!Regex("""\d{4}""").containsMatchIn(r.text), r.text)
        }
        // 동네와 건물 이름까지 통째로 가린다
        for ((s, out) in listOf("서울 강남구 테헤란로 123번길 45로 와" to "[상세 주소 가림]로 와", "서울특별시 성동구 성수이로 88, 3층 302호" to "[상세 주소 가림]", "도착하면 성수이로 88로 와" to "도착하면 [상세 주소 가림]로 와",
            "역삼동 123-45 3층" to "[상세 주소 가림]", "역삼동 123번지야" to "[상세 주소 가림]야", "내 메일은 forus.test@example.com 이야" to "내 메일은 [이메일 가림] 이야")) assertEquals(out, Mask.apply(s).text)
        for (s in listOf("2026-12-25에 보자", "토요일 7시에 만나", "버스로 30분 걸려", "12월 31일 저녁 8시", "제주로 3일 가자", "나 내일 비번이야 3시에 보자", "비번이라 2026-12-25에 쉬어", "비번이니까 2027년에 가자", "나 비번 5일이야",
            "성수동 3시에 보자", "운동 10-20분만 하자", "활동 3-4시간 했어", "연남동 3-4일에 가자", "이동 1시간 걸려", "을지로 3가에서 봐", "종로 3가역 7시", "친구 2명 더 와", "점수 3-2로 이겼어", "카페 2층에서 봐", "별로 10점은 아니야", "현관에 20000원 뒀어", "반지 11호 껴", "강의실 302호에서 봐", "2호선 앞에서 봐")) assertEquals(s, Mask.apply(s).text)
    }

    @Test fun readsDates() {
        fun read(s: String) = Dates.read(s, base, seoul)
        for ((s, t, time) in listOf(Triple("내일 7시", at(2026, 12, 25, 19), true), Triple("토요일 오전 11시 반", at(2026, 12, 26, 11, 30), true), Triple("다음 주 화요일", at(2026, 12, 29), false),
            Triple("이번 주 일요일", at(2026, 12, 27), false), Triple("1월 3일", at(2027, 1, 3), false), Triple("모레 저녁 8시 20분", at(2026, 12, 26, 20, 20), true),
            Triple("오늘 24시", at(2026, 12, 25), true), Triple("2027-02-14에 보자", at(2027, 2, 14), false),
            Triple("낼 새벽 5시", at(2026, 12, 25, 5), true), Triple("토욜 저녁 6:30", at(2026, 12, 26, 18, 30), true), Triple("글피 네 시 반", at(2026, 12, 27, 16, 30), true), Triple("오늘 밤 12시", at(2026, 12, 25), true),
            Triple("28일에", at(2026, 12, 28), false), Triple("3일에", at(2027, 1, 3), false), Triple("다음 달 31일", at(2027, 1, 31), false), Triple("12/30 송년회", at(2026, 12, 30), false), Triple("1.15 결혼식", at(2027, 1, 15), false),
            Triple("다다음 주 토요일", at(2027, 1, 9), false), Triple("이번 주말", at(2026, 12, 26), false), Triple("크리스마스에", at(2026, 12, 25), false), Triple("설날에", at(2027, 2, 7), false), Triple("오늘 말고 내일 5시 말고 6시", at(2026, 12, 25, 18), true))) assertEquals(When(t, time), read(s), s)
        for (s in listOf("3시간 걸렸어", "13월 40일", "안녕", "3일 동안", "3일에 한 번", "잠시만", "보낼 거야")) assertNull(read(s), s)
    }

    @Test fun detects() {
        fun kind(s: String) = Remember.detect(s, base, seoul)
        for ((s, k) in listOf("나 복숭아 알레르기 있어" to Remember.Kind.TASTE, "여기 가보고 싶다" to Remember.Kind.WISH, "토요일 7시에 성수역에서 봐" to Remember.Kind.PLAN, "나 고양이 좋아해" to Remember.Kind.TASTE, "나 짜장면 먹고싶어" to Remember.Kind.WISH, "그 영화 보고 싶다" to Remember.Kind.WISH,
            "오늘 말고 내일 저녁에 치킨 먹자" to Remember.Kind.PLAN, "가을이 제일 좋아" to Remember.Kind.TASTE, "언젠가 아이슬란드 가자" to Remember.Kind.WISH)) assertEquals(k, kind(s), s)
        for (s in listOf("ㅋㅋㅋ 알겠어", "싫어", "싫어요", "좋아해", "집에 가고 싶다", "보고 싶다", "나도. 벌써 보고 싶다", "너무 보고싶어", "가고 싶다", "오늘 뭐 해", "")) assertNull(kind(s), s)
        // 날마다 주고받는 말에는 기억하기를 권하지 않는다
        assertEquals(emptyList(), java.io.File("../../eval/chat.txt").readLines().filter { it.isNotBlank() && kind(it) != null })
        assertEquals("회사 앞", Remember.item("오늘 7시에 회사 앞에서 봐", base, seoul).place); assertEquals("성수", Remember.item("토요일 7시에 성수역에서 봐", base, seoul).place)
    }

    @Test fun shortensToOneLine() {
        class Case(val said: String, val list: String, val title: String, val you: Boolean = false)
        for (c in listOf(
            Case("나 복숭아 알레르기 있잖아", "못 먹는 거", "복숭아 (알레르기)"), Case("나 고수 진짜 못 먹어", "못 먹는 거", "고수"), Case("떡볶이 좋아해", "좋아하는 거", "떡볶이"),
            Case("나 노을 진짜 좋아해", "좋아하는 거", "노을"), Case("난 비 오는 날 걷는 거 좋아해", "좋아하는 거", "비 오는 날 걷는 거"), Case("산미 있는 커피는 싫어", "싫어하는 거", "산미 있는 커피"),
            Case("다음엔 성수에 새로 생긴 카페 가보고 싶다", "가고 싶은 곳", "성수에 새로 생긴 카페"), Case("강릉에 가고 싶다", "가고 싶은 곳", "강릉"), Case("붕어빵 먹고 싶다", "먹고 싶은 거", "붕어빵"),
            Case("난 단 거 별로 안 좋아해", "싫어하는 거", "단 거"), Case("내 최애는 마라샹궈야", "좋아하는 거", "마라샹궈"), Case("가을이 제일 좋아", "좋아하는 거", "가을"), Case("고양이 너무 좋아", "좋아하는 거", "고양이"),
            Case("너 고양이 좋아하잖아", "좋아하는 거", "고양이", true), Case("여기 가보고 싶다", "가고 싶은 곳", "여기 가보고 싶다"), Case("점심에 복숭아 나왔는데 못 먹었어", "기억할 것", "점심에 복숭아 나왔는데 못 먹었어"),
        )) assertEquals(Remember.Note(c.list, c.title, c.you), Remember.note(c.said), c.said)
        for ((a, b) in listOf("내일 5시에 한강 야경 보러 갈까?" to "한강 야경", "내일 저녁 7시에 우동 먹으러 가자" to "우동", "토요일 7시에 성수역에서 볼까?" to "성수역", "내일 7시에 보자" to "만난 날", "12월 25일 영화" to "영화", "토요일 2시 영화 예매해 놨어" to "영화 예매", "다음 주 월요일부터 출장이야" to "출장")) assertEquals(b, Remember.brief(a))
        assertEquals("지우와", Remember.josa("지우", "과", "와")); assertEquals("민준과", Remember.josa("민준", "과", "와")); assertEquals("Kim가", Remember.josa("Kim", "이", "가"))
        // 여러 줄로 쓴 말도 한 줄로 적는다
        assertEquals("고수", Remember.note("나 고수 진짜 못 먹어\n다음에 꼭 빼 줘").title); assertNull(Remember.detect("오늘 뭐 해?\n저녁에?", base, seoul)); assertEquals(Remember.Kind.PLAN, Remember.detect("오늘 어때?\n7시에 성수역", base, seoul))
        val long = Remember.item("토요일에 볼까?\n\n7시에 성수역에서", base, seoul); assertEquals("토요일에 볼까? 7시에 성수역에서", long.title); assertEquals(When(at(2026, 12, 26, 19), true), long.time)
        // 풀어 쓴 한글도 같게 읽는다
        assertEquals("노을", Remember.note(Normalizer.normalize("나 노을 진짜 좋아해", Normalizer.Form.NFD)).title)
    }

    @Test fun countsDays() {
        fun day(y: Int, m: Int, d: Int) = LocalDate.of(y, m, d)
        val today = base.day(seoul)
        assertEquals(1, Dates.count(at(2026, 12, 24), base, seoul))
        val births = listOf(Dates.Birthday("민호 생일", day(1997, 1, 23)))
        assertEquals(listOf("300일 15", "민호 생일 30", "1주년 81"), Dates.milestones(day(2026, 3, 15), today, births).map { "${it.label} ${it.left}" })
        assertEquals("100일", Dates.milestones(day(2026, 12, 24), today)[0].label)
        assertEquals(0, Dates.milestones(day(2025, 12, 24), today).first { it.label == "1주년" }.left)
        fun marks(y: Int, m: Int) = Dates.month(day(y, m, 9), day(2026, 3, 15), births).days.filter { it.marks.isNotEmpty() }.map { "${it.number} ${it.marks.joinToString(",")}" }
        assertEquals(listOf("8 300일", "23 민호 생일"), marks(2027, 1)); assertEquals(listOf("15 사귄 날"), marks(2026, 3)); assertEquals(listOf("15 1주년"), marks(2027, 3))
        val dec = Dates.month(today, day(2026, 3, 15)); assertEquals(2, dec.blanks); assertEquals(31, dec.days.size); assertEquals(285, dec.days[23].together)
        assertEquals(29, Dates.month(day(2028, 2, 1), null).days.size)
        assertEquals(day(2026, 12, 30), Dates.grown(day(2008, 12, 30))); assertEquals(day(2026, 3, 1), Dates.grown(day(2008, 2, 29)), "평년에는 3월 1일")
    }

    @Test fun colors() {
        val ink = RGB(0x15161A); val white = RGB(0xFFFFFF)
        fun least(want: Double, got: Double, why: String) = assertTrue(got >= want, "$why: $got < $want")
        for (t in Tint.entries) {
            least(7.0, t.fill.ink.contrast(t.fill), t.label); assertEquals(if (t.dark) white else ink, t.fill.ink, t.label)
            least(7.0, ink.contrast(t.wash), t.label); least(4.5, t.lit.ink.contrast(t.lit), t.label); least(3.0, RGB(0x111216).contrast(t.lit), t.label); least(4.5, white.contrast(t.deep), t.label)
            for (u in Tint.entries) if (u != t) {
                val mix = Tint.ours(t, u)
                least(4.5, ink.contrast(mix.fill), "${t.label}+${u.label}"); least(4.5, white.contrast(mix.deep), "${t.label}+${u.label}"); assertEquals(mix.fill.hex, Tint.ours(u, t).fill.hex)
            }
            // 둘이 같은 색을 골라도 누가 한 말인지 보인다
            val b = t.beside(t); assertEquals(t.look, t.beside(if (t == Tint.SKY) Tint.LIME else Tint.SKY))
            least(1.15, b.fill.contrast(t.fill), t.label); least(7.0, b.fill.ink.contrast(b.fill), t.label); least(7.0, ink.contrast(b.wash), t.label); least(4.5, white.contrast(b.deep), t.label)
            assertNotEquals(t.deep, b.deep); assertNotEquals(t.wash, b.wash); assertNotEquals(t.lit, b.lit)
        }
        assertEquals("#ee91b6", Tint.ours(Tint.APRICOT, Tint.LILAC).fill.hex) // 아이폰과 같은 색
        assertTrue(Tint.ours(Tint.LILAC, Tint.LIME).fill.lch.c < 0.09, "반대색 둘의 가운데가 형광색으로 튄다")
    }

    /** 이모지 하나는 한 글자다. 반으로 잘리지 않는다 */
    @Test fun countsLettersAsSeen() {
        assertEquals(3, "좋아❤️".letters); assertEquals("좋아❤️", "좋아❤️요".cut(3)); assertEquals("😀", "😀😀".cut(1)); assertEquals("가나", "가나".cut(5))
        val home = "👨‍👩‍👧‍👦"; val long = home.repeat(1000).fit(4000)
        assertEquals("", long.replace(home, "")); assertTrue(long.length in 3980..4000); assertEquals("가".repeat(4000), "가".repeat(5000).fit(4000)); assertEquals("짧은 말", "짧은 말".fit(4000))
    }

    /** 종이 끊긴 채 조용하면 뜸하게 묻는다. 쉬지 않고 2초마다 물으면 한 시간에 1,800번이다 */
    @Test fun asksLessWhenQuiet() {
        val gaps = mutableListOf<Int>()
        while (gaps.sum() < 1800) gaps += Pace.turns(tied = false, online = true, quiet = gaps.size)
        assertEquals(List(15) { 1 } + listOf(2, 4, 8, 8), gaps.take(19)); assertTrue(gaps.size in 230..250, "한 시간에 ${gaps.size}번")
        assertEquals(listOf(1, 2, 4, 4), (0..3).map { Pace.turns(tied = false, online = false, quiet = it) }); assertEquals(12, Pace.turns(tied = true, online = true, quiet = 0))
    }

    // MARK: 아이폰과 주고받는 봉투

    /** 아이폰의 JSONEncoder 가 적는 모양을 그대로 읽는다 */
    @Test fun readsWhatTheIPhoneWrites() {
        val said = """{"id":"1F0C1A52-6F0A-4C70-9A6B-0D1F1A2B3C4D","at":1798000000123,"body":{"kind":"plan","plan":{"id":"2F0C1A52-6F0A-4C70-9A6B-0D1F1A2B3C4D","title":"토요일 7시에 볼까?","when":{"at":820317600,"hasTime":true},"place":"성수","changed":819692800.123}}}"""
        val e = Wire.decodeFromString(Envelope.serializer(), said)
        assertEquals(UUID.fromString("1f0c1a52-6f0a-4c70-9a6b-0d1f1a2b3c4d"), e.id); assertEquals(1_798_000_000_123, e.at.toEpochMilli())
        assertEquals(When(Instant.ofEpochSecond(820_317_600 + 978_307_200L), true), e.body.plan!!.time); assertEquals(1_798_000_000_123, e.body.plan.changed!!.toEpochMilli())
        val card = Wire.decodeFromString(Envelope.Body.serializer(), """{"kind":"card","card":{"name":"지우","tint":"apricot","line":"","birth":-87091200}}""").card!!
        assertEquals(Tint.APRICOT, card.tint); assertEquals(LocalDate.of(1998, 3, 30), card.birth!!.day(ZoneId.of("UTC")))
        assertEquals("voice", Wire.decodeFromString(Envelope.serializer(), """{"id":"1f0c1a52-6f0a-4c70-9a6b-0d1f1a2b3c4d","at":1.798e12,"body":{"kind":"voice","seconds":3}}""").body.kind)
    }

    /** 웹 버전이 보내는 모양(web/test/envelopes.json)을 하나도 빠뜨리지 않고 읽는다 */
    @Test fun readsWhatTheWebWrites() {
        val all = Wire.decodeFromString(kotlinx.serialization.builtins.ListSerializer(Envelope.Body.serializer()), java.io.File("../../web/test/envelopes.json").readText()); val id = UUID.fromString("3f0c6c1e-0000-4000-8000-000000000001")
        assertEquals(listOf("text", "react", "react", "read", "got", "hi", "card", "card", "start", "plan", "plan", "unplan"), all.map { it.kind })
        assertEquals("❤️", all[1].emoji); assertEquals(null, all[2].emoji); assertEquals(listOf(id), all[4].refs); assertEquals(820_317_600_123 + 978_307_200_000, all[4].times!!.single().toEpochMilli())
        assertEquals(Tint.NAVY, all[6].card!!.tint); assertEquals(Tint.CHARCOAL, all[7].card!!.tint)
        val p = all[9].plan!!; assertEquals(listOf("우동 데이트", "성수"), listOf(p.label, p.place)); assertEquals(id, p.from); assertEquals(true, p.yours); assertEquals(true, p.time.hasTime); assertEquals(listOf(p.id), all[11].refs)
    }

    /** 한 번에 받는 200개의 답이 봉투 하나(16KB)에 담기고, 때가 그대로 돌아온다 */
    @Test fun receiptsFitInOneEnvelope() {
        val got = Envelope.Body.got(List(200) { UUID.randomUUID() }, List(200) { Instant.ofEpochMilli(1_798_000_000_123 + it * 137L) })
        val json = Wire.encodeToString(Envelope.Body.serializer(), got)
        assertTrue(json.length + 800 < 16_384, "${json.length}"); assertEquals(got, Wire.decodeFromString(Envelope.Body.serializer(), json))
        assertNull(Wire.decodeFromString(Envelope.Body.serializer(), """{"kind":"got","refs":[]}""").times)
    }

    /** 아이폰이 꼭 있어야 하는 이름을 빠뜨리지 않고, 없는 값은 적지 않는다 */
    @Test fun writesWhatTheIPhoneReads() {
        val id = UUID.randomUUID()
        fun json(b: Envelope.Body) = Wire.encodeToString(Envelope.Body.serializer(), b)
        assertEquals("""{"kind":"card","card":{"name":"","tint":"navy","line":""}}""", json(Envelope.Body.card(Card(tint = Tint.NAVY))))
        assertEquals("""{"kind":"react","refs":["$id"],"emoji":"❤️"}""", json(Envelope.Body.react(id, "❤️")))
        val plan = json(Envelope.Body.plan(Plan(id, "영화", When(Instant.ofEpochSecond(978_307_200L + 60), true))))
        assertEquals("""{"kind":"plan","plan":{"id":"$id","title":"영화","when":{"at":60.0,"hasTime":true}}}""", plan)
        val e = Envelope(id, Instant.ofEpochMilli(1_798_000_000_123), Envelope.Body.start(at(2026, 3, 15), Instant.ofEpochMilli(1_798_000_000_123)))
        val s = Wire.encodeToString(Envelope.serializer(), e); assertContains(s, "\"at\":1798000000123,"); assertEquals(e, Wire.decodeFromString(Envelope.serializer(), s))
    }
}
