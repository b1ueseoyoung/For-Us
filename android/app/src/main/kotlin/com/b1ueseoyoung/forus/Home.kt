package com.b1ueseoyoung.forus

import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.BlurredEdgeTreatment
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.util.lerp
import androidx.compose.ui.zIndex
import com.b1ueseoyoung.forus.core.Dates
import com.b1ueseoyoung.forus.core.Play
import com.b1ueseoyoung.forus.core.RelayError
import com.b1ueseoyoung.forus.core.Remember
import com.b1ueseoyoung.forus.core.Term
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.start
import java.time.Instant
import java.time.LocalDate
import java.util.UUID
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

enum class Tab { CHAT, MEMORY }
enum class Place { CALENDAR, NOTES }

/** 옆에서 밀려 들어오는 화면 */
sealed interface Page {
    data object Me : Page
    data object Partner : Page
    data object Us : Page
    data object Past : Page
    data class Memo(val aboutMe: Boolean) : Page
    data object Settings : Page
    data object Look : Page
    data object Pro : Page
    data object Privacy : Page
    data object Terms : Page
}
/** 밀려 들어온 화면들. x 는 1 이면 화면 밖, 0 이면 제자리다 */
class Stack(private val scope: CoroutineScope, private val calm: Boolean) {
    class Sheet(val page: Page) { val x = Animatable(1f); var leaving by mutableStateOf(false) }
    val sheets = mutableStateListOf<Sheet>()
    val any: Boolean get() = sheets.any { !it.leaving }
    fun open(p: Page) {
        if (sheets.lastOrNull { !it.leaving }?.page == p) return // 빠르게 두 번 누른 것
        val s = Sheet(p); sheets += s
        scope.launch { if (calm) s.x.snapTo(0f) else s.x.animateTo(0f, tween(340, easing = curve)) }
    }
    fun back() { val s = sheets.lastOrNull { !it.leaving } ?: return; s.leaving = true; scope.launch { if (!calm) s.x.animateTo(1f, tween(280, easing = curve)); sheets -= s } }
    fun clear() { sheets.clear() }
    private val curve = androidx.compose.animation.core.CubicBezierEasing(0.22f, 0.8f, 0.24f, 1f)
}

class Flight(val id: UUID, val text: String, val from: Rect) { var to by mutableStateOf<Rect?>(null) }
class Flash(val from: Offset, val to: Offset)
class Focus(val message: Message, val frame: Rect)
sealed interface Act {
    data object None : Act
    data class React(val emoji: String) : Act
    data object Copy : Act
    data object Keep : Act
    data object Book : Act
    data class Find(val memory: Memory) : Act
    data object Save : Act
    data object Share : Act
    data object Report : Act
}

