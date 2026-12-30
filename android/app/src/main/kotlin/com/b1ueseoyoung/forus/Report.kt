package com.b1ueseoyoung.forus

import android.content.Context
import android.graphics.Bitmap
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.changedToUp
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.b1ueseoyoung.forus.core.Recap
import com.b1ueseoyoung.forus.core.Talk
import com.b1ueseoyoung.forus.core.Term
import com.b1ueseoyoung.forus.core.Tint
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.oneLine
import java.io.File
import java.time.Instant
import java.time.ZoneId
import java.util.UUID
import kotlin.math.min
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** 리포트 하나를 그리는 데 필요한 것. 세는 일은 화면 밖에서 한다 */
class Report(val recap: Recap, val stage: Stage, val pics: List<Pic>) {
    /** 리포트에 쓸 수 있는 사진. own 은 대화에 없이 직접 올린 것 */
    class Pic(val id: UUID, val own: Boolean)

    /** 공유할 그림. 내가 부르는 이름 대신 본명을 쓴다 */
    suspend fun picture(context: Context, slide: String, partner: String): Bitmap = draw(context) { val s = safe(partner); Slides.all(recap, s).first { it.id == slide }.draw(this, 2e4, s, Slide.Memo()) }
    /** 고른 모양으로 그린 그림 */
    suspend fun picture(context: Context, format: Format, partner: String, show: Set<Part>, line: String): Bitmap = draw(context) { safe(partner).copy(show = show, line = line).keepsake(this, format, recap) }
    private fun safe(partner: String) = stage.copy(safe = true, left = stage.left.copy(name = partner), H = 1920.0, top = 130.0, bottom = 1790.0)
    private suspend fun draw(context: Context, work: Pen.() -> Unit): Bitmap = withContext(Dispatchers.Default) {
        Bitmap.createBitmap(1080, 1920, Bitmap.Config.ARGB_8888).also { b -> Pen(context).apply { c = android.graphics.Canvas(b) }.work() }
    }

    companion object {
        /** side 는 사진을 읽는 크기, few 는 쓸 사진 수 */
        suspend fun make(term: Term, store: Store, today: Boolean = false, few: Int = 5, side: Int = 1280): Report {
            val me = store.pair.me; val you = store.pair.you; val cover = store.pair.cover; val walks = store.walks; val partner = store.partner; val together = "${store.dayNumber}일째"
            return withContext(Dispatchers.IO) {
                val found = store.messages(term).filter { !it.missing && !it.lost && it.game == null }
                val recap = Recap(found.map { Talk(it.mine, it.at, it.text?.oneLine, listOfNotNull(it.myEmoji, it.yourEmoji), it.id) }, walks, term)
                val pics = (store.prints(term).map { Pic(it.id, true) } + recap.photos.map { Pic(it, false) }).sortedByDescending { it.id == cover } // 고른 사진을 맨 앞에 쓴다
                val shown = pics.take(few).mapNotNull { p -> Shrink.image(store.photo(p.id), side)?.let { p.id to it } }
                fun walk(m: Message) = recap.walks.firstOrNull { it.at.day() == m.at.day() }?.label
                fun person(mine: Boolean): Stage.Person { val c = if (mine) me.tint.look else you.tint.beside(me.tint); return Stage.Person(mine, if (mine) me.name else partner, if (term.season.night) c.lit else c.fill, c.deep, c.wash) }
                val said = shown.map { (id, _) -> found.firstOrNull { it.id == id } }
                val images = shown.toMap()
                val first = said.firstOrNull()
                val hearts = listOfNotNull(first?.myEmoji, first?.yourEmoji).size
                Report(recap, Stage(
                    person(false), person(true), Tint.ours(me.tint, you.tint).fill, together, term.season, term.year, term.range, shown.map { it.second }, found.map { Stage.Bit(it.mine, it.text?.oneLine, images[it.id]) },
                    if (first == null) "직접 고른 장면" else walk(first) ?: "이 장면", if (first == null) "" else Say.short(first.at) + if (hearts > 0) ", 반응 ${hearts}개" else "",
                    said.map { m -> Stage.Note(m?.let(::walk) ?: "", m?.at?.let(::dot) ?: "") }, today = today,
                ), pics)
            }
        }
    }
}

