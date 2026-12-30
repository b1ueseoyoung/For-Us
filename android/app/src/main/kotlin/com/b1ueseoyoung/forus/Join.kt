package com.b1ueseoyoung.forus

import android.content.Intent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.b1ueseoyoung.forus.core.RGB
import com.b1ueseoyoung.forus.core.RelayError
import com.b1ueseoyoung.forus.core.Tint
import com.b1ueseoyoung.forus.core.cut
import kotlin.math.min
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** 가입, 이름과 색, 초대 코드 */
@Composable
fun JoinView() {
    val pair = LocalStore.current.pair
    if (!pair.signed) HelloView() else if (pair.me.name.isEmpty()) NameView() else CodeView()
}

@Composable
private fun HelloView() {
    val store = LocalStore.current
    val tone = LocalTone.current
    val calm = LocalCalm.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val met = remember { Animatable(if (calm) 1f else 0f) }
    var note by remember { mutableStateOf<String?>(null) }
    var busy by remember { mutableStateOf(false) }
    var reading by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(Unit) { met.animateTo(1f, tween(1100, easing = CubicBezierEasing(0.2f, 0.8f, 0.2f, 1f))) }

    fun sign(way: Way) {
        val door = store.door ?: run { note = "아직 로그인할 수 없는 빌드예요"; return }
        busy = true
        scope.launch {
            try { door.enter(way, context)?.let { store.entered(it) } } catch (e: RelayError) { note = if (e.why == RelayError.Why.NOT_FOUND) "${if (way == Way.KAKAO) "카카오" else "Google"} 로그인은 아직 준비 중이에요" else "로그인하지 못했어요. 잠시 뒤에 다시 해 볼까요?" } finally { busy = false }
        }
    }
    Column(
        Modifier.fillMaxSize().drawBehind { // 두 색이 양쪽에서 와서 만나면 우리 색이 된다
            val r = 142.5f * density
            val far = (330 - 244.5f * met.value) * density
            val at = center + Offset(0f, 30 * density)
            fun disk(x: Float) = Path().apply { addOval(Rect(at + Offset(x, 0f), r)) }
            drawPath(disk(-far), tone.yours); drawPath(disk(far), tone.mine)
            drawPath(Path().apply { op(disk(-85.5f * density), disk(85.5f * density), PathOperation.Intersect) }, tone.ours, alpha = met.value.coerceIn(0f, 1f))
        }.safeDrawingPadding().padding(start = 24.dp, end = 24.dp, top = 44.dp, bottom = 12.dp),
    ) {
        Txt("ForUS", type(21, Suite.HEAVY, -0.045), Modifier.padding(bottom = 8.dp))
        Txt("둘만의\n메신저", type(40, Suite.HEAVY, -0.06))
        Txt("얘기만 하면 돼요.\n취향과 약속은 알아서 모아 둘게요.", type(16.5, gap = 4, color = Hue.sub), Modifier.padding(top = 12.dp))
        Spacer(Modifier.weight(1f))
        Column(Modifier.alpha(if (busy) 0.5f else 1f), Arrangement.spacedBy(8.dp)) {
            WideButton("카카오로 계속하기", fill = RGB(0xFEE500).c, text = RGB(0x191600).c, enabled = !busy) { sign(Way.KAKAO) }
            WideButton("Google로 계속하기", fill = Hue.raised, line = true, enabled = !busy) { sign(Way.GOOGLE) }
        }
        Txt("계속하면 이용약관에 동의하는 것으로 봐요", type(13, color = Hue.sub, align = TextAlign.Center), Modifier.fillMaxWidth().padding(top = 14.dp))
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(18.dp, Alignment.CenterHorizontally)) {
            listOf("이용약관" to "terms", "개인정보 처리방침" to "privacy").forEach { (name, file) -> Box(Modifier.tap { reading = file }.heightIn(48.dp), Alignment.Center) { Txt(name, type(13, Suite.SEMIBOLD, color = Hue.sub)) } }
        }
    }
    note?.let { Ask(it, no = null, close = { note = null }) }
    reading?.let { file -> Sheet({ reading = null }) { SheetBody { LegalText(file) } } }
}