/** 이어진 뒤의 앱 전체. 전송, 꾹 누르기, 기억하기의 모션은 두 탭 위에 겹쳐서 그린다 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun HomeView() {
    val store = LocalStore.current
    val tone = LocalTone.current
    val calm = LocalCalm.current
    val context = LocalContext.current
    val view = LocalView.current
    val keys = LocalFocusManager.current
    val scope = rememberCoroutineScope()
    val stack = remember { Stack(scope, calm) }
    val spots = remember { Spots() }
    var tab by rememberSaveable { mutableStateOf(Tab.CHAT) }
    var place by rememberSaveable { mutableStateOf(Place.CALENDAR) }
    var draft by rememberSaveable { mutableStateOf("") }
    var news by remember { mutableStateOf(false) }
    var flight by remember { mutableStateOf<Flight?>(null) }
    var focus by remember { mutableStateOf<Focus?>(null) }
    var dim by remember { mutableStateOf(false) }
    var shining by remember { mutableStateOf<UUID?>(null) }
    var flash by remember { mutableStateOf<Flash?>(null) }
    var toast by remember { mutableStateOf<Toast?>(null) }
    var jump by remember { mutableStateOf<UUID?>(null) }
    var shown by remember { mutableStateOf<Memory?>(null) }
    var report by remember { mutableStateOf<Term?>(null) }
    /** 같이 정하기 시트에서 먼저 보일 놀이 */
    var deciding by remember { mutableStateOf<Play.Way?>(null) }
    /** 크게 보고 있는 사진 */
    var photo by remember { mutableStateOf<Message?>(null) }
    /** AI 를 써도 되는지 묻고 있는 말 */
    var asking by remember { mutableStateOf<Message?>(null) }
    /** 신고하려고 고른 말 */
    var flagging by remember { mutableStateOf<Message?>(null) }
    /** AI 가 정리하고 있는 말 */
    var working by remember { mutableStateOf<UUID?>(null) }

    /** 키보드를 내린다. 올려 둔 채 다른 화면에 다녀오면 키보드가 저절로 다시 올라와 입력칸을 덮는다 */
    fun hush() = keys.clearFocus()
    fun go(t: Tab) { if (t != tab) hush(); tab = t; if (t == Tab.MEMORY) news = false }
    fun find(x: Memory) { toast = null; stack.clear(); place = if (x.time != null) Place.CALENDAR else Place.NOTES; go(Tab.MEMORY) }
    fun open(p: Page) { hush(); toast = null; stack.open(p) }
    fun calendar(x: Memory) { if (!add(context, x)) toast = Toast("캘린더 앱을 찾지 못했어요") }

    fun remember(m: Message) {
        if (store.memory(m) != null || working != null) return
        if (store.shouldAsk) { hush(); asking = m; return }
        working = m.id; toast = null
        scope.launch {
            try {
                val ai = store.sends
                suspend fun shine() { shining = m.id; delay(300); shining = null }
                val item = if (ai) {
                    if (calm) toast = Toast("정리하고 있어요")
                    val glow = launch { while (!calm) { shine(); delay(200) } } // 답이 올 때까지 빛이 돈다
                    store.think(m).also { glow.cancel(); shining = null }
                } else { if (!calm) shine(); null }
                val b = spots.bubbles[m.id]
                if (!calm && b != null) { val f = Flash(b.center, Offset(spots.memoryTab.right + 5 * view.resources.displayMetrics.density, spots.memoryTab.top + 11 * view.resources.displayMetrics.density)); flash = f; delay(340); if (flash === f) flash = null }
                val x = store.remember(m, item) ?: return@launch
                if (tab == Tab.CHAT) news = true
                toast = if (ai && item == null && store.plus.left == 0) Toast("이번 달 AI를 다 써서 휴대폰에서 정리했어요", if (store.shop == null) null else Toast.Action("더 쓰기") { open(Page.Pro) })
                else Toast(if (x.time != null) "두 사람 달력에 넣었어요" else "나만 보는 메모 ‘${x.list}’에 적었어요", Toast.Action("보기") { find(x) })
            } finally { working = null; shining = null }
        }
    }
    fun play(p: Play) { Haptic.send(view); store.send(p) }
    fun decide(w: Play.Way) { hush(); toast = null; deciding = w }
    fun nudge(n: Nudge, m: Message) {
        when (n) {
            is Nudge.Keep -> remember(m)
            is Nudge.Start -> decide(n.way)
            is Nudge.Again -> m.play?.again()?.let(::play)
            Nudge.Book -> store.book(m)?.let { x -> Haptic.send(view); if (tab == Tab.CHAT) news = true; toast = Toast("두 사람 달력에 넣었어요", Toast.Action("보기") { find(x) }) }
        }
    }
    fun act(a: Act, m: Message) {
        focus = null
        when (a) {
            Act.None -> {}
            is Act.React -> store.react(m, a.emoji)
            Act.Copy -> { copy(context, store.result(m) ?: m.text ?: ""); toast = Toast("복사했어요") }
            Act.Keep -> remember(m)
            Act.Book -> nudge(Nudge.Book, m)
            is Act.Find -> find(a.memory)
            Act.Save -> scope.launch { toast = Toast(Album.save(context, store.photo(m.id))) }
            Act.Share -> scope.launch { share(context, store.photo(m.id)) }
            Act.Report -> { hush(); flagging = m }
        }
    }
    fun unlink() { scope.launch { try { store.unlink() } catch (_: RelayError) { toast = Toast("지금은 할 수 없어요. 인터넷이 끊겼을 수 있어요.") } } }
    fun detail(a: DetailAct) {
        when (a) {
            is DetailAct.Jump -> if (!store.reveal(a.id)) toast = Toast("이 기기에 없는 말이에요") else { stack.clear(); go(Tab.CHAT); jump = a.id }
            is DetailAct.Calendar -> calendar(a.x)
            is DetailAct.Forget -> store.memory(a.id)?.let { x -> val undo = store.forget(x); toast = Toast("지웠어요", Toast.Action("되돌리기") { toast = null; undo() }) }
        }
    }
    fun dismissed(term: Term) {
        store.edit { copy(shut = term.id) }
        toast = Toast("${term.season.label} 리포트는 내 프로필에 있어요", Toast.Action("되돌리기") { toast = null; store.edit { copy(shut = null) } })
    }
    val acts = ChatActs(
        send = { text -> Haptic.send(view); val m = store.send(text); if (!calm) flight = Flight(m.id, text, spots.input) },
        landed = { id, r -> flight?.let { if (it.id == id) it.to = r } },
        lift = { m -> val r = spots.bubbles[m.id]; if (focus == null && flight == null && (m.game == null || m.played) && r != null) { Haptic.lift(view); toast = null; focus = Focus(m, r) } },
        nudge = ::nudge, enlarge = { m -> if (focus == null && m.hasPhoto) { hush(); toast = null; photo = m } }, decide = ::decide,
    )

    LaunchedEffect(store.knocks) { if (store.knocks > 0) { stack.clear(); report = null; photo = null; shown = null; deciding = null; asking = null; flagging = null; toast = null; go(Tab.CHAT) } }
    val permit = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { if (it) Notify.join(store) }
    LaunchedEffect(Unit) {
        if (store.live && store.prefs.bell) { if (Notify.asks(context)) permit.launch(android.Manifest.permission.POST_NOTIFICATIONS) else Notify.join(store) } // 둘이 이어진 뒤에 묻는다
        store.count()
    }
    // 바깥이 눌리거나 뒤로 가면 가장 위에 있는 것부터 닫는다
    BackHandler(tab == Tab.MEMORY && !stack.any) { go(Tab.CHAT) }

    val typing = WindowInsets.isImeVisible && tab == Tab.CHAT && !stack.any // 쓰는 동안 위쪽 띠를 접어서 대화를 더 보여 준다
    val veil by animateFloatAsState(if (dim) 1f else 0f, if (dim) forus() else ease(180), label = "veil")
    val soft = android.os.Build.VERSION.SDK_INT >= 31
    val hidden = focus?.message?.id ?: flight?.id
    val away = stack.any || report != null || photo != null || deciding != null || asking != null || flagging != null || shown != null || store.shut
    val first = stack.sheets.firstOrNull()
    val canvas = Hue.canvas

    Box(Modifier.fillMaxSize()) {
        Box(Modifier.fillMaxSize().under(first).mute(stack.any || focus != null || report != null || photo != null)) {
            Column(Modifier.fillMaxSize().then(if (soft && veil > 0f) Modifier.blur((20 * veil).dp, BlurredEdgeTreatment.Unbounded) else Modifier).safeDrawingPadding()) {
                HeadView(tab, news, typing, spots, ::open, ::go)
                CompositionLocalProvider(LocalCovered provides away) {
                    when (tab) {
                        Tab.CHAT -> ChatSize { Column(Modifier.weight(1f)) { ChatView(draft, { draft = it }, jump, { jump = null }, spots, hidden, flight?.id, shining, working, acts) } }
                        Tab.MEMORY -> MemoryView(place, { place = it }, ::open, { toast = null; shown = store.memory(it) }, { photo = it }, { x -> if (tab == Tab.MEMORY) toast = Toast("두 사람 달력에 넣었어요", if (x.time == null || Say.left(x.time.at) < 0) null else Toast.Action("캘린더에 추가") { toast = null; calendar(x) }) }, { toast = null; report = it }, ::dismissed)
                    }
                }
            }
            if (veil > 0f) Box(Modifier.fillMaxSize().drawBehind { drawRect(canvas, alpha = veil * if (soft) 0.46f else 0.86f) })
        }
        focus?.let { f -> key(f.message.id) { FocusView(f, store.memory(f.message), goes(store, f.message), !f.message.mine && !store.pair.ended, { dim = it }) { act(it, f.message) } } }
        flight?.let { f -> key(f.id) { ChatSize { FlightView(f) { if (flight === f) flight = null } } } }
        flash?.let { f -> key(f) { FlashView(f, tone.ours) } }

        stack.sheets.forEachIndexed { i, s ->
            key(s) {
                val next = stack.sheets.getOrNull(i + 1)
                Box(Modifier.fillMaxSize().under(next).graphicsLayer { translationX = size.width * s.x.value }.background(canvas).wall().mute(next != null && !next.leaving || report != null)) {
                    PageScreen(s.page, stack::back, ::open, { shown = store.memory(it) }, { toast = null; report = it })
                }
            }
        }
        BackHandler(stack.any) { hush(); stack.back() }
        ToastView(toast, Modifier.align(Alignment.BottomCenter).safeDrawingPadding().padding(horizontal = 16.dp).padding(bottom = if (stack.any) 24.dp else 76.dp)) { toast = null }
        report?.let { r -> key(r.id) { ReportView(r) { report = null } } }
        photo?.let { m -> key(m.id) { PhotoPage(m) { photo = null } } }
    }
    shown?.let { x -> Sheet({ shown = null }) { done -> DetailCard(x) { a -> done { detail(a) } } } }
    deciding?.let { w -> Sheet({ deciding = null }) { done -> DecideBody(w) { p -> done { play(p) } } } }
    asking?.let { m -> Sheet({ asking = null }) { done -> ConsentBody { done { remember(m) } } } }
    flagging?.let { m -> Sheet({ flagging = null }) { done -> FlagBody(m) { leave -> done { if (leave) unlink() } } } }
}
/** 위에 다른 화면이 밀려 들어오면 조금 비켜나고, 다 덮이면 그리지 않는다 */
private fun Modifier.under(next: Stack.Sheet?): Modifier = if (next == null) this else graphicsLayer { translationX = -size.width * 0.25f * (1 - next.x.value) }.drawWithContent { if (next.x.value > 0f) drawContent() }