private fun dot(d: Instant): String = d.day().let { "${it.monthValue}.${it.dayOfMonth}" }
/** "9.1 - 11.30" */
val Term.range: String get() { val a = dot(from); val b = dot(to.minusSeconds(1)); return if (a == b) a else "$a - $b" }
val Term.months: String get() = "${from.day().monthValue}월부터 ${to.minusSeconds(1).day().monthValue}월까지"

/** 배너로 알릴 지난 계절. 계절이 바뀌고 두 주 동안만 있고, 지우면 이 휴대폰에는 다시 뜨지 않는다 */
val Store.news: Term?
    get() {
        val now = now()
        val t = Launch.season?.let { s -> Term.past(now, now.atZone(ZoneId.systemDefault()).minusYears(1).toInstant()).firstOrNull { it.season == s } } ?: Term.fresh(now)
        return t?.takeIf { it.id != pair.shut && count(it) > 0 }
    }
/** 끝난 계절 가운데 이야기한 것이 있는 계절, 가까운 것부터 */
val Store.pastTerms: List<Term> get() = began?.let { Term.past(now(), it) }.orEmpty().filter { count(it) > 0 }
/** 두 사람 달력에 있는 약속. 나만 보는 메모는 리포트에 넣지 않는다 */
val Store.walks: List<Recap.Walk> get() = memories.mapNotNull { x -> x.time?.let { Recap.Walk(it.at, x.name) } }.sortedBy { it.at }

/** 리포트의 도구로 그리는 자리. 가로는 늘 1080 이고, draw 가 읽은 값이 바뀌면 다시 그린다 */
@Composable
private fun Film(modifier: Modifier, draw: Pen.(tall: Double) -> Unit) {
    val context = LocalContext.current
    val pen = remember { Pen(context) }
    Canvas(modifier) { drawIntoCanvas { pen.c = it.nativeCanvas; pen.layer { grow(size.width / Paint.W); draw(size.height / size.width * Paint.W) } } }
}

/** 누르면 그 계절의 리포트가 열리는 카드. 배너와 지난 리포트가 함께 쓴다 */
@Composable
fun SeasonCard(term: Term, news: Boolean = false, still: Boolean = false, open: () -> Unit) {
    val store = LocalStore.current
    val stop = LocalCalm.current || still
    val covered = LocalCovered.current
    val me = store.pair.me.tint; val you = store.pair.you.tint
    val (all, photos) = remember(term.id, store.messages) { store.count(term) to store.photos(term.from, term.to).size }
    val stage by produceState<Stage?>(null, term.id, all, me, you, store.pair.cover) { value = Report.make(term, store, few = 1, side = 480).stage }
    var t by remember { mutableDoubleStateOf(0.0) }
    LaunchedEffect(stage != null, stop, covered) {
        if (stop) t = 2e4 else if (stage != null && !covered) { var last = withFrameNanos { it }; while (true) withFrameNanos { if (it - last > 30_000_000) { t += min(60.0, (it - last) / 1e6); last = it } } }
    }
    val blank = you.beside(me).let { Stage.bg(term.season, it.fill, me.fill, it.deep, me.deep) }.c // 그림이 준비되는 짧은 동안 깔아 두는 색. 그림의 바탕과 같아서 바뀌는 것이 보이지 않는다
    val ink = if (term.season.night) Color.White else Hue.on
    BoxWithConstraints(Modifier.fillMaxWidth().tap(run = open).semantics(true) {}.heightIn(128.dp).clip(RoundedCornerShape(26.dp)).background(blank)) {
        Film(Modifier.matchParentSize()) { tall -> stage?.copy(H = tall)?.banner(this, t) }
        Column(Modifier.heightIn(128.dp).padding(start = maxWidth * 0.41f + 6.dp, end = 12.dp, top = 12.dp, bottom = 12.dp), Arrangement.spacedBy(3.dp, Alignment.CenterVertically)) {
            Txt(if (news) "${term.season.label} 리포트가\n나왔어요" else term.season.label, type(if (news) 21 else 25, Suite.HEAVY, -0.05, 1, color = ink))
            if (!news) Txt(term.months, type(13.5, Suite.BOLD, -0.03, digits = true, color = ink))
            Txt("메시지 ${Paint.num(all)}개" + if (photos > 0) ", 사진 ${photos}장" else "", type(13.5, Suite.BOLD, -0.03, digits = true, color = ink), Modifier.padding(top = if (news) 3.dp else 0.dp))
        }
    }
}