@Composable
private fun NameView() {
    val store = LocalStore.current
    var name by rememberSaveable { mutableStateOf("") }
    var tint by rememberSaveable { mutableStateOf(Tint.APRICOT) }
    var typing by remember { mutableStateOf(false) }
    val focus = LocalFocusManager.current
    val trimmed = name.trim()
    Column(Modifier.fillMaxSize().pointerInput(Unit) { detectTapGestures { focus.clearFocus() } }.safeDrawingPadding().padding(start = 24.dp, end = 24.dp, top = 44.dp, bottom = 12.dp)) {
        Txt("이름과 색을\n정해 볼까요?", type(40, Suite.HEAVY, -0.06))
        Txt("고른 색이 내 말풍선이 돼요.", type(16.5, color = Hue.sub), Modifier.padding(top = 12.dp))
        val shape = RoundedCornerShape(19.dp)
        Field(name, { name = it.cut(10) }, "이름", type(20, Suite.BOLD), Modifier.padding(top = 28.dp, bottom = 26.dp).fillMaxWidth().heightIn(60.dp).background(Hue.field, shape).then(if (typing) Modifier.border(2.5.dp, tint.fill.c, shape) else Modifier).padding(horizontal = 20.dp), tag = "name") { typing = it }
        Swatches(tint) { tint = it }
        Spacer(Modifier.weight(1f))
        WideButton("다음", Modifier.alpha(if (trimmed.isEmpty()) 0.3f else 1f), Hue.ink, Hue.canvas, enabled = trimmed.isNotEmpty()) { store.introduce(trimmed, tint) }
    }
}

/** 한 줄로 적는 칸 */
@Composable
fun Field(
    text: String, change: (String) -> Unit, hint: String, style: androidx.compose.ui.text.TextStyle, modifier: Modifier = Modifier, enabled: Boolean = true, single: Boolean = true, tag: String? = null,
    done: (() -> Unit)? = null, focused: (Boolean) -> Unit = {},
) {
    val focus = LocalFocusManager.current
    val sub = Hue.sub
    BasicTextField(
        text, change, modifier.onFocusChanged { focused(it.isFocused) }.semantics { contentDescription = hint }.then(if (tag != null) Modifier.testTag(tag) else Modifier), enabled,
        textStyle = style, singleLine = single, cursorBrush = SolidColor(Hue.ink), keyboardOptions = KeyboardOptions(imeAction = if (single) ImeAction.Done else ImeAction.Default),
        keyboardActions = KeyboardActions(onDone = { if (done != null) done() else focus.clearFocus() }),
    ) { inner -> Box(contentAlignment = Alignment.CenterStart) { if (text.isEmpty()) Txt(hint, style.copy(color = sub), Modifier.clearAndSetSemantics {}, lines = 1); inner() } }
}

/** 여덟 가지 색. 가입할 때와 내 프로필에서 쓴다 */
@Composable
fun Swatches(tint: Tint, columns: Int = Tint.entries.size, pick: (Tint) -> Unit) {
    val ink = Hue.ink
    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) { Tint.entries.chunked(columns).forEach { line -> Row(Modifier.fillMaxWidth()) {
        line.forEach { t ->
            Column(Modifier.weight(1f).tap(sink = false) { pick(t) }.semantics { selected = t == tint }, Arrangement.spacedBy(7.dp), Alignment.CenterHorizontally) {
                Box(Modifier.widthIn(max = 44.dp).aspectRatio(1f).then(if (t == tint) Modifier.border(2.5.dp, ink, CircleShape) else Modifier).padding(4.dp).background(t.fill.c, CircleShape))
                Txt(t.label, type(12.5, if (t == tint) Suite.EXTRABOLD else Suite.SEMIBOLD, -0.04, color = if (t == tint) Hue.ink else Hue.sub), lines = 1, least = 0.7f)
            }
        }
    } } }
}

