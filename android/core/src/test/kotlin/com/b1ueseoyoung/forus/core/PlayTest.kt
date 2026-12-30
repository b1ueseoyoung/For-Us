package com.b1ueseoyoung.forus.core

import java.time.Instant
import kotlin.math.abs
import kotlin.random.Random
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PlayTest {
    private fun copy(p: Play) = Wire.decodeFromString(Play.serializer(), Wire.encodeToString(Play.serializer(), p))
    private fun near(want: Int, got: Int, by: Int, why: String = "") = assertTrue(abs(want - got) <= by, "$why $got")

    @Test fun wheelIsFairAndLooksTheSameOnBothPhones() {
        val r = Random(7); val n = mutableMapOf<String, Int>()
        repeat(6000) {
            val p = Play.wheel(listOf("우동", "피자", "치킨"), r); assertTrue(p.fine); n.merge(p.items[p.pick], 1, Int::plus)
            val at = p.turn!! * 3 - p.pick; assertTrue(at in 0.19..0.81, "금 위에 멈추지 않는다: $at")
        }
        n.forEach { (k, v) -> near(2000, v, 200, k) }
        val p = Play.wheel(listOf("우동", "피자"), r); assertEquals(p, copy(p)); assertEquals(p.pick, copy(p).pick)
    }

    @Test fun ladderGivesEveryChoreOnce() {
        val r = Random(7)
        for (chores in listOf(listOf("밥값"), listOf("설거지", "빨래"), listOf("설거지", "빨래", "장보기"), listOf("설거지", "빨래", "장보기", "청소", "운전"))) {
            var mine = 0; var most = 0; val all = if (chores.size == 1) chores + Play.PASS else chores
            repeat(3000) {
                val p = Play.ladder(chores, r); val a = p.share(true); val b = p.share(false)
                assertTrue(p.fine); assertEquals(all.sorted(), (a + b).sorted(), "하나도 빠지거나 겹치지 않는다"); assertTrue(abs(a.size - b.size) <= 1)
                if (chores[0] in a) mine++; if (a.size > b.size) most++
            }
            near(1500, mine, 150, "${chores.size}개"); if (all.size % 2 == 1) near(1500, most, 150, "하나 더 맡는 사람도 반반이다")
        }
        val p = Play.ladder(listOf("밥값"), r); assertEquals(p.share(true), copy(p).share(true)); assertEquals(listOf("밥값", Play.PASS).sorted(), p.again()!!.items.sorted())
    }

    /** 아이폰에서 보낸 놀이가 같은 결과로 보인다. 값은 아이폰의 Play 가 적는 모양이다 */
    @Test fun showsTheIPhonesResult() {
        val wheel = Wire.decodeFromString(Play.serializer(), """{"kind":"wheel","items":["우동","피자","치킨"],"turn":0.5}"""); assertTrue(wheel.fine); assertEquals("피자", wheel.items[wheel.pick])
        val ladder = Wire.decodeFromString(Play.serializer(), """{"kind":"ladder","items":["가","나","다"],"rungs":[0,1,0],"owners":[true,false,true]}"""); assertTrue(ladder.fine)
        assertEquals(listOf(0, 1, 2, 2), ladder.path(0)); assertEquals(listOf("가", "다"), ladder.share(true)); assertEquals(listOf("나"), ladder.share(false))
    }

    @Test fun brokenPlaysAreNotDrawn() {
        for (p in listOf(Play("wheel", listOf("하나"), turn = 0.1), Play("wheel", listOf("가", "나"), turn = 1.0), Play("wheel", listOf("가", "나")), Play("wheel", listOf("가", ""), turn = 0.0),
            Play("ladder", listOf("가", "나"), rungs = listOf(1), owners = listOf(true, false)), Play("ladder", listOf("가", "나"), rungs = listOf(0), owners = listOf(true)), Play("bingo", listOf("가", "나")))) assertFalse(p.fine, "$p")
    }

    @Test fun knowsWhenTheyCannotDecide() {
        for (s in listOf("오늘 뭐 먹지", "저녁 뭐먹을까?", "점심 뭘 먹을지 모르겠어", "야식 뭐 시킬까", "메뉴 추천해 줘")) assertEquals(Play.Way.WHEEL, Play.asks(s), s)
        for (s in listOf("설거지 누가 할래?", "운전은 누가 해?", "밥값 누가 낼까", "누가 치울 거야")) assertEquals(Play.Way.LADDER, Play.asks(s), s)
        for (s in listOf("주말에 어디 갈까?", "데이트 어디로 가지", "토요일에 뭐 하고 놀까")) assertEquals(Play.Way.COURSE, Play.asks(s), s)
        for (s in listOf("점심 뭐 먹었어?", "뭐 해?", "누가 그래", "저녁 먹자", "뭐 먹고 있어", "누구 만나?", "어디야?", "어디 갔어", "데이트 좋았다")) assertNull(Play.asks(s), s)
    }

    @Test fun readsWhatIsTyped() {
        assertEquals(listOf("우동", "피자", "치킨"), Play.items(" 우동, 피자,,치킨\n ")); assertEquals(emptyList(), Play.items("  "))
        assertEquals(Play.LONGEST, Play.items("아주아주아주아주아주아주아주 긴 이름").first().length)
        assertEquals(listOf("고수 쌀국수", "회덮밥"), Play.clash(listOf("고수 쌀국수", "우동", "회덮밥", "교회 앞 분식"), listOf("고수", "복숭아 (알레르기)", "회")))
        assertEquals(listOf("복숭아 빙수"), Play.clash(listOf("복숭아 빙수"), listOf("복숭아 (알레르기)")))
    }
}