/** ‘기억하기’를 누르면 어디로 가고 누가 보는지 */
private fun goes(store: Store, m: Message): String? {
    val text = m.text ?: return null
    if (Remember.detect(text, m.at) == Remember.Kind.PLAN) return "두 사람 달력에"
    return if (store.thinks && store.pair.ai != false) "약속이면 두 사람 달력에" else "나만 보는 메모장에"
}

@Composable
private fun PageScreen(p: Page, back: () -> Unit, open: (Page) -> Unit, detail: (UUID) -> Unit, report: (Term) -> Unit) {
    when (p) {
        Page.Me -> MeView(back, open)
        Page.Past -> PastView(back, report)
        Page.Partner -> PartnerView(back, open)
        Page.Us -> UsView(back)
        is Page.Memo -> MemoView(p.aboutMe, back, detail)
        Page.Settings -> SettingsView(back, open)
        Page.Look -> LookView(back)
        Page.Pro -> ProView(back, open)
        Page.Privacy -> PageFrame("개인정보 처리방침", back) { LegalText("privacy") }
        Page.Terms -> PageFrame("이용약관", back) { LegalText("terms") }
    }
}

/** 입력창의 글자가 그대로 말풍선이 되어 솟아오른다 */
@Composable
private fun FlightView(f: Flight, done: () -> Unit) {
    val tone = LocalTone.current
    val to = f.to ?: return
    val up = remember { Animatable(0f) }
    var inked by remember { mutableStateOf(false) }
    val fill by animateColorAsState(if (inked) tone.mine else Hue.field, tween(70, easing = LinearEasing), label = "ink")
    LaunchedEffect(Unit) { inked = true; up.animateTo(1f, forus()); done() }
    val d = LocalDensity.current
    Box(Modifier.offset { IntOffset(lerp(f.from.left, to.left, up.value).roundToInt(), lerp(f.from.center.y - to.height / 2, to.top, up.value).roundToInt()) }
        .size(with(d) { to.width.toDp() }, with(d) { to.height.toDp() }).background(fill, bubbleShape(true, true)).clearAndSetSemantics {}) { BubbleText(f.text, true) }
}
@Composable
private fun FlashView(f: Flash, color: Color) {
    val p = remember { Animatable(0f) }
    LaunchedEffect(Unit) { p.animateTo(1f, forus()) }
    Canvas(Modifier.fillMaxSize()) { drawCircle(color, 6.5.dp.toPx() * lerp(1f, 0.7f, p.value), Offset(lerp(f.from.x, f.to.x, p.value), lerp(f.from.y, f.to.y, p.value))) }
}