@Composable
private fun CodeView() {
    val store = LocalStore.current
    val tone = LocalTone.current
    val context = LocalContext.current
    val focus = LocalFocusManager.current
    val scope = rememberCoroutineScope()
    var mine by remember { mutableStateOf<String?>(null) }
    var typed by rememberSaveable { mutableStateOf("") }
    var note by remember { mutableStateOf("") }
    var copied by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var typing by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { while (mine == null) try { mine = store.invite() } catch (e: RelayError) { note = say(e); delay(3000) } }

    fun put(text: String) {
        typed = text.filter { it in '0'..'9' }.take(6)
        if (typed.isNotEmpty()) note = ""
        if (typed.length == 6 && !busy) scope.launch {
            busy = true
            try { store.accept(typed) } catch (e: RelayError) { note = say(e); typed = "" } finally { busy = false }
        }
    }
    Column(Modifier.fillMaxSize().pointerInput(Unit) { detectTapGestures { focus.clearFocus() } }.safeDrawingPadding().padding(start = 24.dp, end = 24.dp, top = 20.dp)) {
        // 키보드가 올라오면 그림과 복사 단추를 접어서 제목과 숫자가 잘리지 않게 한다
        AnimatedVisibility(!typing) { Rings(Modifier.padding(bottom = 26.dp).width(132.dp), waiting = true) }
        Txt("연인에게 보낼\n초대 코드예요", type(40, Suite.HEAVY, -0.06))
        val code = mine
        Row(Modifier.fillMaxWidth().padding(top = 24.dp).clearAndSetSemantics { contentDescription = if (code != null) "내 초대 코드 $code" else "코드를 만드는 중" }, Arrangement.SpaceBetween) {
            (code ?: "······").forEach { Txt(it.toString(), type(54, Suite.HEAVY, 0.0, digits = true, color = if (code == null) Hue.sub.copy(alpha = 0.4f) else Hue.ink)) }
        }
        AnimatedVisibility(!typing) {
            Row(Modifier.padding(top = 14.dp), Arrangement.spacedBy(8.dp)) {
                @Composable fun key(word: String, fill: Color, ink: Color, run: () -> Unit) = Box(Modifier.tap(code != null, run = run).heightIn(44.dp).background(fill, RoundedCornerShape(14.dp)).padding(horizontal = 17.dp), Alignment.Center) { Txt(word, type(14.5, Suite.BOLD, color = ink)) }
                val link = code?.let(store::link)
                if (link != null) key("초대 링크 보내기", tone.mine, tone.myInk) {
                    context.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, "ForUS에서 둘만의 대화를 시작해요. 초대 코드는 $code\n$link"), null))
                }
                key(if (copied) "복사했어요" else "코드 복사", Hue.field, Hue.ink) { copy(context, code ?: ""); copied = true }
            }
        }
        Spacer(Modifier.weight(1f))
        Txt("코드를 받았다면", type(16, Suite.BOLD))
        BasicTextField(
            typed, ::put, Modifier.padding(top = 14.dp).fillMaxWidth().onFocusChanged { typing = it.isFocused }.semantics { contentDescription = "받은 코드 6자리" }.testTag("code"),
            textStyle = type(1, color = Color.Transparent), singleLine = true, cursorBrush = SolidColor(Color.Transparent), keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword, imeAction = ImeAction.Done),
        ) { inner ->
            Box(Modifier.height(0.dp)) { inner() }
            Row(Modifier.clearAndSetSemantics {}, Arrangement.spacedBy(8.dp)) {
                val shape = RoundedCornerShape(17.dp)
                repeat(6) { i -> Box(Modifier.weight(1f).height(60.dp).background(Hue.field, shape).then(if (typing && i == min(5, typed.length)) Modifier.border(2.5.dp, tone.mine, shape) else Modifier), Alignment.Center) { Txt(typed.getOrNull(i)?.toString() ?: "", type(26, Suite.EXTRABOLD, 0.0, digits = true)) } }
            }
        }
        Txt(note, type(14.5, gap = 3), Modifier.padding(top = 12.dp).heightIn(46.dp))
    }
    store.invited?.let { code -> Ask("받은 코드로 연결할까요?", "초대 코드 $code", "연결하기", close = { store.invited = null }) { put(code) } }
}
private fun say(e: RelayError): String = when (e.why) {
    RelayError.Why.NOT_FOUND -> "코드가 맞지 않아요. 상대 화면에 있는 숫자 6개를 넣으면 돼요."
    RelayError.Why.OWN -> "내 코드예요. 상대에게 받은 코드를 넣으면 돼요."
    RelayError.Why.TOO_MANY -> "여러 번 틀렸어요. 한 시간 뒤에 다시 넣을 수 있어요."
    RelayError.Why.ALREADY_LINKED -> "이미 연결됐어요. 곧 대화가 열려요."
    else -> "연결하지 못했어요. 인터넷이 끊겼을 수 있어요."
}
