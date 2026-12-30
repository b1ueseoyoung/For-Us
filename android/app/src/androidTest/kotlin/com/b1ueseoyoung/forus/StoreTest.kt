package com.b1ueseoyoung.forus

import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import androidx.test.platform.app.InstrumentationRegistry
import com.b1ueseoyoung.forus.core.Answer
import com.b1ueseoyoung.forus.core.Card
import com.b1ueseoyoung.forus.core.Course
import com.b1ueseoyoung.forus.core.Envelope
import com.b1ueseoyoung.forus.core.Mask
import com.b1ueseoyoung.forus.core.Play
import com.b1ueseoyoung.forus.core.Relay
import com.b1ueseoyoung.forus.core.RelayError
import com.b1ueseoyoung.forus.core.Remember
import com.b1ueseoyoung.forus.core.Thought
import com.b1ueseoyoung.forus.core.Tint
import com.b1ueseoyoung.forus.core.When
import com.b1ueseoyoung.forus.core.start
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.util.UUID
import kotlin.random.Random
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.test.fail
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking

/** 두 휴대폰을 가짜 우체국 하나로 이어서 검사한다. 아이폰의 StoreTests 와 같은 약속을 지키는지 본다 */
class StoreTest {
    private val app: Context = InstrumentationRegistry.getInstrumentation().targetContext
    private val scope = MainScope()
    private val post = Post()
    private lateinit var a: Store
    private lateinit var b: Store

    private fun shelf(name: String? = null, photos: String = UUID.randomUUID().toString()) = Shelf(app, name, File(app.cacheDir, "test/$photos"))
    private fun make(me: Int, name: String, tint: Tint, ai: Boolean = false) = Store(Post.Window(post, me, ai), shelf(), null, scope).apply { edit { copy(signed = true) }; introduce(name, tint) }
    private fun run(work: suspend () -> Unit) = runBlocking(Dispatchers.Main) { a = make(0, "지우", Tint.APRICOT); b = make(1, "민호", Tint.LILAC); b.accept(a.invite()); settle(); work() }
    private suspend fun settle() = repeat(3) { a.sync(); b.sync() }
    private suspend fun until(done: () -> Boolean) { repeat(200) { if (done()) return; settle(); a.develop(); b.develop(); delay(10) }; fail("기다려도 되지 않는다") }
    @AfterTest fun clean() { scope.cancel(); File(app.cacheDir, "test").deleteRecursively() }

    private fun Store.at(m: Message) = message(m.id)!!
    private val Store.plan: Memory? get() = memories.firstOrNull { it.time != null }
    private suspend fun plan() { a.remember(a.send("토요일 7시에 성수역에서 볼까?")); settle() }
    private fun on(days: Long) = When(now().plusSeconds(days * 86400), true)

    @Test fun linkSharesNameAndColor() = run {
        assertEquals("민호", a.pair.you.name); assertEquals("지우", b.pair.you.name); assertEquals(Tint.LILAC, a.pair.you.tint); assertEquals(Tint.APRICOT, b.pair.you.tint)
        assertNotNull(a.pair.start); assertEquals(a.pair.start, b.pair.start)
    }

    @Test fun messageIsDeliveredThenRead() = run {
        val m = a.send("안녕"); settle()
        assertEquals(listOf<String?>("안녕"), b.messages.map { it.text }); assertFalse(b.messages[0].mine); assertEquals(Message.Stage.GOT, a.at(m).stage)
        b.see(); settle(); assertEquals(Message.Stage.READ, a.at(m).stage)
        b.react(b.messages[0], "❤️"); settle(); assertEquals("❤️", a.at(m).yourEmoji)
        b.react(b.messages[0], "❤️"); settle(); assertNull(a.at(m).yourEmoji)
        assertEquals(0, post.count, "배달한 봉투는 서버에 남지 않는다")
    }

