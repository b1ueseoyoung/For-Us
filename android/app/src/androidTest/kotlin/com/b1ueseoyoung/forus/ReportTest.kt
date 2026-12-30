package com.b1ueseoyoung.forus

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import androidx.test.platform.app.InstrumentationRegistry
import com.b1ueseoyoung.forus.core.Term
import com.b1ueseoyoung.forus.core.Tint
import java.io.File
import java.time.Duration
import java.time.Instant
import kotlin.math.ceil
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking

/** 계절마다 모든 장면을 여러 시각으로 그려 한 장에 모은다 */
class ReportTest {
    private val app = InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as ForUS
    private val dir = app.getExternalFilesDir("shots")!!
    private val all = Part.entries.toSet()

    private fun open(vararg on: String): Store = demo(app, Intent().putExtra("demo", "chat").apply { on.forEach { putExtra(it, "1") } })!!
    private fun run(work: suspend () -> Unit) = runBlocking(Dispatchers.Main) { work() }
    private val Store.terms get() = listOf(Term.at(Instant.now())) + pastTerms
    private fun keep(b: Bitmap, name: String) = File(dir, "$name.jpg").outputStream().use { b.compress(Bitmap.CompressFormat.JPEG, 88, it) }
    /** 휴대폰 화면만 한 장면들을 줄지어 그린다 */
    private fun sheet(name: String, wide: Int, tall: Double, rows: List<List<Pen.() -> Unit>>) {
        val k = wide / Paint.W; val high = ceil(tall * k).toInt()
        val b = Bitmap.createBitmap(rows.maxOf { it.size } * (wide + 6), rows.size * (high + 6), Bitmap.Config.ARGB_8888)
        val pen = Pen(app); pen.c = Canvas(b)
        rows.forEachIndexed { y, row -> row.forEachIndexed { x, draw -> pen.layer { move(x * (wide + 6.0), y * (high + 6.0)); grow(k); clip(pic(0.0, 0.0, Paint.W, tall)); draw() } } }
        keep(b, name)
    }
    private suspend fun make(term: Term, store: Store): Pair<List<Slide>, Stage> { val r = Report.make(term, store); val s = r.stage.copy(H = 2341.0, top = 330.0, bottom = 2091.0); return Slides.all(r.recap, s) to s }
    private fun memo(x: Slide, t: Double) = Slide.Memo().apply { if (x.question != null && t > 2000) { pick = true; at = 1500.0 } }

    @Test fun everySlideOfEverySeason() = run {
        val store = open("past"); assertEquals(4, store.terms.map { it.season }.toSet().size)
        for (term in store.terms) {
            val (slides, s) = make(term, store); val ids = slides.map { it.id }
            assertEquals("cover", ids.first()); assertEquals("end", ids.last())
            if (Duration.between(term.from, term.to).toDays() > 60) { assertTrue("photo" in ids); assertTrue(ids.size > 5) } // 막 시작한 계절은 셀 것이 적다
            sheet("r1-${term.season}", 200, s.H, listOf(900.0, 2500.0, 4000.0, 2e4).map { t -> slides.map { x -> { x.draw(this, t, s, memo(x, t)) } } })
            sheet("r2-${term.season}-turns", 200, s.H, listOf(listOf(0.12, 0.3, 0.45, 0.6, 0.8).map { p -> { s.cross(this, p, 1.0, { slides[0].draw(this, 4200.0, s, Slide.Memo()) }, { slides[1].draw(this, 700.0, s, Slide.Memo()) }) } }))
        }
    }

    /** 어두운 색을 골라도 모든 장면의 글자가 읽히는지 그려 본다 */
    @Test fun darkTints() = run {
        val store = open("past")
        for ((me, you) in listOf(Tint.NAVY to Tint.APRICOT, Tint.NAVY to Tint.CHARCOAL)) {
            store.edit { copy(me = this.me.copy(tint = me), you = this.you.copy(tint = you)) }
            val made = store.terms.map { make(it, store) }
            sheet("r3-dark-$you", 200, 2341.0, made.map { (slides, s) -> slides.map { x -> { x.draw(this, 2e4, s, memo(x, 2e4)) } } })
        }
    }

    @Test fun sharedPictureHidesNicknameAndWords() = run {
        val store = open("past"); store.edit { copy(nick = "곰돌이") }; val term = store.pastTerms.first()
        val r = Report.make(term, store); assertEquals("곰돌이", r.stage.left.name); val slides = Slides.all(r.recap, r.stage)
        for (id in listOf("end", slides[1].id)) { val b = r.picture(app, id, "민호"); assertEquals(1080, b.width); assertEquals(1920, b.height); keep(b, "r4-share-$id") }
        for (x in slides) if (x.id in listOf("hello", "letter", "heart", "cover")) assertFalse(x.share, "대화가 담긴 장면은 따로 보내지 않는다")
    }

    @Test fun everyKeepsake() = run {
        val store = open("past"); store.edit { copy(nick = "곰돌이") }; val term = store.pastTerms.first()
        val plain = Report.make(term, store); val sent = plain.recap.photos.size; assertTrue(plain.pics.isNotEmpty())
        for (f in Format.entries) keep(plain.picture(app, f, "민호", all, ""), "r5-$f")
        val tall = Bitmap.createBitmap(600, 900, Bitmap.Config.ARGB_8888).apply { eraseColor(0xFF2AA7B8.toInt()) }
        store.addPrint(Shrink.jpeg(tall), term.to.minusSeconds(1))
        val own = Report.make(term, store); val first = own.pics.first()
        assertTrue(first.own); assertEquals(900, own.stage.photos.first().height); assertEquals(sent, own.recap.photos.size, "직접 올린 사진은 주고받은 사진으로 세지 않는다"); assertEquals("", own.stage.notes.first().date)
        for (f in Format.entries) keep(own.picture(app, f, "민호", setOf(Part.TOPICS, Part.STATS), "올가을 제일 좋았던 하루였어"), "r6-$f-own")
        store.edit { copy(cover = plain.pics[1].id) }; val moved = Report.make(term, store); assertEquals(plain.pics[1].id, moved.pics.first().id); assertEquals(own.pics.size, moved.pics.size)
        store.dropPrint(first.id); assertEquals(plain.pics.map { it.id }, Report.make(term, store).pics.map { it.id })
    }

    @Test fun todayOnly() = run {
        val r = Report.make(Term.today(Instant.now()), open(), today = true); assertEquals("오늘", r.stage.word); assertFalse("-" in r.stage.range)
        for (f in Format.entries) if (f != Format.POLAROID || r.pics.isNotEmpty()) keep(r.picture(app, f, "민호", setOf(Part.TOPICS, Part.MOMENTS, Part.STATS), ""), "r7-today-$f")
    }

    @Test fun bannerCanBePutAway() = run {
        val store = open("past"); val news = store.news ?: return@run // 계절이 바뀌고 두 주 동안만 뜬다
        assertNotEquals(news.id, store.pair.shut); store.edit { copy(shut = news.id) }; assertNull(store.news)
    }
}
