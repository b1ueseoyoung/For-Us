package com.b1ueseoyoung.forus

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.b1ueseoyoung.forus.core.Course
import com.b1ueseoyoung.forus.core.Play
import com.b1ueseoyoung.forus.core.cut
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.letters
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlinx.coroutines.delay

val Play.Way.label: String get() = when (this) { Play.Way.WHEEL -> "룰렛"; Play.Way.LADDER -> "사다리타기"; Play.Way.COURSE -> "데이트 코스" }

/** 대화에 놓이는 놀이 한 판. 처음 볼 때 한 번 돌아가고, 그 뒤로는 결과가 그대로 보인다 */
@Composable
fun PlayCard(m: Message, play: Play, modifier: Modifier = Modifier) {
    val store = LocalStore.current
    val covered = LocalCovered.current
    val calm = LocalCalm.current
    val view = LocalView.current
    val still = remember { m.played || play.way == Play.Way.COURSE } // 코스는 돌아가는 것이 없다
    val ran = remember { Animatable(if (still) 1f else 0f) }
    var landed by remember { mutableStateOf(still) }
    LaunchedEffect(covered) {
        if (play.way == Play.Way.COURSE && !m.played) store.finish(m)
        if (covered || landed) return@LaunchedEffect
        delay(400) // 자리를 잡은 뒤에 돈다
        val turn = if (play.way == Play.Way.LADDER) tween<Float>(2800, easing = CubicBezierEasing(0.35f, 0f, 0.45f, 1f)) else tween(3600, easing = CubicBezierEasing(0.12f, 0.62f, 0.12f, 1f))
        if (calm) ran.snapTo(1f) else ran.animateTo(1f, turn)
        Haptic.lift(view); landed = true; store.finish(m)
    }
    Column(modifier.widthIn(max = if (play.way == Play.Way.LADDER && play.items.size > 4) 330.dp else 272.dp).background(Hue.field, RoundedCornerShape(24.dp)).padding(start = 16.dp, end = 16.dp, top = 13.dp, bottom = 17.dp), Arrangement.spacedBy(14.dp), Alignment.CenterHorizontally) {
        val small = type(13.5, Suite.BOLD, digits = true, color = Hue.sub)
        Row(Modifier.fillMaxWidth()) {
            Txt((play.way ?: Play.Way.WHEEL).label, small); Spacer(Modifier.weight(1f))
            play.stops?.firstOrNull()?.at?.let { Txt("${Say.short(it)} ${Say.week1(it.day())}", small) }
        }
        when (play.way) {
            Play.Way.COURSE -> CourseList(play.stops.orEmpty())
            Play.Way.LADDER -> Ladder(m, play, ran, landed)
            else -> Wheel(play, ran, landed)
        }
    }
}

@Composable
private fun Wheel(play: Play, ran: Animatable<Float, *>, landed: Boolean) {
    val tone = LocalTone.current
    val pen = rememberTextMeasurer()
    val fog by animateFloatAsState(if (landed) 0.7f else 0f, forus(), label = "fog")
    val rise by animateFloatAsState(if (landed) 1f else 0f, forus(), label = "rise")
    val field = Hue.field
    val ink = Hue.ink
    val base = type(18, Suite.EXTRABOLD, 0.0)
    Box(Modifier.fillMaxWidth().aspectRatio(1f)) {
        Canvas(Modifier.fillMaxSize()) {
            val n = play.items.size
            val r = size.width / 2
            val one = 360f / n
            // 내 색, 상대 색, 우리 색을 차례로 쓰되 처음과 끝이 같은 색으로 붙지 않게 한다
            fun paint(i: Int) = when (if (i == n - 1 && n % 3 == 1) 1 else i % 3) { 0 -> tone.mine to tone.myInk; 1 -> tone.yours to tone.yourInk; else -> tone.ours to Hue.on }
            withTransform({ rotate(ran.value * (6 - (play.turn ?: 0.0).toFloat()) * 360, center) }) {
                for (i in 0 until n) {
                    val (fill, on) = paint(i)
                    drawArc(fill, one * i - 90, one, true, style = Fill); drawArc(field, one * i - 90, one, true, style = Stroke(2.dp.toPx()))
                    // 둘레를 따라 적되, 멈췄을 때 아래쪽에 오는 글자는 거꾸로 읽히지 않게 돌려 적는다
                    val low = cos((one * (i + 0.5) / 360 - (play.turn ?: 0.0)) * 2 * PI) < -0.01
                    val room = 1.4f * r * sin(PI / n).toFloat() * 0.84f
                    val most = max(2, (room / 10.dp.toPx()).toInt())
                    val x = play.items[i]
                    val t = pen.measure(if (x.letters > most) x.cut(most - 1) + "…" else x, base.copy(fontSize = 18.dp.toSp(), color = on), softWrap = false, maxLines = 1)
                    val k = min(1f, room / max(1, t.size.width))
                    withTransform({ rotate(one * (i + 0.5f), center); translate(center.x, center.y - r * 0.7f); scale(k, k, Offset.Zero); if (low) rotate(180f, Offset.Zero) }) { drawText(t, topLeft = Offset(-t.size.width / 2f, -t.size.height / 2f)) }
                }
                if (fog > 0) for (i in 0 until n) if (i != play.pick) drawArc(field, one * i - 90, one, true, alpha = fog)
            }
            drawCircle(field, 17.dp.toPx())
            drawPath(Path().apply { val w = 11.dp.toPx(); val top = -9.dp.toPx(); moveTo(center.x, top + 19.dp.toPx()); lineTo(center.x - w, top); lineTo(center.x + w, top); close() }, ink)
        }
    }
    Txt(play.items[play.pick], type(25, Suite.HEAVY, -0.05, align = TextAlign.Center), Modifier.scale(0.7f + 0.3f * rise).alpha(rise.coerceIn(0f, 1f)))
}