/** 지난 리포트. 내 프로필에서 연다 */
@Composable
fun PastView(back: () -> Unit, report: (Term) -> Unit) {
    val store = LocalStore.current
    val terms = remember(store.messages) { store.pastTerms }
    val now = remember { now() }
    PageFrame("지난 리포트", back) {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            terms.forEachIndexed { i, t ->
                if (i == 0 || terms[i - 1].year != t.year) Txt("${t.year}년", type(20, Suite.EXTRABOLD, -0.045, digits = true), Modifier.padding(start = 2.dp, end = 2.dp, top = 8.dp))
                SeasonCard(t, still = i > 0) { report(t) } // 맨 위의 것만 움직인다
            }
            Txt((if (terms.isEmpty()) "아직 끝난 계절이 없어요. " else "") + "이번 ${Term.at(now).season.label} 리포트는 ${Say.short(Term.at(now, -1).from)}에 나와요.", type(14.5, color = Hue.sub), Modifier.padding(start = 2.dp, end = 2.dp, top = 10.dp))
        }
    }
}

/** 넘겨 보는 동안의 시각과 자리 */
private class Reel(private val calm: Boolean) {
    var slides by mutableStateOf(emptyList<Slide>()); private set
    var i by mutableIntStateOf(0); private set
    var t by mutableDoubleStateOf(0.0); private set
    var wipe by mutableDoubleStateOf(1.0); private set
    var way = 1.0; private set
    var before: Pair<Int, Double>? = null; private set
    /** 퀴즈의 답을 기다리는 중인지. memos 는 화면이 지켜보지 않으므로 따로 적어 둔다 */
    var waiting by mutableStateOf(false); private set
    var memos = emptyList<Slide.Memo>(); private set

    val slide: Slide? get() = slides.getOrNull(i)
    private fun look() { waiting = slide?.question != null && memos[i].pick == null }
    /** 지금 장이 얼마나 지났는지 */
    val part: Double
        get() {
            val s = slide
            if (s == null || s.ms <= 0) return 1.0
            if (s.question != null) return if (memos[i].pick == null) min(0.4, t / 9e3) else min(1.0, 0.4 + 0.6 * (t - memos[i].at) / s.ms)
            return min(1.0, t / s.ms)
        }
    private val first get() = if (calm) 2e4 else 0.0
    fun start(s: List<Slide>) { slides = s; memos = s.map { Slide.Memo() }; i = 0; t = first; wipe = 1.0; look() }
    /** 사진을 바꾸고 돌아왔을 때. 보던 장에 그대로 머문다 */
    fun swap(s: List<Slide>) {
        val id = slide?.id; val kept = slides.zip(memos).associate { (a, m) -> a.id to Slide.Memo().also { it.pick = m.pick; it.at = m.at } }
        i = 0; memos = s.map { kept[it.id] ?: Slide.Memo() }; slides = s; i = s.indexOfFirst { it.id == id }.coerceAtLeast(0); before = null; wipe = 1.0; look()
    }
    fun go(n: Int) {
        if (n !in slides.indices) return
        before = i to t; way = if (n < i) -1.0 else 1.0; i = n; t = first; wipe = if (calm) 1.0 else 0.0
        if (slides[n].question != null) memos[n].pick = null
        look()
    }
    fun pick(mine: Boolean) {
        if (!waiting) return
        memos[i].at = if (calm) t - 2e4 else t; memos[i].pick = mine; t += 0.001; look() // 멈춘 화면도 다시 그리게 한다
    }
    fun step(ms: Double) {
        if (calm || slides.isEmpty()) return
        val dt = min(60.0, ms); t += dt; if (wipe < 1) wipe = min(1.0, wipe + dt / 900)
        if (part >= 1 && slides[i].ms > 0) go(i + 1)
    }
}