    @Test fun bothPhonesSeeTheSamePlay() = run {
        val m = a.send(Play.wheel(listOf("우동", "피자", "치킨"))); val n = a.send(Play.ladder(listOf("설거지", "빨래", "장보기"))); settle()
        val x = b.at(m); val y = b.at(n)
        assertEquals(m.play, x.play); assertEquals(a.result(m), b.result(x)); assertFalse(x.played, "상대 휴대폰에서도 처음부터 돌아간다"); assertEquals("룰렛을 돌렸어요", x.text, "결과는 알림에 미리 나오지 않는다")
        assertEquals(a.result(n)!!.split("\n").toSet(), b.result(y)!!.split("\n").toSet(), "누가 무엇을 맡는지 두 휴대폰이 같다")
        b.finish(x); assertTrue(b.at(x).played); assertFalse(a.at(m).played)
        b.see(); settle(); assertEquals(Message.Stage.READ, a.at(m).stage)
    }

    @Test fun nothingIsLostOrDoubledWhenTheLineDrops() = run {
        post.down = true
        for (i in 1..3) a.send("$i")
        settle()
        assertFalse(a.online); assertEquals(0, b.messages.size); assertEquals(List(3) { Message.Stage.WAITING }, a.messages.map { it.stage }); assertTrue(a.pending)
        post.down = false; settle(); assertFalse(a.pending)
        assertEquals(listOf<String?>("1", "2", "3"), b.messages.reversed().map { it.text })
        // 받은 뒤 지우기 전에 끊겨서 같은 봉투가 다시 와도 한 번만 들어간다
        post.deaf = true; a.send("4"); settle()
        post.deaf = false; settle()
        assertEquals(listOf<String?>("1", "2", "3", "4"), b.messages.reversed().map { it.text }); assertEquals(Message.Stage.GOT, a.messages.first().stage)
    }

    @Test fun aStormKeepsEveryMessageOnceInTheSameOrder() = run {
        val dice = Random(7); post.storm = dice
        repeat(60) { i ->
            val from = if (dice.nextInt(3) == 0) b else a
            if (i % 10 == 4) from.send("사진 $i".toByteArray(), 1.0) else from.send("$i")
            if (i % 12 == 5) post.down = true
            if (i % 12 == 11) post.down = false
            a.sync(); b.sync(); a.develop(); b.develop(); delay(2)
        }
        post.storm = null; post.down = false
        until { post.count == 0 && post.album.isEmpty() && !a.pending && !b.pending && (a.messages + b.messages).none { it.missing || it.stage < Message.Stage.GOT } }
        assertTrue(post.drops > 20, "끊긴 횟수 ${post.drops}")
        assertEquals(60, a.messages.map { it.id }.toSet().size); assertEquals(60, a.messages.size); assertEquals(60, b.messages.size)
        assertEquals(a.messages.map { it.id }, b.messages.map { it.id }, "두 휴대폰에 같은 순서로 놓인다"); assertEquals(a.messages.map { it.at }, b.messages.map { it.at })
        for (m in a.messages) if (m.isPhoto) assertContentEquals(a.photo(m.id).readBytes(), b.photo(m.id).readBytes()) else assertEquals(m.text, b.at(m).text)
        for (mine in listOf(true, false)) a.messages.filter { it.mine == mine }.mapNotNull { it.text?.toInt() }.let { assertEquals(it.sortedDescending(), it, "한 사람이 쓴 순서는 바뀌지 않는다") }
    }

    @Test fun quietPhoneAsksLessOften() = run {
        a.sync(); b.sync(); post.asked = 0
        val job = scope.launch { a.run(10) } // 한 박자가 2초 대신 0.01초
        delay(2000); val quiet = post.asked
        assertTrue(quiet in 8..45, "200박자 동안 $quiet 번 물었다. 쉬지 않으면 200번이다")
        val m = b.send("자?"); until { a.message(m.id) != null }
        post.asked = 0; delay(300); assertTrue(post.asked >= 2, "새것이 오면 다시 자주 묻는다: ${post.asked}")
        job.cancel()
    }

    @Test fun manyReadsFitInEnvelopes() = run {
        repeat(450) { a.send("$it") }; until { post.count == 0 && !a.pending }
        repeat(5) { b.older() }; b.see(); assertTrue(b.messages.size == 450 && b.messages.all { it.seen })
        until { !b.pending && post.count == 0 }; repeat(5) { a.older() }
        assertEquals(450, a.messages.count { it.stage == Message.Stage.READ })
    }

