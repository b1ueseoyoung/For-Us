package com.b1ueseoyoung.forus

import android.app.Activity
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.snapping.rememberSnapFlingBehavior
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Velocity
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowCompat
import com.b1ueseoyoung.forus.core.cut
import java.time.LocalDate
import java.time.LocalTime
import java.time.YearMonth
import kotlin.math.roundToInt
import kotlinx.coroutines.flow.drop

/** 옆에서 밀려 들어온 화면의 틀. fill 은 제목 줄과 그 위의 색 */
@Composable
fun PageFrame(title: String, back: () -> Unit, fill: Color = Hue.canvas, ink: Color = Hue.ink, side: (@Composable () -> Unit)? = null, body: @Composable ColumnScope.() -> Unit) {
    val edge = WindowInsets.systemBars.union(WindowInsets.displayCutout)
    Column(Modifier.fillMaxSize().background(Hue.canvas).imePadding()) {
        Box(Modifier.fillMaxWidth().background(fill).windowInsetsPadding(edge.only(WindowInsetsSides.Top + WindowInsetsSides.Horizontal)).height(52.dp).padding(horizontal = 6.dp)) {
            Box(Modifier.size(48.dp).tap(run = back).semantics { contentDescription = "뒤로" }.align(Alignment.CenterStart), Alignment.Center) { Icon(Icons.back, 24, color = ink) }
            if (title.isNotEmpty()) Txt(title, type(18, Suite.EXTRABOLD, -0.04, color = ink), Modifier.align(Alignment.Center).semantics { heading() }, lines = 1)
            if (side != null) Box(Modifier.align(Alignment.CenterEnd)) { side() }
        }
        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).windowInsetsPadding(edge.only(WindowInsetsSides.Bottom + WindowInsetsSides.Horizontal)).padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 56.dp), content = body)
    }
}
/** 이 화면이 보이는 동안 시계와 배터리의 색을 바꾼다. dark 면 어두운 글자다 */
@Composable
fun Bars(dark: Boolean) {
    val window = (LocalContext.current as? Activity)?.window ?: return
    val view = LocalView.current
    DisposableEffect(dark) {
        val bars = WindowCompat.getInsetsController(window, view)
        val old = bars.isAppearanceLightStatusBars
        bars.isAppearanceLightStatusBars = dark
        onDispose { bars.isAppearanceLightStatusBars = old }
    }
}
/** 아래에서 올라온 판의 안쪽. 길면 스크롤된다 */
@Composable
fun SheetBody(body: @Composable ColumnScope.() -> Unit) = Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 28.dp, bottom = 14.dp), content = body)

/** 회색 판 하나에 모아 둔 줄들 */
@Composable
fun Panel(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) = Column(modifier.fillMaxWidth().clip(RoundedCornerShape(24.dp)).background(Hue.field), content = content)
@Composable fun Rule() = Box(Modifier.fillMaxWidth().height(1.dp).background(Hue.hairline))