/** 계절 리포트: 연말 결산처럼 한 장씩 넘겨 본다 */
@Composable
fun ReportView(term: Term, close: () -> Unit) {
    val store = LocalStore.current
    val context = LocalContext.current
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    val calm = LocalCalm.current
    val reel = remember { Reel(calm) }
    var report by remember { mutableStateOf<Report?>(null) }
    var held by remember { mutableStateOf(false) }
    var away by remember { mutableStateOf(false) }
    var studio by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    BackHandler(onBack = close)
    LifecycleResumeEffect(Unit) { away = false; onPauseOrDispose { away = true } } // 공유 화면이 떠 있는 동안에도 멈춘다
    val light = reel.slide?.light ?: term.season.night
    val ink = if (light) Color.White else Hue.on
    Bars(!light && !studio)
    LaunchedEffect(report == null, held, away, studio) { if (!calm && report != null && !held && !away && !studio) { var last = withFrameNanos { it }; while (true) withFrameNanos { reel.step((it - last) / 1e6); last = it } } }

    Box(Modifier.fillMaxSize().background(Hue.on).wall(), Alignment.Center) {
        BoxWithConstraints(Modifier.fillMaxHeight().widthIn(max = 640.dp)) {
            val wide = min(maxWidth.value, maxHeight.value / 1.62f).dp // 접었다 펴는 휴대폰처럼 넓은 화면에서도 세로로 긴 그림을 지킨다
            val bars = WindowInsets.systemBars.union(WindowInsets.displayCutout).asPaddingValues() // 공유 화면에서 키보드가 올라와도 장면을 다시 짜지 않는다
            val up = bars.calculateTopPadding(); val low = bars.calculateBottomPadding()
            val k = Paint.W / wide.value
            suspend fun made(): Report {
                val r = Report.make(term, store); val tall = (maxHeight.value * k).roundToInt().toDouble()
                return Report(r.recap, r.stage.copy(H = tall, top = (up.value + 61) * k, bottom = tall - (low.value + 68) * k), r.pics)
            }
            LaunchedEffect(k, maxHeight, up, low) { val r = made(); val old = report; report = r; Slides.all(r.recap, r.stage).let { if (old == null) reel.start(it) else reel.swap(it) } }

            Box(Modifier.align(Alignment.Center).size(wide, maxHeight).clip(RoundedCornerShape(0.dp)).mute(studio)) {
                val say = reel.slide?.let { if (reel.waiting) it.question!! else it.say } ?: "리포트를 만드는 중"
                Film(Modifier.fillMaxSize().clearAndSetSemantics { contentDescription = say; liveRegion = LiveRegionMode.Polite }.testTag("film")) {
                    val stage = report?.stage; val slides = reel.slides; val i = reel.i; val t = reel.t; val before = reel.before
                    if (stage != null && i in slides.indices) {
                        val now = { slides[i].draw(this, t, stage, reel.memos[i]) }
                        if (reel.wipe < 1 && before != null && before.first in slides.indices) stage.cross(this, reel.wipe, reel.way, { slides[before.first].draw(this, before.second, stage, reel.memos[before.first]) }, now) else now()
                    }
                }
                Row(Modifier.fillMaxSize()) {
                    Turn("이전 장면", Modifier.weight(0.32f), { held = it }, close) { reel.go(reel.i - 1) }
                    Turn("다음 장면", Modifier.weight(0.68f), { held = it }, close) { reel.go(reel.i + 1) }
                }
                if (reel.waiting) report?.stage?.let { s ->
                    Column(Modifier.fillMaxSize().padding(top = up + 61.dp)) {
                        for ((p, w) in listOf(s.left to 0.47f, s.right to 0.53f)) Box(Modifier.weight(w).fillMaxWidth().tap(sink = false) { Haptic.send(view); reel.pick(p.mine) }.semantics { contentDescription = "${p.name}일 것 같아요" })
                    }
                }
                Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = up + 6.dp).clearAndSetSemantics {}, Arrangement.spacedBy(4.dp)) {
                    reel.slides.indices.forEach { n -> Box(Modifier.weight(1f).height(3.dp).drawBehind {
                        val p = if (n < reel.i) 1.0 else if (n > reel.i) 0.0 else reel.part; val y = size.height / 2
                        drawLine(ink.copy(alpha = 0.22f), Offset(y, y), Offset(size.width - y, y), size.height, StrokeCap.Round)
                        if (p > 0) drawLine(ink, Offset(y, y), Offset(y + (size.width - 2 * y) * p.toFloat(), y), size.height, StrokeCap.Round)
                    }) }
                }
                Box(Modifier.align(Alignment.TopEnd).padding(top = up + 14.dp, end = 8.dp).size(48.dp).tap(run = close).semantics { contentDescription = "닫기" }, Alignment.Center) { Icon(Icons.close, 22, color = ink) }

                val s = reel.slide
                Box(Modifier.align(Alignment.BottomStart).padding(start = 16.dp, end = 16.dp, bottom = low + 8.dp)) {
                    val over = s?.id == "pile" // 쌓인 말 위에 놓이므로 바탕을 채운다
                    @Composable fun Pill(name: String, icon: ImageVector, run: () -> Unit) = Row(Modifier.tap(!busy, run = run).heightIn(44.dp).background(if (over) Color.White else ink.copy(alpha = 0.12f), CircleShape).padding(horizontal = 16.dp), Arrangement.spacedBy(7.dp), Alignment.CenterVertically) { val c = if (over) Hue.on else ink; Icon(icon, 18, color = c); Txt(name, type(15, Suite.BOLD, color = c), lines = 1) }
                    if (s?.id == "end") {
                        val night = term.season.night
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            WideButton("사진 고르고 공유", Modifier.weight(1f), if (night) Color.White else Hue.on, if (night) Hue.on else Color.White) { studio = true }
                            WideButton("처음부터 다시", Modifier.weight(1f), if (night) Color.White.copy(alpha = 0.16f) else Color.White, if (night) Color.White else Hue.on) { reel.go(0) }
                        }
                    } else if (s != null && s.share && !reel.waiting) Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Pill("이 장면 공유", Icons.share) { busy = true; held = true; scope.launch { report?.picture(context, s.id, store.pair.you.name)?.let { send(context, it) }; busy = false; held = false } }
                        if (s.id == "photo") Pill("사진 바꾸기", Icons.photo) { studio = true }
                    }
                }
            }
            if (studio) StudioView(term) { studio = false; scope.launch { val r = made(); report = r; reel.swap(Slides.all(r.recap, r.stage)) } }
        }
    }
}
/** 짧게 누르면 넘기고, 꾹 누르고 있으면 멈추고, 아래로 끌면 닫는다 */
@Composable
private fun Turn(name: String, modifier: Modifier, hold: (Boolean) -> Unit, close: () -> Unit, go: () -> Unit) = Box(
    modifier.fillMaxHeight().pointerInput(Unit) {
        awaitEachGesture {
            val down = awaitFirstDown(); hold(true)
            try {
                var last = down
                do { val e = awaitPointerEvent(); last = e.changes.firstOrNull { it.id == down.id } ?: break } while (!last.changedToUp())
                if (last.position.y - down.position.y > 90.dp.toPx()) close() else if (last.uptimeMillis - down.uptimeMillis < 280) go()
            } finally { hold(false) }
        }
    }.semantics { contentDescription = name; role = Role.Button; onClick { go(); true } },
)
/** 만든 그림을 다른 앱으로 보낸다 */
suspend fun send(context: Context, b: Bitmap) = share(context, kept(context, b), "image/png")
suspend fun kept(context: Context, b: Bitmap): File = withContext(Dispatchers.IO) { File(context.cacheDir, "made.png").also { f -> f.outputStream().use { b.compress(Bitmap.CompressFormat.PNG, 100, it) } } }
