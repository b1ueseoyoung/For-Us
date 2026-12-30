package com.b1ueseoyoung.forus.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

class GlanceTest {
    private fun at(d: Int, h: Int = 0, m: Int = 0) = at(2026, 12, d, h, m)

    @Test fun planStaysUntilItIsOver() {
        val g = Glance("민호", Tint.APRICOT, Tint.LILAC, at(1), plans = listOf(Glance.Coming("성수역", When(at(5, 19), true)), Glance.Coming("영화", When(at(6), false))))
        assertEquals(5, g.days(at(5, 23), seoul)); assertEquals("성수역", g.next(at(5, 19, 59), seoul)?.name); assertEquals("영화", g.next(at(5, 20), seoul)?.name)
        assertEquals("영화", g.next(at(6, 23), seoul)?.name); assertNull(g.next(at(7), seoul))
        assertEquals(listOf(at(5, 12), at(5, 20)) + (6..12).map { at(it) }, g.moments(at(5, 12), seoul)) // 영화는 자정과 겹쳐서 한 번만
    }

    @Test fun notificationChangesOnlyTheLastLine() {
        val g = Glance("민호", Tint.APRICOT, Tint.LILAC, at(1)).hear("text", "보고 싶어", at(2)); assertEquals(Glance.Said("보고 싶어", at(2)), g.last)
        val p = g.hear("photo", "", at(3)); assertEquals("사진을 보냈어요", p.last?.text); assertEquals(at(3), p.hear("plan", "약속", at(4)).last?.at)
        assertEquals(p, Wire.decodeFromString(Glance.serializer(), Wire.encodeToString(Glance.serializer(), p)))
    }

    @Test fun bellFrames() {
        val topic = "realtime:mail:x"
        assertEquals("""{"topic":"realtime:mail:x","event":"phx_join","ref":"1","join_ref":"1","payload":{"config":{"private":true,"broadcast":{"ack":false,"self":false},"presence":{"enabled":false}},"access_token":"t"}}""", Bell.join(topic, "t"))
        for ((s, heard) in listOf(
            """{"topic":"realtime:mail:x","event":"phx_reply","payload":{"status":"ok","response":{}},"ref":"1"}""" to Bell.Heard.RANG,
            """{"topic":"realtime:mail:x","event":"phx_reply","payload":{"status":"error","response":{}},"ref":"1"}""" to Bell.Heard.SHUT,
            """{"topic":"realtime:mail:x","event":"broadcast","payload":{"event":"mail","type":"broadcast","payload":{}},"ref":null}""" to Bell.Heard.RANG,
            """{"topic":"phoenix","event":"phx_reply","payload":{"status":"ok","response":{}},"ref":"0"}""" to Bell.Heard.OTHER, "??" to Bell.Heard.OTHER)) assertEquals(heard, Bell.read(s, topic), s)
    }

    @Test fun thoughtIsCheckedBeforeUse() {
        fun item(text: String, t: Thought) = Remember.item(text, at(3, 14), t, seoul) // 목요일
        val plan = item("이번 주 토요일에 성수에서 그 전시 어때", Thought("plan", "기억할 것", "전시 보기", "speaker", "2026-12-05", "15:30", "성수"))
        assertEquals(Remember.Kind.PLAN, plan.kind); assertEquals("전시 보기", plan.label); assertEquals(When(at(5, 15, 30), true), plan.time); assertEquals("성수", plan.place)
        assertEquals(When(at(5, 19), true), item("토요일 7시에 볼까?", Thought("plan", "", "만나기", "speaker", "언젠가", "99:99")).time, "날짜를 읽지 못하면 휴대폰의 규칙으로")
        assertNotEquals(Remember.Kind.PLAN, item("언제 한번 보자", Thought("plan", "", "만나기", "speaker")).kind)
        val note = item("너 고수 못 먹지", Thought("note", "없는 제목", " 고수 ", "listener", place = ""))
        assertEquals("기억할 것", note.list); assertEquals("고수", note.title); assertTrue(note.aboutListener); assertNull(note.time); assertNull(note.place)
        assertEquals("고수", item("나 고수 못 먹어", Thought("note", "못 먹는 거", "  ", "speaker")).title, "제목이 비면 휴대폰의 규칙으로")
    }
}
