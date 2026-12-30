package com.b1ueseoyoung.forus

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.onLongClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.unit.toSize
import com.b1ueseoyoung.forus.core.Dates
import com.b1ueseoyoung.forus.core.Play
import com.b1ueseoyoung.forus.core.RelayError
import com.b1ueseoyoung.forus.core.Remember
import com.b1ueseoyoung.forus.core.cut
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.oneLine
import java.time.Duration
import java.time.temporal.ChronoUnit
import java.util.UUID
import kotlin.math.min
import kotlin.math.roundToInt
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** 화면 전체에서 본 자리 */
fun LayoutCoordinates.frame(): Rect = Rect(positionInRoot(), size.toSize())

/** 설정에서 고른 대화 글자 크기를 휴대폰의 글자 크기에 더한다 */
@Composable
fun ChatSize(content: @Composable () -> Unit) {
    val d = LocalDensity.current
    val k = listOf(0.88f, 0.94f, 1f, 1.12f, 1.235f, 1.35f, 1.65f)[(LocalStore.current.prefs.size + 2).coerceIn(0, 6)]
    CompositionLocalProvider(LocalDensity provides remember(d, k) { Density(d.density, min(d.fontScale * k, maxOf(d.fontScale, 2.4f))) }, content = content)
}

/** 말풍선 아래에서 권하는 것 */
sealed interface Nudge {
    data class Keep(val kind: Remember.Kind) : Nudge
    data class Start(val way: Play.Way) : Nudge
    data class Again(val way: Play.Way) : Nudge
    data object Book : Nudge

    val title: String get() = when (this) {
        is Keep -> if (kind == Remember.Kind.PLAN) "약속으로 기억하기" else "메모장에 적기"
        is Start -> when (way) { Play.Way.WHEEL -> "룰렛으로 정하기"; Play.Way.LADDER -> "사다리로 정하기"; Play.Way.COURSE -> "데이트 코스 짜기" }
        is Again -> if (way == Play.Way.WHEEL) "한 번 더 돌리기" else "한 번 더 타기"
        Book -> "두 사람 달력에 넣기"
    }
    val icon get() = when (this) {
        is Keep -> null
        Book -> Icons.calendar
        is Start -> if (way == Play.Way.COURSE) Icons.map else Icons.dice
        is Again -> Icons.dice
    }
}

/** 앞뒤 말에 따라 달라지는 모양 */
data class Look(val newDay: Boolean, val first: Boolean, val last: Boolean, val far: Boolean) {
    companion object {
        fun of(m: Message, older: Message?, newer: Message?): Look {
            val gap = if (older == null) 0 else Duration.between(older.at, m.at).seconds
            val newDay = older == null || older.at.day() != m.at.day()
            return Look(newDay, newDay || older.mine != m.mine || gap >= 300, newer == null || newer.mine != m.mine || newer.at.truncatedTo(ChronoUnit.MINUTES) != m.at.truncatedTo(ChronoUnit.MINUTES), !newDay && gap > 7200)
        }
    }
}

/** 모션이 출발하고 도착할 자리. 화면을 다시 그리게 하지 않으려고 관찰하지 않는 상자에 둔다 */
class Spots { val bubbles = HashMap<UUID, Rect>(); var input = Rect.Zero; var memoryTab = Rect.Zero }

/** 대화 화면이 위(HomeView)에 맡기는 일 */
class ChatActs(
    val send: (String) -> Unit, val landed: (UUID, Rect) -> Unit, val lift: (Message) -> Unit,
    val nudge: (Nudge, Message) -> Unit, val enlarge: (Message) -> Unit, val decide: (Play.Way) -> Unit,
)