@Composable
fun Line(title: String, modifier: Modifier = Modifier, note: String? = null, control: @Composable () -> Unit = {}) = Row(
    modifier.fillMaxWidth().heightIn(56.dp).padding(horizontal = 17.dp, vertical = 8.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically,
) {
    Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(title, type(16, Suite.SEMIBOLD)); if (note != null) Txt(note, type(13, digits = true, color = Hue.sub)) }
    control()
}
/** 줄 오른쪽의 값. more 면 다음 화면이 있다 */
@Composable
fun Value(text: String, more: Boolean = false) = Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
    if (text.isNotEmpty()) Txt(text, type(16, digits = true, color = Hue.sub, align = TextAlign.End))
    if (more) Icon(Icons.next, 16, color = Hue.sub)
}
/** 줄 오른쪽에 바로 적는 칸 */
@Composable
fun LineField(title: String, hint: String, most: Int, text: String, change: (String) -> Unit, note: String? = null) = Row(
    Modifier.fillMaxWidth().heightIn(56.dp).padding(horizontal = 17.dp, vertical = 8.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically,
) {
    Column(Modifier.widthIn(max = 190.dp), Arrangement.spacedBy(2.dp)) { Txt(title, type(16, Suite.SEMIBOLD)); if (note != null) Txt(note, type(13, color = Hue.sub)) }
    val style = type(16, align = TextAlign.End)
    androidx.compose.foundation.text.BasicTextField(
        text, { change(it.replace('\n', ' ').cut(most)) }, Modifier.weight(1f).semantics { contentDescription = title }, textStyle = style, singleLine = true, cursorBrush = androidx.compose.ui.graphics.SolidColor(Hue.ink),
        keyboardOptions = androidx.compose.foundation.text.KeyboardOptions(imeAction = androidx.compose.ui.text.input.ImeAction.Done),
    ) { inner -> Box(Modifier.heightIn(40.dp), Alignment.CenterEnd) { if (text.isEmpty()) Txt(hint, style.copy(color = Hue.sub), Modifier.fillMaxWidth().clearAndSetSemantics {}, lines = 1); inner() } }
}
@Composable fun Heading(text: String) = Txt(text, type(20, Suite.EXTRABOLD, -0.045), Modifier.padding(start = 2.dp, end = 2.dp, top = 30.dp, bottom = 12.dp).semantics { heading() })

/** 줄 전체를 눌러 켜고 끈다 */
@Composable
fun Toggle(title: String, on: Boolean, note: String? = null, enabled: Boolean = true, flip: (Boolean) -> Unit) {
    val tone = LocalTone.current
    val x by animateFloatAsState(if (on) 1f else 0f, forus(), label = "knob")
    val track by animateColorAsState(if (on) tone.oursDeep else Hue.sub.copy(alpha = 0.32f), ease(180), label = "track")
    Line(title, Modifier.toggleable(on, remember { MutableInteractionSource() }, null, enabled, Role.Switch, flip), note) {
        Canvas(Modifier.size(50.dp, 30.dp)) {
            drawLine(track, Offset(size.height / 2, size.height / 2), Offset(size.width - size.height / 2, size.height / 2), size.height, StrokeCap.Round)
            drawCircle(Color.White, 12.dp.toPx(), Offset(size.height / 2 + (size.width - size.height) * x, size.height / 2))
        }
    }
}

/** 눈금에 걸리는 막대 */
@Composable
fun Steps(at: Int, count: Int, label: String, value: String, modifier: Modifier = Modifier, pick: (Int) -> Unit) {
    val tone = LocalTone.current
    val view = LocalView.current
    val now by rememberUpdatedState(at)
    val x by animateFloatAsState(at.toFloat(), forus(), label = "step")
    val rail = Hue.sub.copy(alpha = 0.32f)
    val knob = if (LocalPalette.current.dark) Color.White else Hue.canvas
    fun set(to: Int) { if (to != now) { Haptic.tick(view); pick(to) } }
    Canvas(
        modifier.height(44.dp)
            .pointerInput(count) { detectTapGestures { set(((it.x - 14 * density) / (size.width - 28 * density) * (count - 1)).roundToInt().coerceIn(0, count - 1)) } }
            .pointerInput(count) { detectHorizontalDragGestures { c, _ -> c.consume(); set(((c.position.x - 14 * density) / (size.width - 28 * density) * (count - 1)).roundToInt().coerceIn(0, count - 1)) } }
            .clearAndSetSemantics { contentDescription = label; stateDescription = value; progressBarRangeInfo = ProgressBarRangeInfo(at.toFloat(), 0f..(count - 1).toFloat(), count - 2); setProgress { set(it.roundToInt().coerceIn(0, count - 1)); true } },
    ) {
        val r = 14.dp.toPx()
        val y = size.height / 2
        fun spot(i: Float) = Offset(r + (size.width - 2 * r) * i / (count - 1), y)
        drawLine(rail, spot(0f), spot(count - 1f), 5.dp.toPx(), StrokeCap.Round)
        drawLine(tone.oursDeep, spot(0f), spot(x), 5.dp.toPx(), StrokeCap.Round)
        for (i in 0 until count) drawCircle(if (i <= x) tone.oursDeep else rail.copy(alpha = 0.6f), 3.5.dp.toPx(), spot(i.toFloat()))
        drawCircle(tone.oursDeep, r, spot(x)); drawCircle(knob, r - 3.dp.toPx(), spot(x))
    }
}

// MARK: 날짜와 시간

private val holding = object : NestedScrollConnection { // 끝까지 돌렸을 때 판이 함께 끌려 내려가지 않게 한다
    override fun onPostScroll(consumed: Offset, available: Offset, source: NestedScrollSource) = available
    override suspend fun onPostFling(consumed: Velocity, available: Velocity) = available
}
/** 위아래로 돌려 고르는 줄 */
@Composable
private fun Drum(words: List<String>, at: Int, label: String, modifier: Modifier, pick: (Int) -> Unit) {
    val state = rememberLazyListState(at)
    val view = LocalView.current
    val put by rememberUpdatedState(pick)
    val mid by remember { derivedStateOf { state.firstVisibleItemIndex + if (state.firstVisibleItemScrollOffset > (state.layoutInfo.visibleItemsInfo.firstOrNull()?.size ?: 0) / 2) 1 else 0 } }
    LaunchedEffect(state) { snapshotFlow { mid }.drop(1).collect { if (state.isScrollInProgress) { Haptic.tick(view); put(it) } } }
    LaunchedEffect(at, words.size, state.isScrollInProgress) { if (!state.isScrollInProgress && mid != at) state.animateScrollToItem(at) } // 고를 수 없는 날이면 가까운 날로 되돌아간다
    LazyColumn(
        modifier.height(200.dp).nestedScroll(holding).clearAndSetSemantics {
            contentDescription = label; stateDescription = words.getOrElse(at) { "" }
            progressBarRangeInfo = ProgressBarRangeInfo(at.toFloat(), 0f..(words.size - 1).coerceAtLeast(1).toFloat(), (words.size - 2).coerceAtLeast(0)); setProgress { put(it.roundToInt().coerceIn(words.indices)); true }
        }, state, PaddingValues(vertical = 80.dp), flingBehavior = rememberSnapFlingBehavior(state),
    ) {
        itemsIndexed(words) { i, w -> Box(Modifier.fillMaxWidth().height(40.dp), Alignment.Center) { Txt(w, type(if (i == mid) 19 else 17, if (i == mid) Suite.BOLD else Suite.MEDIUM, digits = true, color = if (i == mid) Hue.ink else Hue.sub.copy(alpha = 0.62f)), lines = 1) } }
    }
}
@Composable
private fun Drums(modifier: Modifier, content: @Composable androidx.compose.foundation.layout.RowScope.() -> Unit) = Box(modifier.fillMaxWidth(), Alignment.Center) {
    Box(Modifier.fillMaxWidth().height(40.dp).background(Hue.sub.copy(alpha = 0.13f), RoundedCornerShape(12.dp)))
    Row(Modifier.widthIn(max = 340.dp), content = content)
}
@Composable
fun DayWheels(day: LocalDate, from: LocalDate, to: LocalDate, modifier: Modifier = Modifier, pick: (LocalDate) -> Unit) {
    fun put(y: Int, m: Int, d: Int) = pick(YearMonth.of(y, m).let { it.atDay(d.coerceAtMost(it.lengthOfMonth())) }.coerceIn(from, to))
    Drums(modifier) {
        Drum(remember(from, to) { (from.year..to.year).map { "${it}년" } }, day.year - from.year, "년", Modifier.weight(1.3f)) { put(from.year + it, day.monthValue, day.dayOfMonth) }
        Drum(remember { (1..12).map { "${it}월" } }, day.monthValue - 1, "월", Modifier.weight(1f)) { put(day.year, it + 1, day.dayOfMonth) }
        Drum(remember(day.lengthOfMonth()) { (1..day.lengthOfMonth()).map { "${it}일" } }, day.dayOfMonth - 1, "일", Modifier.weight(1f)) { put(day.year, day.monthValue, it + 1) }
    }
}
@Composable
fun TimeWheels(time: LocalTime, modifier: Modifier = Modifier, pick: (LocalTime) -> Unit) {
    val odd = remember { time.minute } // 5분에 떨어지지 않는 약속도 그대로 보여 준다
    val minutes = remember { ((0..55 step 5) + odd).distinct().sorted() }
    Drums(modifier) {
        Drum(remember { listOf("오전", "오후") }, time.hour / 12, "오전, 오후", Modifier.weight(1f)) { pick(time.withHour(time.hour % 12 + 12 * it)) }
        Drum(remember { (listOf(12) + (1..11)).map { "${it}시" } }, time.hour % 12, "시", Modifier.weight(1f)) { pick(time.withHour(time.hour / 12 * 12 + it)) }
        Drum(remember { minutes.map { "%02d분".format(it) } }, minutes.indexOf(time.minute).coerceAtLeast(0), "분", Modifier.weight(1f)) { pick(time.withMinute(minutes[it])) }
    }
}
/** 누르면 아래로 고르는 판이 펼쳐지는 날짜 줄과 시간 줄 */
@Composable
fun DayLine(title: String, day: LocalDate, from: LocalDate, to: LocalDate, pick: (LocalDate) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Line(title, Modifier.tap(sink = false) { open = !open }) { Txt(Say.day(day), type(16, if (open) Suite.BOLD else Suite.MEDIUM, digits = true)) }
    AnimatedVisibility(open) { DayWheels(day, from, to, Modifier.padding(start = 12.dp, end = 12.dp, bottom = 10.dp), pick) }
}
@Composable
fun TimeLine(title: String, time: LocalTime, pick: (LocalTime) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Line(title, Modifier.tap(sink = false) { open = !open }) { Txt(Say.clock(time), type(16, if (open) Suite.BOLD else Suite.MEDIUM, digits = true)) }
    AnimatedVisibility(open) { TimeWheels(time, Modifier.padding(start = 12.dp, end = 12.dp, bottom = 10.dp), pick) }
}

/** 날짜 하나를 고르는 판 */
@Composable
fun DayBody(title: String, day: LocalDate, clear: (() -> Unit)? = null, save: (LocalDate) -> Unit) = SheetBody {
    val to = remember { LocalDate.now() }
    var now by remember { mutableStateOf(day.coerceIn(PAST, to)) }
    Txt(title, type(23, Suite.EXTRABOLD, -0.05), Modifier.padding(horizontal = 4.dp))
    DayWheels(now, PAST, to, Modifier.padding(vertical = 10.dp)) { now = it }
    WideButton("저장", fill = Hue.ink, text = Hue.canvas) { save(now) }
    if (clear != null) { Spacer(Modifier.height(8.dp)); WideButton("지우기", run = clear) }
}
val PAST: LocalDate = LocalDate.of(1930, 1, 1)

/** 이용약관과 개인정보 처리방침. legal 에 적힌 글을 그대로 보여 준다 */
@Composable
fun LegalText(file: String) {
    val context = LocalContext.current
    val lines = remember { runCatching { context.assets.open("$file.md").bufferedReader().readLines() }.getOrDefault(emptyList()).filter { it.isNotBlank() } }
    Column(Modifier.fillMaxWidth().padding(horizontal = 4.dp)) {
        lines.forEach { l ->
            when {
                l.startsWith("# ") -> Txt(l.drop(2), type(27, Suite.HEAVY, -0.055), Modifier.padding(bottom = 6.dp))
                l.startsWith("## ") -> Txt(l.drop(3), type(18, Suite.EXTRABOLD, -0.04), Modifier.padding(top = 28.dp, bottom = 8.dp).semantics { heading() })
                l.startsWith("- ") -> Row(Modifier.padding(bottom = 7.dp), Arrangement.spacedBy(8.dp)) { Txt("·", type(15, color = Hue.sub), Modifier.clearAndSetSemantics {}); Txt(l.drop(2), type(15, gap = 4, color = Hue.sub)) }
                else -> Txt(l, type(15, gap = 4, color = Hue.sub), Modifier.padding(bottom = 8.dp))
            }
        }
    }
}