@Composable
private fun Ladder(m: Message, play: Play, ran: Animatable<Float, *>, landed: Boolean) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val owners = play.owners.orEmpty()
    val ends = owners.indices.map { play.path(it).last() }
    val rail = Hue.sub.copy(alpha = 0.32f)
    val n = play.items.size
    val rise by animateFloatAsState(if (landed) 1f else 0f, forus(), label = "rise")
    /** starter 는 사다리를 시작한 사람이다 */
    @Composable fun Face(starter: Boolean, size: Int) { val me = starter == m.mine; Avatar(if (me) store.pair.me.name else store.partner, if (me) tone.mine else tone.yours, size, if (me) tone.myInk else tone.yourInk) }

    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) {
        Row { owners.forEach { Box(Modifier.weight(1f), Alignment.Center) { Face(it, 30) } } }
        Canvas(Modifier.fillMaxWidth().height(172.dp)) {
            val rungs = play.rungs.orEmpty()
            fun x(lane: Int) = size.width * (lane + 0.5f) / n
            fun y(row: Int) = size.height * (row + 1) / (rungs.size + 1)
            val thin = 2.5.dp.toPx()
            for (i in 0 until n) drawLine(rail, Offset(x(i), 0f), Offset(x(i), size.height), thin, StrokeCap.Round)
            rungs.forEachIndexed { j, g -> drawLine(rail, Offset(x(g), y(j)), Offset(x(g + 1), y(j)), thin, StrokeCap.Round) }
            if (ran.value > 0) owners.forEachIndexed { lane, o ->
                val way = play.path(lane)
                val p = Path().apply {
                    moveTo(x(lane), 0f)
                    for (j in 1 until way.size) if (way[j] != way[j - 1]) { val h = y(j - 1) + (if (way[j] > way[j - 1]) -2.5f else 2.5f).dp.toPx(); lineTo(x(way[j - 1]), h); lineTo(x(way[j]), h) } // 두 사람이 엇갈려 지나가므로 조금 비켜 그린다
                    lineTo(x(way.lastOrNull() ?: lane), size.height)
                }
                val part = if (ran.value >= 1f) p else Path().also { out -> PathMeasure().run { setPath(p, false); getSegment(0f, length * ran.value, out, true) } }
                drawPath(part, tone.line(o == m.mine), style = Stroke(5.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round))
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            play.items.forEachIndexed { i, x ->
                val mine = ends.indexOf(i).let { if (it < 0) true else owners[it] == m.mine }
                Box(Modifier.weight(1f).background(if (landed) tone.bubble(mine) else Hue.canvas, RoundedCornerShape(11.dp)).padding(horizontal = 3.dp, vertical = 6.dp), Alignment.Center) {
                    Txt(x, type(13.5, Suite.BOLD, color = if (landed) tone.ink(mine) else Hue.ink, align = TextAlign.Center), lines = if (x.length > 5 || ' ' in x) 2 else 1, least = 0.7f)
                }
            }
        }
    }
    Column(Modifier.fillMaxWidth().alpha(rise.coerceIn(0f, 1f)), Arrangement.spacedBy(8.dp)) {
        listOf(m.mine, !m.mine).forEach { Row(horizontalArrangement = Arrangement.spacedBy(9.dp), verticalAlignment = Alignment.CenterVertically) { Face(it, 26); Txt(play.share(it).joinToString(", "), type(17, Suite.EXTRABOLD, -0.04)) } }
    }
}

/** 가는 순서와 시각. up 이 있으면 순서를 바꿀 수 있다 */
@Composable
fun CourseList(stops: List<Course.Stop>, up: ((Int) -> Unit)? = null) {
    val tone = LocalTone.current
    Column(Modifier.fillMaxWidth()) {
        stops.forEachIndexed { i, s ->
            key(s.name) {
                val next = stops.getOrNull(i + 1)
                Row(Modifier.fillMaxWidth().drawBehind {
                    val r = 6.5.dp.toPx(); val top = 2.dp.toPx() // 점과, 다음 곳까지 잇는 줄
                    drawCircle(tone.ours, r, Offset(r, top + r))
                    if (next != null) { val w = 3.dp.toPx(); val y = top + 2 * r + 4.dp.toPx(); drawRoundRect(tone.ours, Offset(r - w / 2, y), Size(w, (size.height - y).coerceAtLeast(0f)), CornerRadius(w), alpha = 0.45f) }
                }.padding(start = 25.dp), Arrangement.spacedBy(8.dp)) {
                    Column(Modifier.weight(1f).padding(bottom = if (next == null) 0.dp else 18.dp).semantics(true) {}, Arrangement.spacedBy(2.dp)) {
                        Txt(Say.clock(s.at), type(13, Suite.BOLD, digits = true, color = Hue.sub))
                        Txt(s.name, type(17.5, Suite.EXTRABOLD, -0.04))
                        s.tip?.let { Txt(it, type(14, color = Hue.sub)) }
                        next?.move?.let { Txt("${if (next.walk == true) "걸어서" else "차나 지하철로"} ${it}분쯤", type(13, Suite.SEMIBOLD, digits = true, color = tone.oursDeep), Modifier.padding(top = 9.dp)) }
                    }
                    if (up != null && i > 0) Box(Modifier.size(38.dp).tap { up(i) }.background(Hue.canvas, CircleShape).semantics { contentDescription = "${s.name} 앞으로 옮기기" }, Alignment.Center) { Icon(Icons.up, 18) }
                }
            }
        }
    }
}
