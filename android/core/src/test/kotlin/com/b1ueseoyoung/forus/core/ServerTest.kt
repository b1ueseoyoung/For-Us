package com.b1ueseoyoung.forus.core

import java.time.Duration
import java.time.Instant
import java.util.UUID
import kotlin.math.abs
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.test.fail
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.take
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import okhttp3.HttpUrl.Companion.toHttpUrl
import org.junit.Assume.assumeTrue

/** 진짜 Supabase(로컬)에 붙어서 검사한다. FORUS_URL 과 FORUS_KEY 가 없으면 건너뛴다 */
class ServerTest {
    private val url: String = System.getenv("FORUS_URL") ?: ""
    private val key: String = System.getenv("FORUS_KEY") ?: ""
    private fun live(work: suspend () -> Unit) { assumeTrue("서버 주소가 없다", url.isNotEmpty() && key.isNotEmpty()); runBlocking { withTimeout(60_000) { work() } } }

    private suspend fun someone(): Server {
        val s = Server.enterWith("$url/auth/v1/signup".toHttpUrl(), key, mapOf("email" to "${UUID.randomUUID()}@example.com", "password" to "${UUID.randomUUID()}"))
        return Server(url, key, s.copy(until = Instant.EPOCH)) // 이미 지난 세션으로 시작해서, 첫 요청이 갱신도 함께 검사하게 한다
    }
    private suspend fun pair(): Pair<Server, Server> { val a = someone(); val b = someone(); b.accept(a.invite()); return a to b }
    private suspend fun fails(want: RelayError.Why, work: suspend () -> Unit) { try { work() } catch (e: RelayError) { assertEquals(want, e.why); return }; fail("$want 로 실패해야 한다") }

    @Test fun knowsWhichWaysAreOpen() = live { val w = Server.ways(url, key); assertTrue("email" in w); assertTrue("kakao" !in w) }

    @Test fun twoPeople() = live {
        val a = someone(); val b = someone(); val c = someone()
        assertNull(a.linked()); fails(RelayError.Why.NOT_LINKED) { a.send(UUID.randomUUID(), Envelope.Body.text("아직")) }
        val code = a.invite(); assertEquals(6, code.length); assertEquals(code, a.invite()); fails(RelayError.Why.OWN) { a.accept(code) }
        b.accept(code); assertTrue(abs(Duration.between(a.linked()!!, Instant.now()).seconds) < 60)
        fails(RelayError.Why.NOT_FOUND) { c.accept(code) } // 한 번 쓴 코드는 사라진다
        fails(RelayError.Why.ALREADY_LINKED) { a.accept("000000") }

        val id = UUID.randomUUID()
        repeat(2) { a.send(id, Envelope.Body.text("안녕 👋")) } // 다시 보내도 하나
        a.send(UUID.randomUUID(), Envelope.Body.card(Card("지우", Tint.APRICOT, birth = Instant.ofEpochSecond(891_000_000))))
        val got = b.pull(); assertEquals(listOf("text", "card"), got.map { it.body.kind }); assertEquals(id, got[0].id); assertEquals("안녕 👋", got[0].body.text); assertEquals(Tint.APRICOT, got[1].body.card?.tint)
        assertEquals(emptyList(), a.pull()) // 보낸 사람에게는 보이지 않는다
        a.ack(listOf(id)); c.ack(listOf(id)); assertEquals(2, b.pull().size) // 남의 봉투는 지울 수 없다
        b.ack(got.map { it.id }); assertEquals(emptyList(), b.pull())
    }

    @Test fun photoGoesThroughStorage() = live {
        val (a, b) = pair(); val c = someone(); val id = UUID.randomUUID(); val photo = ByteArray(50_000) { (it % 251).toByte() }
        a.put(id, photo); a.send(id, Envelope.Body.photo(1.25)); assertEquals(listOf(Envelope.Body.photo(1.25)), b.pull().map { it.body })
        fails(RelayError.Why.NOT_LINKED) { c.fetch(id) }; assertContentEquals(photo, b.fetch(id))
        b.drop(id); fails(RelayError.Why.NOT_FOUND) { b.fetch(id) }; fails(RelayError.Why.BROKEN) { a.put(UUID.randomUUID(), ByteArray(3_000_001)) }
    }

    @Test fun thinkingIsCounted() = live {
        val (a, b) = pair(); val places = listOf("서울숲", "우동집"); val gaps = listOf(listOf(0, 12), listOf(12, 0))
        assertEquals(Plus(30, null), a.plus()); fails(RelayError.Why.AGE) { a.think("나 복숭아 알레르기 있잖아", Instant.now()) }; fails(RelayError.Why.AGE) { a.route(places, gaps, Instant.now()) }; a.grown()
        val t = a.think("나 복숭아 알레르기 있잖아", Instant.now()); assertEquals("복숭아 (알레르기)", t.value.title); assertEquals(29, t.left)
        val r = a.route(places, gaps, Instant.now()); assertEquals(listOf(1, 0), r.value.map { it.i }); assertEquals("배부터 채우기 좋아요", r.value[0].tip); assertEquals(28, r.left); assertEquals(30, b.plus().left)
    }

    @Test fun leaving() = live {
        val (a, b) = pair(); a.flag(Flag.SCAM, Flag.Said("먼저 돈부터 보내 줘", Instant.now())); a.flag(Flag.SEXUAL, Flag.Said(null, Instant.now())); a.flag(Flag.OTHER, null)
        b.leave(); assertNull(a.linked()); fails(RelayError.Why.NOT_LINKED) { a.flag(Flag.OTHER, null) }; a.erase(); fails(RelayError.Why.SIGNED_OUT) { a.pull() }
    }

    /** 상대가 보내면 종이 울린다 */
    @Test fun bellRings() = live {
        val (a, b) = pair()
        runBlocking { launch { delay(4000); a.send(UUID.randomUUID(), Envelope.Body.text("딩동")) }; assertEquals(listOf(true, true), b.bell().take(2).toList()) }
    }

    @Test fun guessingIsLimited() = live {
        val a = someone(); repeat(5) { fails(RelayError.Why.NOT_FOUND) { a.accept("000000") } }; fails(RelayError.Why.TOO_MANY) { a.accept("000000") }
    }

    /** 끊기면 다시 건다. server/test/bell.mjs 를 켜고 FORUS_BELL 에 주소를 넣었을 때만 돈다 */
    @Test fun callsAgainWhenTheLineDrops() {
        val bell = System.getenv("FORUS_BELL"); assumeTrue("실시간 서버 흉내가 없다", bell != null)
        val me = Server.Session("token", "", Instant.now().plusSeconds(3600), UUID.fromString("00000000-0000-0000-0000-00000000000a"))
        runBlocking { withTimeout(20_000) { assertEquals(listOf(true, true, false, true, true), Server(bell!!, "key", me).bell().take(5).toList(), "들어가고, 울리고, 끊기고, 다시 들어가고, 울린다") } }
    }
}