@Composable
fun ColumnScope.ChatView(draft: String, write: (String) -> Unit, jump: UUID?, jumped: () -> Unit, spots: Spots, hidden: UUID?, flying: UUID?, shining: UUID?, working: UUID?, acts: ChatActs) {
    val store = LocalStore.current
    val covered = LocalCovered.current
    val newest = store.messages.firstOrNull()?.id
    LaunchedEffect(newest, covered, store.shut) { if (!covered) store.see() }
    Box(Modifier.weight(1f).fillMaxWidth()) {
        if (store.messages.isEmpty()) Column(Modifier.fillMaxSize(), Arrangement.spacedBy(6.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
            Rings(Modifier.padding(bottom = 18.dp).width(168.dp))
            Txt("${Remember.josa(store.partner, "과", "와")} 연결됐어요", type(22, Suite.EXTRABOLD, -0.04))
            Txt("첫 메시지를 보내 볼까요?", type(15.5, color = Hue.sub))
        } else Talk(jump, jumped, spots, hidden, flying, shining, working, acts)
    }
    if (store.pair.ended) Ended() else Dock(draft, write, spots, acts)
}

/** 목록을 거꾸로 둔다. 새 말은 언제나 0 자리에 들어온다 */
@Composable
private fun Talk(jump: UUID?, jumped: () -> Unit, spots: Spots, hidden: UUID?, flying: UUID?, shining: UUID?, working: UUID?, acts: ChatActs) {
    val store = LocalStore.current
    val calm = LocalCalm.current
    val all = store.messages
    val memories = store.memories
    val nudges = remember(all, memories, store.pair.ended) { nudges(store, all) }
    val kept = remember(memories) { memories.mapNotNullTo(HashSet()) { it.from } }
    val lastMine = remember(all) { all.firstOrNull { it.mine }?.id }
    val state = rememberLazyListState()
    val tip = remember { arrayOf(all.firstOrNull()?.id) }
    var found by remember { mutableStateOf<UUID?>(null) }
    SideEffect { // 맨 아래를 보고 있었거나 내가 보냈으면 새 말을 따라간다. 지난 말을 보고 있을 때는 그대로 둔다
        val m = all.firstOrNull()
        if (m != null && m.id != tip[0]) { tip[0] = m.id; if (m.mine || state.firstVisibleItemIndex == 0) state.requestScrollToItem(0) }
    }
    LaunchedEffect(jump) {
        val id = jump ?: return@LaunchedEffect
        delay(120) // 목록이 그려진 뒤에 옮긴다
        val i = store.messages.indexOfFirst { it.id == id }
        if (i >= 0) {
            state.scrollToItem(i, -state.layoutInfo.viewportSize.height * 2 / 5)
            delay(120); found = id; delay(260); found = null
        }
        jumped()
    }
    LazyColumn(Modifier.fillMaxSize().testTag("talk"), state, PaddingValues(start = 16.dp, end = 16.dp, top = 24.dp, bottom = 10.dp), reverseLayout = true) {
        itemsIndexed(all, { _, m -> m.id }, { _, m -> if (m.isPhoto) 1 else if (m.game != null) 2 else 0 }) { i, m ->
            val k by animateFloatAsState(if (found == m.id) 1.05f else 1f, if (found == m.id) ease(180) else forus(), label = "found")
            MessageRow(m, Look.of(m, all.getOrNull(i + 1), all.getOrNull(i - 1)), m.id in kept, nudges[m.id], m.id == lastMine, m.id == hidden, m.id == flying, m.id == shining, m.id == working, spots, acts,
                Modifier.animateItem(null, if (calm) null else forus(), null).graphicsLayer { scaleX = k; scaleY = k })
            if (i == all.lastIndex && store.hasOlder) LaunchedEffect(all.size) { store.older() }
        }
    }
}

/** 제안은 가장 최근 것 하나만 보여 준다. 나머지는 꾹 눌러서 기억한다 */
private fun nudges(store: Store, all: List<Message>): Map<UUID, Nudge> {
    val found = HashMap<UUID, Nudge>()
    if (store.pair.ended) return found
    all.take(3).firstOrNull { it.game != null }?.let { last -> val w = last.play?.way; if (last.played && w != null && w != Play.Way.COURSE) found[last.id] = Nudge.Again(w) } // 방금 한 놀이는 한 번 더 할 수 있다
    all.take(12).firstOrNull { it.play?.way == Play.Way.COURSE }?.let { c -> val end = c.play?.stops?.lastOrNull()?.at; if (store.memory(c) == null && end != null && end > now()) found[c.id] = Nudge.Book }
    for ((i, m) in all.take(12).withIndex()) {
        val text = m.text ?: continue
        if (m.game != null) continue
        val w = Play.asks(text)
        if (w != null) { // "내일 뭐 먹지?" 는 약속이 아니라 아직 정하지 못한 말이다
            if (i < 6 && all.take(i).none { it.game != null }) { found[m.id] = Nudge.Start(w); break }
            continue
        }
        val k = Remember.detect(text, m.at) ?: continue
        if (store.memory(m) == null && (!m.mine || k == Remember.Kind.PLAN)) { found[m.id] = Nudge.Keep(k); break }
    }
    return found
}

/** 상대가 연결을 끊은 뒤. 지난 대화는 볼 수 있다 */
@Composable
private fun Ended() {
    val store = LocalStore.current
    val scope = rememberCoroutineScope()
    var restart by remember { mutableStateOf(false) }
    Column(Modifier.padding(horizontal = 16.dp, vertical = 12.dp), Arrangement.spacedBy(12.dp)) {
        Txt("${store.partner}님이 연결을 끊었어요. 지금까지의 대화는 이 휴대폰에 그대로 있어요.", type(15, gap = 4, color = Hue.sub))
        WideButton("새로 연결하기") { restart = true }
    }
    if (restart) Ask("새로 연결할까요?", "지금 대화와 사진, 기억함이 이 휴대폰에서 지워지고 되돌릴 수 없어요.", "지우고 연결하기", danger = true, close = { restart = false }) {
        scope.launch { try { store.unlink() } catch (_: RelayError) {} }
    }
}

@Composable
private fun Dock(draft: String, write: (String) -> Unit, spots: Spots, acts: ChatActs) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val context = LocalContext.current
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    var loading by remember { mutableStateOf(false) }
    var bad by remember { mutableStateOf(false) }
    val pick = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri != null) scope.launch { // 원본이 클라우드에만 있으면 몇 초씩 걸린다. 그동안 사진 단추가 돈다
            loading = true
            try { val small = Shrink.photo(context, uri); if (small == null) bad = true else { Haptic.send(view); store.send(small.data, small.ratio) } } finally { loading = false }
        }
    }
    val blank = draft.isBlank()
    val hint = "${store.partner}에게"
    Row(Modifier.padding(horizontal = 16.dp, vertical = 8.dp).fillMaxWidth().heightIn(52.dp).background(Hue.field, RoundedCornerShape(19.dp)).padding(6.dp), verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(40.dp).tap(!loading) { pick.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }.semantics { contentDescription = if (loading) "사진 불러오는 중" else "사진 보내기" }, Alignment.Center) { if (loading) Busy() else Icon(Icons.photo, 24) }
        if (blank) Box(Modifier.size(width = 36.dp, height = 40.dp).tap { acts.decide(Play.Way.WHEEL) }.semantics { contentDescription = "같이 정하기" }, Alignment.Center) { Icon(Icons.dice, 24) }
        // 줄이 길어지면 다섯 줄까지 자란다. 엔터는 줄을 바꾸고, 보내기는 단추로 한다. 글자 수는 봉투 하나에 담기는 만큼이다
        BasicTextField(
            draft, { write(if (it.length > 4000) it.cut(4000) else it) }, Modifier.weight(1f).padding(horizontal = 5.dp, vertical = 8.dp).onGloballyPositioned { spots.input = it.frame() }.semantics { contentDescription = hint }.testTag("field"),
            textStyle = type(16.5), maxLines = 5, cursorBrush = SolidColor(Hue.ink),
        ) { inner -> Box { if (draft.isEmpty()) Txt(hint, type(16.5, color = Hue.sub), Modifier.clearAndSetSemantics {}, lines = 1); inner() } }
        if (!blank) Box(Modifier.tap { val text = draft.trim(); write(""); acts.send(text) }.heightIn(40.dp).background(tone.mine, RoundedCornerShape(14.dp)).padding(horizontal = 15.dp), Alignment.Center) { Txt("보내기", type(15, Suite.BOLD, color = tone.myInk), lines = 1) }
    }
    if (bad) Ask("이 파일은 사진으로 열 수 없어요", no = null, close = { bad = false })
}