    @Test fun plansAreSharedAndNotesAreNot() = run {
        val m = a.send("토요일 7시에 성수역에서 볼까?"); val n = a.send("나 복숭아 알레르기 있잖아"); settle()
        val plan = a.remember(m)!!; assertNull(a.remember(m), "같은 말은 한 번만 기억한다")
        val note = b.remember(b.at(n))!!; settle()
        assertEquals("성수역", plan.name); assertEquals(plan.id, b.plan?.id); assertNotNull(b.memory(b.at(m)))
        assertEquals("못 먹는 거", note.list); assertEquals("복숭아 (알레르기)", note.title); assertFalse(note.aboutMe, "민호 폰에서는 상대(지우)의 메모")
        assertEquals(1, a.memories.size)
        b.forget(b.plan!!); settle(); assertEquals(0, a.memories.size)
    }

    @Test fun editedPlanChangesOnBothPhones() = run {
        plan(); b.change(b.plan!!.id, "성수 산책", on(3), "서울숲"); settle()
        assertEquals("성수 산책", a.plan?.name); assertEquals(b.plan?.time, a.plan?.time); assertEquals("서울숲", a.plan?.place)
        assertEquals(true, a.plan?.mine, "고쳐도 누가 넣었는지는 그대로"); assertEquals(false, b.plan?.mine); assertEquals(1, a.memories.size)
    }

    @Test fun planWrittenByHandIsShared() = run {
        val x = b.plan("영화 보기", on(2), null); settle()
        assertEquals(x.id, a.plan?.id); assertEquals("영화 보기", a.plan?.name); assertEquals(x.time, a.plan?.time); assertEquals(false, a.plan?.mine); assertNull(a.plan?.from)
    }

    @Test fun deletedPlanComesBackOnBothPhones() = run {
        plan(); val undo = b.forget(b.plan!!); assertNull(b.plan)
        undo(); settle() // 지운 것과 되돌린 것이 한꺼번에 도착한다
        assertEquals(true, a.plan?.mine); assertEquals(false, b.plan?.mine)
        val again = b.forget(b.plan!!); settle(); assertNull(a.plan)
        again(); settle(); assertEquals(true, a.plan?.mine); assertEquals(1, a.memories.size)
    }

    @Test fun bothPhonesAgreeWhenTheyChangeTheSamePlanAtOnce() = run {
        plan(); post.down = true
        a.change(a.plan!!.id, "먼저", on(1), null); delay(5); b.change(b.plan!!.id, "나중", on(2), null)
        settle(); post.down = false; settle()
        assertEquals("나중", a.plan?.name); assertEquals("나중", b.plan?.name); assertEquals(b.plan?.time, a.plan?.time)
        // 한쪽이 고친 뒤에 다른 쪽이 지웠으면 둘 다 지워지고, 지운 뒤에 고쳤으면 둘 다 남는다
        post.down = true; a.change(a.plan!!.id, "고침", on(1), null); delay(5); val undo = b.forget(b.plan!!)
        settle(); post.down = false; settle(); assertNull(a.plan); assertNull(b.plan)
        undo(); settle(); post.down = true; a.forget(a.plan!!); delay(5); b.change(b.plan!!.id, "마지막", on(1), null)
        settle(); post.down = false; settle(); assertEquals("마지막", a.plan?.name); assertEquals("마지막", b.plan?.name)
    }

    @Test fun padIsSavedAsWritten() = run {
        b.remember(b.send("너 고수 못 먹지")); assertEquals(1, b.memories.size)
        val me = b.memories[0].aboutMe; val pad = b.pad(me); val kept = pad[0].lines[0]
        b.write(listOf(pad[0].copy(lines = listOf(Topic.Line(text = " 가지 "), kept, Topic.Line(text = "  "))), Topic("신발 사이즈", listOf(Topic.Line(text = "240"))), Topic("", listOf(Topic.Line(text = "제목 없음")))), me)
        val now = b.pad(me)
        assertEquals(listOf(pad[0].name, "기억할 것", "신발 사이즈"), now.map { it.name }); assertEquals(listOf("가지", kept.text), now[0].lines.map { it.text }); assertEquals(kept.from, now[0].lines[1].from, "어느 말에서 왔는지 잊지 않는다")
        assertTrue(b.pad(!me).isEmpty())
        b.write(emptyList(), me); assertTrue(b.memories.isEmpty())
        settle(); assertTrue(a.memories.isEmpty(), "메모는 상대에게 가지 않는다")
    }

