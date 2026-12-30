package com.b1ueseoyoung.forus

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint as Brush
import androidx.test.platform.app.InstrumentationRegistry
import com.b1ueseoyoung.forus.core.Card
import com.b1ueseoyoung.forus.core.Envelope
import com.b1ueseoyoung.forus.core.Term
import com.b1ueseoyoung.forus.core.Tint
import java.io.File
import java.time.Duration
import java.time.Instant
import java.util.UUID
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.runBlocking

/**
 * 대화가 3만 건, 사진이 500장 쌓인 휴대폰에서 자주 하는 일이 얼마나 걸리는지 잰다. 아이폰의 SpeedTests 와 같은 대화다.
 * 가상 휴대폰에서 잰 숫자라 실제 휴대폰과 다르다. 한도는 갑자기 느려진 것만 잡도록 넉넉하게 둔다
 */
class SpeedTest {
    private val app: Context = InstrumentationRegistry.getInstrumentation().targetContext
    private val notes = File(app.getExternalFilesDir("shots")!!, "speed.txt")

    private inline fun <T> time(name: String, within: Double, work: () -> T): T {
        val from = System.nanoTime(); val out = work(); val ms = (System.nanoTime() - from) / 1e6
        notes.appendText("SPEED $name: ${Math.round(ms)}ms\n"); assertTrue(ms < within * 1000, "$name ${ms}ms")
        return out
    }
    private fun photo(n: Int): ByteArray {
        val b = Bitmap.createBitmap(1280, 960, Bitmap.Config.ARGB_8888); val c = Canvas(b); val p = Brush(); var x = n + 1
        for (i in 0 until 1200) { x = x * 1664525 + 1013904223; p.color = Color.HSVToColor(floatArrayOf((x ushr 24) / 255f * 360, 0.5f, 0.9f)); val l = i % 40 * 32f; val t = i / 40 * 32f; c.drawRect(l, t, l + 32, t + 32, p) }
        return Shrink.jpeg(b)
    }

    @Test fun thirtyThousandMessages() = runBlocking(Dispatchers.Main) {
        notes.delete(); app.deleteDatabase("speed.db"); val album = File(app.cacheDir, "speed").apply { deleteRecursively() }
        val file = app.getSharedPreferences("speed-pair", Context.MODE_PRIVATE).apply { edit().clear().commit() }
        val scope = MainScope(); val post = Post(); val you = Post.Window(post, 1, false)
        fun shelf() = Shelf(app, "speed.db", album)
        fun phone() = Store(Post.Window(post, 0, false), shelf(), file, scope)
        val now = now(); val term = Term.at(now, 1); val first = now.minusSeconds(730 * 86400L); val pics = List(5, ::photo); val start = UUID.randomUUID()
        val said = listOf("오늘 뭐 먹을까", "곱창 어때 ㅋㅋㅋ", "나 지금 퇴근했어", "보고싶어", "토요일 7시에 성수역에서 볼까?", "좋아", "비 온대 우산 챙겨", "영화 예매했어", "사랑해", "잘 자")
        // 2년 동안의 대화. 지난 계절 하나에만 11,000건이 있다
        fun between(a: Instant, b: Instant, k: Int, n: Int): Instant = a.plusMillis(Duration.between(a, b).toMillis() * k / n)
        fun at(i: Int) = if (i < 18_000) between(first, term.from, i, 18_000) else if (i < 29_000) between(term.from, term.to, i - 18_000, 11_000) else between(term.to, now.minusSeconds(60), i - 29_000, 1000)
        shelf().let { box ->
            box.all {
                for (i in 0 until 30_000) {
                    val isPhoto = i % 60 == 30
                    val m = Message(if (i == 0) start else UUID.randomUUID(), i % 7 < 3, at(i), if (isPhoto) null else said[i % said.size], 4.0 / 3, Message.Stage.READ, yourEmoji = if (i % 50 == 7) "❤️" else null, seen = true)
                    box.put(m); if (isPhoto) box.save(m.id, pics[i / 60 % pics.size])
                }
            }
            box.close()
        }
        phone().edit { val me = Card("지우", Tint.APRICOT); copy(signed = true, start = first, me = me, you = Card("민호", Tint.LILAC), sent = me) }
        you.accept("123456")
        val s = time("앱을 켜고 최근 대화 읽기", 2.0) { phone() }; assertEquals(90, s.messages.size); assertTrue(s.hasOlder)
        time("글 보내기", 1.0) { s.send("나 도착했어") }
        s.sync()
        time("지난 대화 90개 더 읽기", 1.0) { s.older() }
        val month = time("한 달 사진 찾기", 2.0) { s.photos(term.from, term.from.plusSeconds(30 * 86400L)) }; assertTrue(month.size > 50)
        repeat(200) { you.send(UUID.randomUUID(), Envelope.Body.text("$it")) }
        time("밀린 말 200개 받기", 10.0) { s.sync() }; assertEquals("199", s.messages[0].text)
        assertEquals(11_000, s.count(term))
        val r = time("대화 11,000건인 계절의 리포트 만들기", 20.0) { Report.make(term, s) }
        val card = time("공유 그림(1080×1920) 그리기", 5.0) { r.picture(app, Format.RECAP, "민호", Part.entries.toSet(), "") }; assertEquals(1920, card.height)
        assertTrue(time("2년 전 첫 말까지 거슬러 가기", 30.0) { s.reveal(start) })
        time("그 상태에서 글 보내기", 10.0) { s.send("이거 기억나?") }; assertEquals(90, s.messages.size, "보내면 거슬러 불러온 말은 접는다")
        scope.cancel(); app.deleteDatabase("speed.db"); app.deleteSharedPreferences("speed-pair"); album.deleteRecursively(); Unit
    }
}