@Composable
private fun MessageRow(m: Message, look: Look, saved: Boolean, nudge: Nudge?, receipt: Boolean, hidden: Boolean, flying: Boolean, shining: Boolean, working: Boolean, spots: Spots, acts: ChatActs, modifier: Modifier) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val mine = m.mine
    val reacted = m.myEmoji != null || m.yourEmoji != null
    var pressed by remember { mutableStateOf(false) }
    val k by animateFloatAsState(if (pressed) 0.97f else 1f, ease(if (pressed) 320 else 150), label = "press")
    val tap by rememberUpdatedState { acts.enlarge(m) }
    val lift by rememberUpdatedState { acts.lift(m) }
    val spoken = listOfNotNull(if (mine) "나" else store.partner, m.text ?: "사진", if (m.played) store.result(m)?.oneLine else null, Say.clock(m.at), m.myEmoji?.let { "내 반응 $it" }, m.yourEmoji?.let { "${store.partner} 반응 $it" }, if (saved) "기억함에 있음" else null).joinToString(", ")

    @Composable fun Side(over: Boolean) {
        if (!saved && !look.last) return
        val glow = if (over) Shadow(Color.Black.copy(alpha = 0.6f), Offset(0f, 2f), 8f) else null
        Row(Modifier.padding(bottom = 5.dp).alpha(if (flying) 0f else 1f).clearAndSetSemantics {}, Arrangement.spacedBy(3.dp), Alignment.CenterVertically) {
            if (saved) Star(13, if (over) Color.White else tone.oursDeep)
            if (look.last) Txt(Say.clock(m.at), type(11.5, digits = true, color = if (over) Color.White else Hue.sub).copy(shadow = glow), lines = 1)
        }
    }
    Column(modifier.fillMaxWidth().padding(top = if (look.newDay) 0.dp else if (look.far) 26.dp else if (look.first) 14.dp else 4.dp), horizontalAlignment = if (mine) Alignment.End else Alignment.Start) {
        if (look.newDay) Row(Modifier.fillMaxWidth().padding(top = 34.dp, bottom = 14.dp).semantics(true) { heading() }, Arrangement.spacedBy(8.dp)) {
            val n = store.pair.start?.let { Dates.count(it, m.at) } ?: 0
            if (n > 0) Txt("${n}일째", type(21, Suite.HEAVY, -0.045, digits = true), Modifier.alignByBaseline())
            Txt(Say.title(m.at), type(13.5, digits = true, color = Hue.sub), Modifier.alignByBaseline())
        }
        Row(Modifier.padding(bottom = if (reacted) 26.dp else 0.dp), Arrangement.spacedBy(7.dp), Alignment.Bottom) {
            if (mine && !m.isPhoto) Side(false)
            Box(Modifier.weight(1f, false).onGloballyPositioned { val r = it.frame(); spots.bubbles[m.id] = r; if (hidden) acts.landed(m.id, r) }
                .graphicsLayer { scaleX = k; scaleY = k; alpha = if (hidden) 0f else 1f }
                .pointerInput(m.id) {
                    awaitEachGesture {
                        awaitFirstDown(requireUnconsumed = false)
                        pressed = true
                        var lost = false
                        val up = try { withTimeoutOrNull(320) { waitForUpOrCancellation().also { if (it == null) lost = true } } } finally { pressed = false }
                        if (up != null) { up.consume(); tap() } else if (!lost) {
                            lift()
                            do { val e = awaitPointerEvent(); e.changes.forEach { it.consume() } } while (e.changes.any { it.pressed }) // 떠오른 뒤의 손가락은 대화를 움직이지 않는다
                        }
                    }
                }
                .clearAndSetSemantics {
                    contentDescription = spoken; role = Role.Button
                    onClick { if (m.hasPhoto) tap() else lift(); true }; onLongClick("반응과 할 일") { lift(); true }
                }) {
                BubbleBody(m, look.first, Modifier.then(if (shining) Modifier.shimmer(bubbleShape(mine, look.first), tone.ours) else Modifier))
                if (m.isPhoto) Box(Modifier.align(if (mine) Alignment.BottomEnd else Alignment.BottomStart).padding(horizontal = 14.dp).padding(bottom = 11.dp)) { Side(true) }
                if (reacted) Reactions(m, Modifier.align(if (mine) Alignment.BottomStart else Alignment.BottomEnd).padding(horizontal = 12.dp).offset(y = 22.dp))
            }
            if (!mine && !m.isPhoto) Side(false)
        }
        val calm = LocalCalm.current
        AnimatedVisibility(nudge != null, enter = fadeIn(if (calm) ease(0) else forus()), exit = fadeOut(ease(0))) {
            val n = remember { nudge } ?: return@AnimatedVisibility
            Row(Modifier.padding(top = 8.dp, bottom = 4.dp).tap(!working) { acts.nudge(nudge ?: n, m) }.heightIn(38.dp).border(1.5.dp, tone.ours, CircleShape).padding(start = 12.dp, end = 15.dp), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
                val icon = (nudge ?: n).icon
                if (icon != null) Icon(icon, 18, color = tone.oursDeep) else Star(14, tone.oursDeep)
                Txt(if (working) "정리하고 있어요" else (nudge ?: n).title, type(14.5, Suite.SEMIBOLD))
            }
        }
        val status = when (m.stage) { Message.Stage.READ -> "읽음"; Message.Stage.GOT -> "전달됨"; Message.Stage.SENT -> null; Message.Stage.WAITING -> if (!store.online) "연결되면 보낼게요" else if (m.isPhoto) "사진 보내는 중" else null }
        if (receipt && status != null) Row(Modifier.padding(top = 7.dp, start = 1.dp, end = 1.dp).alpha(if (flying) 0f else 1f), Arrangement.spacedBy(5.dp), Alignment.CenterVertically) {
            if (m.stage == Message.Stage.READ) Avatar(store.partner, tone.yours, 18, tone.yourInk)
            Txt(status, type(12, Suite.SEMIBOLD, color = Hue.sub))
        }
    }
}