    @Test fun profileReachesPartnerOnceEditingEnds() = run {
        a.editing = true; a.edit { copy(me = me.copy(name = "지", line = "퇴근 중")) }; settle(); assertEquals("지우", b.pair.you.name)
        val birth = Instant.ofEpochSecond(800_000_000)
        a.edit { copy(me = me.copy(name = "지우개", tint = Tint.SKY, birth = birth)) }; a.editing = false; settle()
        assertEquals(Card("지우개", Tint.SKY, "퇴근 중", birth), b.pair.you)
        b.edit { copy(nick = "우리 지우") }; settle(); assertEquals("우리 지우", b.partner); assertEquals("지우개", a.pair.me.name); assertEquals(0, post.count)
    }

    @Test fun firstDayIsShared() = run {
        val day = LocalDate.now().minusDays(99)
        b.since(day); settle(); assertEquals(day.start(), a.pair.start); assertEquals(100, a.dayNumber); assertEquals(100, b.dayNumber)
    }

    @Test fun oldMessageCanBeFoundAgain() = run {
        val first = a.send("처음"); delay(2); repeat(120) { a.send("$it") }
        assertFalse(a.messages.any { it.id == first.id }); assertTrue(a.reveal(first.id)); assertTrue(a.messages.any { it.id == first.id }); assertFalse(a.reveal(UUID.randomUUID()))
    }

    @Test fun privateNumbersAreHiddenInMemory() = run {
        val x = a.remember(a.send("내일 3시에 010-1234-5678 로 전화"))!!
        assertFalse("1234" in x.title); assertTrue("가림" in x.title)
        // 혼자 보는 메모에는 적힌 그대로 남는다. AI 가 가린 글로 제목을 지어 와도 같다
        assertEquals("현관 비번 1234*", a.remember(a.send("현관 비번 1234*"))?.title)
        val m = a.send("우리 집 비번 9876*")
        assertEquals("우리 집 비번 9876*", a.remember(m, Remember.item(Mask.apply(m.text!!).text, m.at, Thought("note", "기억할 것", "집 비밀번호", "speaker")))?.title)
    }

    @Test fun onlyRecentMessagesAreLoaded() = run {
        repeat(100) { a.send("$it") }
        assertEquals(90, a.messages.size); assertTrue(a.hasOlder); assertEquals("99", a.messages[0].text)
        a.older(); assertEquals(100, a.messages.size); assertFalse(a.hasOlder)
    }

    @Test fun settingsStayOnThisPhone() = run {
        val file = app.getSharedPreferences("test-prefs", Context.MODE_PRIVATE).apply { edit().clear().commit() }
        fun open() = Store(Post.Window(post, 0, false), shelf(), file, scope)
        val s = open(); assertEquals(Store.Prefs(), s.prefs); assertFalse(s.shut)
        s.prefer { copy(size = 3, shade = Store.Prefs.Shade.DARK, lock = true) }; s.unlink()
        val again = open(); assertEquals(s.prefs, again.prefs, "연결을 끊어도 고른 설정은 남는다"); assertTrue(again.shut, "잠가 두었으면 잠긴 채로 열린다")
        file.edit().putString("prefs", """{"size":2}""").commit(); val old = open()
        assertEquals(2, old.prefs.size, "설정이 늘어도 전에 고른 것은 남는다"); assertTrue(old.prefs.bell)
        app.deleteSharedPreferences("test-prefs")
    }

    @Test fun notificationsFollowTheSettings() = run {
        a.phone("ab"); delay(200); assertEquals(mapOf("ab" to true), post.phones)
        a.notify(bell = true, shows = false); assertEquals(mapOf("ab" to false), post.phones)
        a.notify(bell = false, shows = false); assertEquals(emptyMap(), post.phones)
        post.down = true; assertFailsWith<RelayError> { a.notify(bell = true, shows = true) }
        assertFalse(a.prefs.bell, "서버에 적지 못하면 되돌린다")
    }