/** 꾹 누른 말풍선만 떠오르고, 위에 반응, 아래에 할 일이 펼쳐진다 */
@Composable
private fun FocusView(f: Focus, saved: Memory?, goes: String?, flags: Boolean, dim: (Boolean) -> Unit, finish: (Act) -> Unit) {
    val tone = LocalTone.current
    val scope = rememberCoroutineScope()
    val m = f.message
    val r = f.frame
    val mine = m.mine
    val p = remember { Animatable(0f) }
    var closing by remember { mutableStateOf(false) }
    fun close(a: Act) { if (closing) return; closing = true; dim(false); scope.launch { p.animateTo(0f, ease(180)); finish(a) } }
    LaunchedEffect(Unit) { dim(true); p.animateTo(1f, forus()) }
    BackHandler { close(Act.None) }
    val inset = WindowInsets.safeDrawing
    val menu = !m.isPhoto || m.hasPhoto
    val course = m.play?.way == Play.Way.COURSE

    @Composable fun Pop(up: Boolean, content: @Composable () -> Unit) = Box(Modifier.graphicsLayer {
        val k = lerp(0.5f, 1f, p.value); scaleX = k; scaleY = k; alpha = p.value.coerceIn(0f, 1f); transformOrigin = TransformOrigin(if (mine) 1f else 0f, if (up) 1f else 0f)
    }.shadow(14.dp, RoundedCornerShape(20.dp)).background(Hue.raised, RoundedCornerShape(20.dp))) { content() }

    @Composable fun Item(title: String, icon: ImageVector?, a: Act, note: String? = null) = Row(
        Modifier.fillMaxWidth().tap { close(a) }.heightIn(if (note == null) 46.dp else 62.dp).padding(horizontal = 13.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Box(Modifier.width(21.dp), Alignment.Center) { if (icon != null) Icon(icon, 21) else Star(19, tone.oursDeep) }
        Column { Txt(title, type(16.5, if (icon == null) Suite.EXTRABOLD else Suite.SEMIBOLD)); if (note != null) Txt(note, type(12.5, Suite.SEMIBOLD, color = Hue.sub), lines = 1, least = 0.8f) }
    }

    Layout({
        Box(Modifier.graphicsLayer { val k = lerp(0.97f, 1.03f, p.value); scaleX = k; scaleY = k; transformOrigin = TransformOrigin(if (mine) 1f else 0f, 0.5f) }.shadow(14.dp, if (m.isPhoto || m.play != null) RoundedCornerShape(24.dp) else bubbleShape(mine, true)).clearAndSetSemantics {}) { ChatSize { BubbleBody(m, true) } }
        Pop(true) {
            Row(Modifier.padding(5.dp)) {
                listOf("❤️", "👍", "😂", "😮", "😢").forEachIndexed { i, e ->
                    val on = m.myEmoji == e
                    Box(Modifier.offset { IntOffset(0, ((10 + i * 5) * (1 - p.value)).dp.roundToPx()) }.size(46.dp).tap { close(Act.React(e)) }.background(if (on) tone.mine else Color.Transparent, RoundedCornerShape(15.dp)).semantics { contentDescription = "$e 반응"; selected = on }, Alignment.Center) { Txt(e, type(25, em = 0.0), lines = 1) }
                }
            }
        }
        if (menu) Pop(false) {
            Column(Modifier.width(224.dp).padding(6.dp)) {
                if (m.isPhoto) { Item("저장", Icons.save, Act.Save); Item("공유", Icons.share, Act.Share) } else {
                    if (saved != null) Item(if (saved.time != null) "달력에서 보기" else "메모장에서 보기", Icons.bookmark, Act.Find(saved))
                    else if (course) Item("두 사람 달력에 넣기", Icons.calendar, Act.Book) else if (m.game == null) Item("기억하기", null, Act.Keep, goes)
                    Item("복사", Icons.copy, Act.Copy)
                }
                if (flags) Item("신고", Icons.flag, Act.Report)
                Box(Modifier.heightIn(31.dp).padding(horizontal = 13.dp), Alignment.CenterStart) { Txt("${Say.stamp(m.at)} ${Say.clock(m.at)}", type(12.5, color = Hue.sub)) }
            }
        }
    }, Modifier.fillMaxSize().pointerInput(Unit) { detectTapGestures { close(Act.None) } }.semantics { paneTitle = "반응과 할 일" }) { ms, c ->
        val gap = 12.dp.roundToPx()
        val edge = 10.dp.toPx()
        val loose = Constraints(maxWidth = c.maxWidth, maxHeight = c.maxHeight)
        val b = ms[0].measure(Constraints.fixed(r.width.roundToInt(), r.height.roundToInt()))
        val e = ms[1].measure(loose)
        val n = ms.getOrNull(2)?.measure(loose)
        val tall = n?.height ?: 0
        val floor = c.maxHeight - inset.getBottom(this) - 8.dp.toPx()
        val y = max(inset.getTop(this) + e.height + 20.dp.toPx(), min(r.top, floor - tall - gap - r.height))
        fun left(w: Int) = (if (mine) r.right - w else r.left).coerceIn(edge, max(edge, c.maxWidth - w - edge)).roundToInt()
        layout(c.maxWidth, c.maxHeight) {
            b.place(r.left.roundToInt(), lerp(r.top, y, p.value).roundToInt())
            e.place(left(e.width), (y - e.height - 14.dp.toPx()).roundToInt())
            n?.place(left(n.width), min(y + r.height + gap, floor - tall).roundToInt())
        }
    }
}

/** 위쪽: 탭 한 줄과 두 사람의 띠. 두 색이 겹친 자리가 우리 색이다 */
@Composable
private fun HeadView(tab: Tab, news: Boolean, folded: Boolean, spots: Spots, open: (Page) -> Unit, go: (Tab) -> Unit) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val calm = LocalCalm.current
    val canvas = Hue.canvas
    val tall = 46.dp
    val high by animateDpAsState(if (folded) 0.dp else tall + 8.dp, if (calm) snap() else ease(250), label = "band")

    @Composable fun Name(title: String, t: Tab, modifier: Modifier = Modifier) = Box(modifier.tap(sink = false) { go(t) }.semantics { selected = tab == t }.heightIn(44.dp), Alignment.Center) {
        Txt(title, type(24, if (tab == t) Suite.HEAVY else Suite.BOLD, -0.05, color = if (tab == t) Hue.ink else Hue.sub.copy(alpha = 0.8f)), lines = 1)
    }
    Column(Modifier.zIndex(1f).fillMaxWidth().background(canvas).drawBehind { drawRect(Brush.verticalGradient(listOf(canvas, canvas.copy(alpha = 0f)), size.height, size.height + 16.dp.toPx()), Offset(0f, size.height), Size(size.width, 16.dp.toPx())) }.padding(start = 16.dp, end = 16.dp, top = 2.dp, bottom = 10.dp)) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 2.dp), Arrangement.spacedBy(16.dp), Alignment.CenterVertically) {
            Name("채팅", Tab.CHAT, Modifier.testTag("tab.chat"))
            Box {
                Name("기억함", Tab.MEMORY, Modifier.testTag("tab.memory").onGloballyPositioned { spots.memoryTab = it.frame() })
                if (news) Box(Modifier.align(Alignment.TopEnd).offset(9.dp, 9.dp).size(8.dp).background(tone.ours, CircleShape).semantics { contentDescription = "새 소식 있음" })
            }
            Spacer(Modifier.weight(1f))
            Box(Modifier.tap { open(Page.Me) }.border(2.dp, tone.mine, CircleShape).padding(3.dp).semantics { contentDescription = "내 프로필" }) { Avatar(store.pair.me.name, tone.mine, 34, tone.myInk) }
        }
        // 접을 때는 탭 줄 밑으로 밀려 올라가며 사라진다
        if (high > 0.dp) Box(Modifier.fillMaxWidth().height(high).clipToBounds(), Alignment.BottomCenter) {
            Box(Modifier.fillMaxWidth().height(tall).alpha((high / (tall + 8.dp)).coerceIn(0f, 1f))) {
                Layout({
                    @Composable fun Band(fill: Color, start: Int, end: Int, page: Page, content: @Composable RowScope.() -> Unit) = Row(Modifier.fillMaxSize().tap(sink = false) { open(page) }.background(fill, CircleShape).padding(start = start.dp, end = end.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically, content)
                    Band(tone.yours, 5, 30, Page.Partner) {
                        Avatar(store.partner, Color.White.copy(alpha = 0.6f), 36)
                        Column {
                            Txt(store.partner, type(15.5, Suite.EXTRABOLD, -0.035, color = tone.yourInk), lines = 1)
                            if (store.pair.you.line.isNotEmpty()) Txt(store.pair.you.line, type(12.5, color = tone.yourInk), lines = 1)
                        }
                    }
                    Band(tone.mine, 38, 16, Page.Us) {
                        Column {
                            Txt("${store.dayNumber}일째", type(15.5, Suite.EXTRABOLD, -0.035, digits = true, color = tone.myInk), lines = 1)
                            Txt(next(store), type(12.5, digits = true, color = tone.myInk), lines = 1)
                        }
                    }
                }) { ms, c ->
                    val w = (c.maxWidth + 26.dp.roundToPx()) / 2
                    val ps = ms.map { it.measure(Constraints.fixed(w, c.maxHeight)) }
                    layout(c.maxWidth, c.maxHeight) { ps[0].place(0, 0); ps[1].place(c.maxWidth - w, 0) }
                }
                Canvas(Modifier.fillMaxSize()) { // 두 띠의 둥근 끝이 겹친 자리. 화면 너비와 상관없이 한가운데다
                    val h = size.height; val mid = size.width / 2; val half = 13.dp.toPx()
                    val a = Path().apply { addOval(Rect(mid + half - h, 0f, mid + half, h)) }
                    val b = Path().apply { addOval(Rect(mid - half, 0f, mid - half + h, h)) }
                    drawPath(Path().apply { op(a, b, PathOperation.Intersect) }, tone.ours)
                }
            }
        }
    }
}
/** 띠의 오른쪽에 적는 다음 일: 가까운 약속, 없으면 기념일 */
private fun next(store: Store): String {
    val now = LocalDate.now()
    val today = now.start()
    val p = store.memories.filter { x -> x.time?.let { it.at >= today } == true }.minByOrNull { it.time!!.at }
    if (p != null) { val d = p.time!!.at.day(); return "${if (Say.left(d) < 7) Say.weekday(d) else Say.short(d)} ${p.name}" }
    val m = Dates.milestones((store.pair.start ?: Instant.now()).day(), now, store.births).firstOrNull() ?: return ""
    return if (m.left == 0) "오늘 ${m.label}" else "${m.label}까지 ${m.left}일"
}