@Composable
private fun Reactions(m: Message, modifier: Modifier) {
    val tone = LocalTone.current
    Row(modifier.background(Hue.canvas, CircleShape).padding(2.5.dp).clip(CircleShape)) {
        listOf(m.myEmoji to tone.mine, m.yourEmoji to tone.yours).forEach { (e, c) -> if (e != null) Box(Modifier.heightIn(27.dp).background(c).padding(horizontal = 8.dp), Alignment.Center) { Txt(e, type(14.5, em = 0.0), Modifier.padding(vertical = 3.dp), lines = 1) } }
    }
}

/** 말하는 쪽 위 모서리만 뾰족하다 */
fun bubbleShape(mine: Boolean, first: Boolean): RoundedCornerShape = RoundedCornerShape(if (first && !mine) 5.dp else 20.dp, if (first && mine) 5.dp else 20.dp, 20.dp, 20.dp)

@Composable
fun BubbleText(text: String, mine: Boolean, modifier: Modifier = Modifier) {
    val tone = LocalTone.current
    Snug(text, type(16.5, gap = 3, color = tone.ink(mine)), modifier.padding(start = 15.dp, end = 15.dp, top = 9.dp, bottom = 10.dp))
}
@Composable
fun BubbleBody(m: Message, first: Boolean, modifier: Modifier = Modifier) {
    val tone = LocalTone.current
    val play = m.play
    if (m.isPhoto) Box(modifier.layout { x, c -> // 너비는 300 까지이고, 화면이 좁으면 화면에 맞춘다
        val w = min(c.maxWidth, 300.dp.roundToPx()); val h = min(380.dp.toPx(), w / m.ratio.toFloat()).roundToInt()
        val p = x.measure(Constraints.fixed(w, h)); layout(w, h) { p.place(0, 0) }
    }.clip(RoundedCornerShape(24.dp)).background(Hue.field), Alignment.Center) {
        if (m.hasPhoto) PhotoView(m.id, Modifier.fillMaxSize()) else if (!m.lost) Busy() else Txt("받기 전에 지워진 사진이에요", type(14.5, color = Hue.sub))
    } else if (play != null) PlayCard(m, play, modifier) else Box(modifier.widthIn(max = 268.dp).background(tone.bubble(m.mine), bubbleShape(m.mine, first))) { BubbleText(m.text ?: "", m.mine) }
}

/** 말풍선 테두리를 따라 우리 색 빛이 0.3초 동안 지나간다 */
@Composable
private fun Modifier.shimmer(shape: Shape, color: Color): Modifier {
    val at = remember { Animatable(-0.4f) }
    LaunchedEffect(Unit) { at.animateTo(1f, tween(300, easing = LinearEasing)) }
    return drawWithContent {
        drawContent()
        val clear = color.copy(alpha = 0f)
        drawOutline(shape.createOutline(size, layoutDirection, this), Brush.linearGradient(listOf(clear, color, clear), Offset(size.width * at.value, size.height * 0.35f), Offset(size.width * (at.value + 0.4f), size.height * 0.65f)), style = Stroke(4.dp.toPx()))
    }
}