    @Test fun lockedScreenDoesNotReadMessages() = run {
        b.shut = true; val m = a.send("안녕"); settle(); b.see(); settle(); assertEquals(Message.Stage.GOT, a.at(m).stage)
        b.shut = false; b.see(); settle(); assertEquals(Message.Stage.READ, a.at(m).stage)
    }

    @Test fun everythingSurvivesRestart() = run {
        app.deleteDatabase("test.db"); val file = app.getSharedPreferences("test-pair", Context.MODE_PRIVATE).apply { edit().clear().commit() }
        fun open() = Store(Post.Window(post, 0, false), shelf("test.db", "kept"), file, scope)
        post.down = true
        open().let { s -> s.edit { a.pair }; s.remember(s.send("나 고수 못 먹어")); delay(2); s.send(byteArrayOf(1, 2, 3), 1.5); s.sync() }
        post.down = false
        val s = open()
        assertEquals(a.pair, s.pair); assertEquals(listOf(null, "나 고수 못 먹어"), s.messages.map { it.text }); assertContentEquals(byteArrayOf(1, 2, 3), s.photo(s.messages[0].id).readBytes()); assertEquals(listOf("고수"), s.memories.map { it.title })
        assertEquals(1, s.photos(now().minusSeconds(60), now().plusSeconds(60)).size)
        s.sync(); b.sync(); assertEquals(listOf("나 고수 못 먹어"), b.messages.mapNotNull { it.text }, "꺼지기 전에 못 보낸 말도 다시 켜면 간다") // 사진은 따로 올라가므로 먼저 올 수도 나중에 올 수도 있다
        app.deleteDatabase("test.db"); app.deleteSharedPreferences("test-pair")
    }

    @Test fun photoReachesTheOtherPhoneAndLeavesTheServer() = run {
        val m = a.send(byteArrayOf(1, 2, 3), 0.5); a.send("봐 봐")
        until { b.messages.any { it.id == m.id && it.hasPhoto } && a.at(m).stage == Message.Stage.GOT }
        val got = b.at(m); assertEquals(0.5, got.ratio); assertContentEquals(byteArrayOf(1, 2, 3), b.photo(m.id).readBytes())
        until { post.album.isEmpty() }
        assertEquals(1, b.photos(now().minusSeconds(60), now().plusSeconds(60)).size)
    }

    @Test fun photoThatExpiredIsNotCounted() = run {
        post.gone = true; a.send(byteArrayOf(1), 1.0)
        until { b.messages.firstOrNull()?.lost == true }
        assertFalse(b.photo(b.messages[0].id).exists()); assertFalse(b.messages[0].missing); assertEquals(0, b.photos(Instant.EPOCH, now().plusSeconds(60)).size)
    }

    @Test fun leavingClearsOnlyMyPhone() = run {
        a.send("안녕"); plan(); b.unlink()
        assertFalse(b.home); assertTrue(b.pair.signed); assertEquals("민호", b.pair.me.name); assertEquals(0, b.messages.size); assertEquals(0, b.memories.size)
        a.send("거기 있어?"); a.sync(); assertTrue(a.pair.ended); assertTrue(a.home); assertEquals(3, a.messages.size, "남은 사람의 대화는 그대로")
        a.unlink(); assertFalse(a.home); assertFalse(a.pair.ended); assertEquals(0, a.messages.size)
    }

    @Test fun onlyTheSamePersonGetsTheTalkBack() = run {
        val me = UUID.randomUUID(); a.entered(me); a.send("안녕"); settle()
        a.logout(); assertFalse(a.home); a.entered(me); assertTrue(a.home); assertEquals(1, a.messages.size)
        a.logout(); a.entered(UUID.randomUUID()); assertEquals(0, a.messages.size); assertEquals("", a.pair.me.name)
    }