class CourseTest {
    private val start = at(2027, 1, 2, 14)
    private val forest = Course.Point(37.5444, 127.0374); private val cafe = Course.Point(37.5419, 127.0566); private val hall = Course.Point(37.5512, 126.9882); private val busan = Course.Point(35.1587, 129.1604)
    private fun clock(d: Instant) = d.atZone(seoul).toLocalTime().toString()
    private fun place(name: String, p: Course.Point? = null) = Course.Place(name, p)

    @Test fun travelIsEstimatedFromDistance() {
        assertEquals(1.7, forest.km(cafe), 0.1)
        val near = Course.travel(forest, Course.Point(37.5480, 127.0420))!!; assertTrue(near.walk); assertTrue(near.minutes in 7..14, "$near")
        val far = Course.travel(forest, hall)!!; assertFalse(far.walk); assertTrue(far.minutes in 25..35, "$far"); assertEquals(0, far.minutes % 5)
        assertNull(Course.travel(forest, null)); assertEquals(listOf(listOf(0, -1), listOf(-1, 0)), Course.gaps(listOf(place("가", forest), place("나"))))
    }

    @Test fun picksTheBranchNearTheOthers() {
        assertEquals(listOf(forest, cafe, null), Course.settle(listOf(listOf(forest), listOf(busan, cafe), listOf())), "같은 이름의 가게가 여럿이면 서울숲에서 가까운 곳")
        assertEquals(listOf(forest, cafe, null), Course.settle(listOf(listOf(forest), listOf(cafe), listOf(busan))), "너무 먼 곳은 잘못 찾은 것으로 본다"); assertEquals(listOf(null, null), Course.settle(listOf(listOf(), listOf())))
    }

    @Test fun nearestOrderKeepsWrittenTimes() {
        fun near(vararg xs: Course.Place) = Course.near(xs.toList(), start, seoul)
        assertEquals(listOf(0, 1, 2), near(place("남산", hall), place("서울숲", forest), place("성수 카페", cafe)))
        assertEquals(listOf(1, 0, 2), near(place("서울숲", forest), place("남산", hall), place("성수 카페", cafe)))
        assertEquals(listOf(1, 0), near(place("영화 7시", forest), place("전시 3시", hall), place("카페")).filter { it < 2 }, "적어 둔 시각의 순서를 지킨다")
        assertEquals(listOf(0, 1, 2), near(place("하나"), place("둘"), place("셋")), "모르면 적은 순서 그대로")
        assertEquals(listOf(1, 0, 2, 3), near(place("서울숲", forest), place("남산", hall), place("성수 카페", cafe), place("모르는 곳")), "모르는 곳은 사이에 끼지 않는다")
    }

    @Test fun timesAreCountedHere() {
        val s = Course.build(listOf(Course.Place("서울숲", forest, 60), Course.Place("성수 카페", cafe, 50), Course.Place("영화 7시", stay = 130), place("우동집")), start, seoul)
        assertEquals("14:00", clock(s[0].at)); assertNull(s[0].move); assertEquals(start.plusSeconds((60 + s[1].move!! + 9) / 10 * 600L), s[1].at)
        assertEquals("19:00", clock(s[2].at), "적어 둔 시각까지 기다린다"); assertNull(s[2].move); assertEquals("21:30", clock(s[3].at))
    }

    @Test fun answersThatLoseAPlaceAreNotUsed() {
        val xs = listOf(place("가"), place("나"))
        for (bad in listOf(listOf(0), listOf(0, 0), listOf(0, 2))) assertNull(Course.order(xs, bad.map { Course.Leg(it, 60) }))
        val ok = Course.order(xs, listOf(Course.Leg(1, 9999, " 해 질 때\n좋아요 "), Course.Leg(0, 1, "")))!!
        assertEquals(listOf("나", "가"), ok.map { it.name }); assertEquals(listOf(300, 20), ok.map { it.stay }); assertEquals("해 질 때 좋아요", ok[0].tip); assertNull(ok[1].tip)
    }

    @Test fun courseTravelsAsOneMessage() {
        val p = Play.course(Course.build(listOf(place("서울숲", forest), place("성수 카페", cafe)), start, seoul)); assertTrue(p.fine); assertNull(p.again())
        val s = Wire.encodeToString(Envelope.Body.serializer(), Envelope.Body.play(p)); val back = Wire.decodeFromString(Envelope.Body.serializer(), s)
        assertEquals(p, back.play); assertEquals("데이트 코스를 짰어요", back.text); assertFalse("127.0" in s, "위치는 보내지 않는다"); assertFalse(p.copy(stops = p.stops!!.dropLast(1)).fine)
    }

    @Test fun calendarNameHasNoTime() {
        for ((raw, name) in listOf("서울숲" to "서울숲 데이트", "영화 7시" to "영화 데이트", "저녁 7시 30분 우동집" to "우동집 데이트", "영화 19:30" to "영화 데이트", "실내 데이트" to "실내 데이트", "7시" to "7시 데이트", "24시간 카페" to "24시간 카페 데이트")) assertEquals(name, Course.title(raw))
    }
}