    @Test fun newPhoneGetsNamesAndPlansBack() = run {
        a.plan("영화 보기", on(2), null); val day = LocalDate.now().minusDays(100); b.since(day); settle()
        val new = make(0, "지우", Tint.SKY); repeat(3) { new.sync(); b.sync() }
        assertEquals("민호", new.pair.you.name); assertEquals(day.start(), new.pair.start); assertEquals(listOf("영화 보기"), new.memories.map { it.name }); assertEquals(true, new.memories.first().mine); assertEquals(Tint.SKY, b.pair.you.tint)
    }

    @Test fun aiHearsOnlyWhatWasAllowed() = run {
        val s = make(0, "지우", Tint.APRICOT, ai = true); s.sync()
        val m = s.send("토요일 7시에 성수역에서 봐. 내 번호 010-1234-5678")
        assertTrue(s.shouldAsk); assertNull(s.think(m))
        s.edit { copy(ai = false) }; assertFalse(s.shouldAsk); assertNull(s.think(m)); assertEquals(emptyList(), post.said, "동의하기 전에는 보내지 않는다")
        s.edit { copy(ai = true) }; assertNull(s.think(m)); assertNull(s.adult); s.edit { copy(grown = now().plusSeconds(86_400)) }; assertEquals(false, s.adult); assertFalse(s.sends)
        assertNull(s.think(m)); assertEquals(Store.By.OFF, s.route(listOf("서울숲", "우동집"), now()).second); assertEquals(emptyList(), post.said, "만 18세가 되기 전에는 보내지 않는다")
        s.edit { copy(grown = now()) }; assertTrue(s.sends); val x = s.think(m); assertEquals(1, post.said.size); assertFalse("1234" in post.said[0]); assertEquals(0, s.plus.left)
        val plan = s.remember(m, x)!!; assertEquals("성수 데이트", plan.name); assertNotNull(plan.time); assertEquals("성수역", plan.place)
        assertNull(s.think(s.send("나 고수 못 먹어")), "다 쓰면 휴대폰의 규칙으로"); assertEquals(0, s.plus.left)
    }

    @Test fun courseIsMade() = run {
        val s = make(0, "지우", Tint.APRICOT, ai = true); val start = now().plusSeconds(2 * 86400); s.sync()
        s.route(listOf("서울숲", "우동집"), start).let { (xs, by) -> assertEquals(Store.By.OFF, by, "동의하기 전에는 보내지 않는다"); assertEquals(listOf("서울숲", "우동집"), xs.map { it.name }) }
        s.edit { copy(ai = true, grown = Instant.EPOCH) }
        s.route(listOf("서울숲", "우리 집 010-1234-5678"), start).let { (xs, by) -> assertEquals(Store.By.AI, by); assertEquals(listOf("우리 집 010-1234-5678", "서울숲"), xs.map { it.name }, "보여 주는 이름은 적은 그대로") }
        assertFalse(post.said.any { "1234" in it }, "번호는 가려서 보낸다")
        s.route(listOf("가", "나"), start).let { (xs, by) -> assertEquals(Store.By.USED, by); assertEquals(listOf("가", "나"), xs.map { it.name }) }
    }

    @Test fun courseGoesOnBothCalendars() = run {
        val m = a.send(Play.course(Course.build(listOf(Course.Place("서울숲"), Course.Place("우동집")), now().plusSeconds(200_000)))); settle()
        val x = b.book(b.at(m))!!; assertNull(b.book(b.at(m)), "한 번만 넣는다"); settle()
        assertEquals("서울숲 데이트", x.name); assertEquals("서울숲 데이트", a.plan?.name); assertEquals("서울숲, 우동집", a.plan?.place); assertNotNull(a.memory(a.at(m)), "보낸 쪽에서도 넣은 것으로 보인다")
    }

    @Test fun linksOpenTheRightPlace() = run {
        val s = make(0, "지우", Tint.APRICOT); s.visit("join", "482913"); assertEquals("482913", s.invited); s.visit("chat", null); assertEquals(1, s.knocks)
        a.visit("join", "482913"); assertNull(a.invited, "이미 이어진 사람은 링크를 눌러도 그대로")
    }

    @Test fun photoIsShrunk() = run {
        val f = File(app.cacheDir, "big.png"); f.outputStream().use { Bitmap.createBitmap(3000, 2000, Bitmap.Config.RGB_565).compress(Bitmap.CompressFormat.PNG, 100, it) }
        val small = Shrink.photo(app, Uri.fromFile(f))!!; assertEquals(1.5, small.ratio, 0.01)
        val kept = File(app.cacheDir, "small.jpg").apply { writeBytes(small.data) }; assertEquals(1280, Shrink.image(kept, 4000)?.width)
        f.writeText("글"); assertNull(Shrink.photo(app, Uri.fromFile(f))); f.delete(); kept.delete()
    }
}

/** 서버와 같은 규칙으로 움직이는 우체국. 줄을 끊거나(down) 지웠다는 답을 잃어버릴(deaf) 수 있다 */
internal class Post {
    private var day: Instant? = null
    private val box = mutableListOf<Pair<Int, Envelope>>()
    private var left = 1
    private var adult = false
    var down = false
    var deaf = false
    /** 사진이 7일을 넘겨 지워진 것처럼 */
    var gone = false
    val album = mutableMapOf<UUID, ByteArray>()
    val said = mutableListOf<String>()
    /** 알림을 받는 휴대폰과 내용을 보일지 */
    val phones = mutableMapOf<String, Boolean>()
    val count: Int get() = box.size
    /** 물어본 횟수 */
    var asked = 0
    /** 넷에 한 번씩 끊긴다. 서버에 닿기 전일 수도, 닿은 뒤에 답만 잃을 수도 있다 */
    var storm: Random? = null
    var drops = 0
    private var last = Instant.EPOCH
    private fun stamp(): Instant { last = maxOf(now(), last.plusMillis(1)); return last }
    private fun shake() { if (storm?.nextInt(4) == 0) { drops += 1; no(RelayError.Why.OFFLINE) } }
    private fun line() { if (down) no(RelayError.Why.OFFLINE); shake() }
    private fun no(why: RelayError.Why): Nothing = throw RelayError(why)
    private fun ask(text: String) { if (!adult) no(RelayError.Why.AGE); if (left == 0) no(RelayError.Why.USED_UP); left -= 1; said += text }

    class Window(private val post: Post, private val me: Int, override val thinks: Boolean) : Relay {
        override suspend fun invite() = "123456"
        override suspend fun accept(code: String) { post.line(); post.day = now() }
        override suspend fun linked(): Instant? { post.line(); return post.day }
        override suspend fun send(id: UUID, body: Envelope.Body) { post.line(); if (post.day == null) post.no(RelayError.Why.NOT_LINKED); if (post.box.none { it.second.id == id }) post.box += (1 - me) to Envelope(id, post.stamp(), body); post.shake() }
        override suspend fun pull(): List<Envelope> { post.asked += 1; post.line(); return post.box.filter { it.first == me }.map { it.second }.take(200) }
        override suspend fun ack(ids: List<UUID>) { if (post.deaf) post.no(RelayError.Why.OFFLINE); post.line(); post.box.removeAll { it.first == me && it.second.id in ids }; post.shake() }
        override suspend fun put(id: UUID, photo: ByteArray) { post.line(); if (!post.gone) post.album[id] = photo; post.shake() }
        override suspend fun fetch(id: UUID): ByteArray { post.line(); return post.album[id] ?: post.no(RelayError.Why.NOT_FOUND) }
        override suspend fun drop(id: UUID) { post.album.remove(id) }
        override suspend fun leave() { post.line(); post.day = null; post.box.clear() }
        override suspend fun device(phone: String, shows: Boolean?) { post.line(); if (shows == null) post.phones.remove(phone) else post.phones[phone] = shows }
        override suspend fun grown() { post.adult = true }
        override suspend fun think(text: String, at: Instant): Answer<Thought> { post.ask(text); return Answer(Thought("plan", "기억할 것", "성수 데이트", "speaker", place = "성수역"), post.left) }
        override suspend fun route(places: List<String>, gaps: List<List<Int>>, at: Instant): Answer<List<Course.Leg>> { post.ask(places.joinToString(" ")); return Answer(places.indices.reversed().map { Course.Leg(it, 60) }, post.left) }
    }
}
