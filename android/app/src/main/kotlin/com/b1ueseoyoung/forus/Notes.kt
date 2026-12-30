package com.b1ueseoyoung.forus

import android.view.inputmethod.InputConnection
import android.view.inputmethod.InputConnectionWrapper
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.platform.InterceptPlatformTextInput
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.PlatformTextInputInterceptor
import androidx.compose.ui.platform.PlatformTextInputMethodRequest
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import com.b1ueseoyoung.forus.core.Remember
import java.util.UUID

/** 위쪽을 풀로 묶은 메모지 */
@Composable
private fun Paper(aboutMe: Boolean, modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    val tone = LocalTone.current
    val shape = RoundedCornerShape(5.dp, 5.dp, 16.dp, 16.dp)
    Column(modifier.fillMaxWidth().shadow(if (LocalPalette.current.dark) 0.dp else 9.dp, shape, ambientColor = Color.Black.copy(alpha = 0.5f), spotColor = Color.Black.copy(alpha = 0.5f)).clip(shape).background(Hue.paper)) {
        Box(Modifier.fillMaxWidth().height(20.dp).background(tone.bubble(aboutMe)))
        Column(Modifier.fillMaxWidth().padding(start = 20.dp, end = 20.dp, top = 8.dp, bottom = 18.dp), content = content)
    }
}
/** 제목 뒤에 칠한 형광펜 */
@Composable
private fun Modifier.marker(aboutMe: Boolean): Modifier {
    val tone = LocalTone.current
    val dark = LocalPalette.current.dark
    val deep = tone.ink(aboutMe) != Hue.on
    val pen = tone.bubble(aboutMe).copy(alpha = if (deep) (if (dark) 1f else 0.4f) else if (dark) 0.36f else 0.62f)
    return offset((-6).dp).drawBehind { drawRect(pen, Offset(0f, size.height - 21.dp.toPx()), Size(size.width, 11.dp.toPx())) }.padding(horizontal = 6.dp)
}
private fun Store.padTitle(aboutMe: Boolean) = if (aboutMe) "내 메모" else "$partner 메모"

/** 한 사람에 한 장. 누르면 열려서 고칠 수 있다. 나에게만 보인다 */
@Composable
fun PadView(aboutMe: Boolean, open: () -> Unit) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val topics = remember(store.memories) { store.pad(aboutMe) }
    val title = store.padTitle(aboutMe)
    val spoken = (listOf("$title 열어서 고치기") + topics.map { t -> t.name + " " + t.lines.joinToString(", ") { it.text } }).joinToString(". ")
    Paper(aboutMe, Modifier.tap(run = open).clearAndSetSemantics { contentDescription = spoken; onClick { open(); true } }) {
        Txt(title, type(24, Suite.EXTRABOLD, -0.045), Modifier.heightIn(36.dp))
        if (topics.isEmpty()) Txt("좋아하는 거, 못 먹는 거, 가고 싶은 곳을 적어 두는 곳이에요", type(16, color = Hue.sub), Modifier.padding(vertical = 6.dp))
        topics.forEachIndexed { n, t ->
            if (n > 0) Spacer(Modifier.height(18.dp))
            Box(Modifier.marker(aboutMe).heightIn(36.dp), Alignment.CenterStart) { Txt(t.name, type(17, Suite.BOLD)) }
            t.lines.forEachIndexed { i, l ->
                Row(Modifier.heightIn(36.dp).padding(vertical = 7.dp), Arrangement.spacedBy(8.dp)) {
                    Txt("${i + 1}.", type(17, digits = true), Modifier.widthIn(20.dp)); Txt(l.text, type(17), Modifier.weight(1f))
                    if (l.from != null) Star(15, tone.oursDeep, Modifier.padding(top = 3.dp))
                }
            }
        }
    }
}

/** 펼친 메모지. 엔터는 다음 번호, 빈 줄에서 지우면 앞줄로 간다 */
@OptIn(ExperimentalComposeUiApi::class)
@Composable
fun MemoView(aboutMe: Boolean, back: () -> Unit, detail: (UUID) -> Unit) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val focus = LocalFocusManager.current
    var topics by remember { mutableStateOf(store.pad(aboutMe)) }
    var cursor by remember { mutableStateOf<UUID?>(null) }
    val hold = remember { Hold() }
    val listen = remember { PlatformTextInputInterceptor { request, next -> next.startInputMethod(PlatformTextInputMethodRequest { info -> Watch(request.createInputConnection(info), hold) }) } }

    fun put(new: List<Topic>) { if (new != topics) { topics = new; store.write(new, aboutMe) } }
    fun set(topic: UUID, change: (Topic) -> Topic) = put(topics.map { if (it.id == topic) change(it) else it })
    fun add(topic: UUID, after: UUID? = null) {
        val t = topics.firstOrNull { it.id == topic } ?: return
        val last = t.lines.lastOrNull()
        if (after == null && last != null && last.text.isBlank()) { cursor = last.id; return } // 아래에 빈 줄이 이미 있으면 그 줄로 간다
        val j = t.lines.indexOfFirst { it.id == after }.let { if (it < 0) t.lines.size else it + 1 }
        val new = Topic.Line()
        set(topic) { it.copy(lines = it.lines.toMutableList().apply { add(j, new) }) }; cursor = new.id
    }
    fun start(name: String) {
        val line = Topic.Line()
        val t = Topic(name, if (name.isEmpty()) emptyList() else listOf(line))
        put(topics + t); cursor = if (name.isEmpty()) t.id else line.id
    }
    /** 빈 줄에서 지우면 앞줄로 간다. 앞줄이 없으면 false */
    fun up(topic: UUID, line: UUID): Boolean {
        val xs = topics.firstOrNull { it.id == topic }?.lines ?: return false
        val j = xs.indexOfFirst { it.id == line }
        if (j <= 0) return false
        cursor = xs[j - 1].id; return true
    }
    /** 줄을 떠날 때 비어 있으면 치운다 */
    fun tidy(topic: UUID) {
        val t = topics.firstOrNull { it.id == topic } ?: return
        val left = t.lines.filter { it.text.isNotBlank() || it.id == cursor }
        if (left.isEmpty() && cursor != topic) put(topics.filter { it.id != topic }) else set(topic) { it.copy(lines = left) }
    }
    /** 제목을 비워 두고 떠나면 아래에 줄이 있을 때만 남긴다 */
    fun named(topic: UUID) {
        val t = topics.firstOrNull { it.id == topic } ?: return
        if (t.name.isBlank()) { if (t.lines.isEmpty()) put(topics.filter { it.id != topic }) else set(topic) { it.copy(name = Remember.OTHER) } }
    }
    // 여기서 지우거나 되돌리면 메모지도 따라간다
    val ids = store.memories.map { it.id }
    LaunchedEffect(ids) {
        val now = store.pad(aboutMe)
        if (now.flatMap { it.lines }.map { it.id }.toSet() != topics.flatMap { it.lines }.filter { it.text.isNotBlank() }.map { it.id }.toSet()) topics = now
    }

    @Composable fun Chip(title: String, run: () -> Unit) = Box(Modifier.tap(run = run).heightIn(40.dp).background(Hue.field, RoundedCornerShape(14.dp)).padding(horizontal = 15.dp), Alignment.Center) { Txt(title, type(15, Suite.SEMIBOLD)) }

    PageFrame("메모장", back, side = if (cursor == null) null else ({ Box(Modifier.tap { focus.clearFocus() }.heightIn(48.dp).padding(horizontal = 14.dp), Alignment.Center) { Txt("완료", type(16, Suite.BOLD)) } })) {
        InterceptPlatformTextInput(listen) {
            Paper(aboutMe, Modifier.padding(bottom = 24.dp)) {
                Txt(store.padTitle(aboutMe), type(24, Suite.EXTRABOLD, -0.045), Modifier.heightIn(36.dp))
                topics.forEachIndexed { n, t ->
                    key(t.id) {
                        if (n > 0) Spacer(Modifier.height(18.dp))
                        Box(Modifier.marker(aboutMe)) {
                            Written(t.id, t.name, "제목", true, cursor, { cursor = it }, hold, { s -> set(t.id) { it.copy(name = s) } }, { val first = t.lines.firstOrNull(); if (first != null) cursor = first.id else add(t.id) }, { false }, { named(t.id) })
                        }
                        t.lines.forEachIndexed { i, l ->
                            key(l.id) {
                                Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) {
                                    Txt("${i + 1}.", type(17, digits = true), Modifier.widthIn(20.dp).padding(top = 7.dp).clearAndSetSemantics {})
                                    Box(Modifier.weight(1f)) {
                                        Written(l.id, l.text, "메모 한 줄", false, cursor, { cursor = it }, hold, { s -> set(t.id) { x -> x.copy(lines = x.lines.map { if (it.id == l.id) it.copy(text = s) else it }) } }, { add(t.id, l.id) }, { up(t.id, l.id) }, { tidy(t.id) })
                                    }
                                    if (l.from != null) Box(Modifier.offset(10.dp).size(34.dp, 36.dp).tap { detail(l.id) }.semantics { contentDescription = "${l.text}, 어느 대화에서 나온 말인지 보기" }, Alignment.Center) { Star(15, tone.oursDeep) }
                                }
                            }
                        }
                        Box(Modifier.fillMaxWidth().tap(sink = false) { add(t.id) }.heightIn(36.dp).padding(start = 28.dp), Alignment.CenterStart) { Txt("이어서 적기", type(17, color = Hue.sub)) }
                    }
                }
            }
        }
        Txt("새 제목", type(15, color = Hue.sub), Modifier.padding(horizontal = 2.dp))
        Wrap(8.dp, Modifier.padding(top = 10.dp, bottom = 24.dp)) {
            Remember.lists.filter { n -> topics.none { it.name == n } }.forEach { n -> key(n) { Chip(n) { start(n) } } }
            Chip("제목 직접 쓰기") { start("") }
        }
        Row(Modifier.padding(horizontal = 2.dp)) { Txt("${store.partner}에게는 보이지 않아요. ✦ 표시는 대화에서 가져온 말이에요.", type(15, gap = 5, color = Hue.sub)) }
    }
}

/** 지금 쓰고 있는 칸이 빈 줄에서 지우기를 받는 법 */
private class Hold { var erase: () -> Boolean = { false } }
/** 키보드는 빈 칸에서 지우기를 눌러도 앱에 알려 주지 않으므로 키보드와의 연결에서 직접 듣는다 */
private class Watch(to: InputConnection, private val hold: Hold) : InputConnectionWrapper(to, false) {
    override fun deleteSurroundingText(before: Int, after: Int): Boolean = (before > 0 && after == 0 && hold.erase()) || super.deleteSurroundingText(before, after)
}

@Composable
private fun Written(id: UUID, text: String, label: String, bold: Boolean, cursor: UUID?, move: (UUID?) -> Unit, hold: Hold, change: (String) -> Unit, enter: () -> Unit, erase: () -> Boolean, leave: () -> Unit) {
    val focus = LocalFocusManager.current
    val ask = remember { FocusRequester() }
    var held by remember { mutableStateOf(TextFieldValue(text, TextRange(text.length))) }
    val shown = if (held.text == text) held else TextFieldValue(text, TextRange(text.length))
    var on by remember { mutableStateOf(false) }
    val now by rememberUpdatedState(cursor)
    val back by rememberUpdatedState { if (shown.text.isNotEmpty()) false else { if (!erase()) focus.clearFocus(); true } }
    LaunchedEffect(cursor) { if (cursor == id && !on) ask.requestFocus() }
    val style = type(17, if (bold) Suite.BOLD else Suite.MEDIUM)
    BasicTextField(
        shown, { v ->
            if ('\n' !in v.text) { held = v; if (v.text != text) change(v.text) } else if (v.text.length <= shown.text.length + 1) {
                val s = v.text.replace("\n", "")
                held = TextFieldValue(s, TextRange(s.length)); if (s != text) change(s)
                if (s.isBlank()) focus.clearFocus() else enter()
            } else { val s = v.text.lines().map { it.trim() }.filter { it.isNotEmpty() }.joinToString(" "); held = TextFieldValue(s, TextRange(s.length)); change(s) } // 여러 줄을 붙여 넣으면 한 줄로 잇는다
        },
        Modifier.focusRequester(ask).onFocusChanged {
            if (it.isFocused) { on = true; hold.erase = { back() }; if (now != id) move(id) } else if (on) { on = false; if (now == id) move(null); leave() }
        }.onPreviewKeyEvent { it.key == Key.Backspace && it.type == KeyEventType.KeyDown && back() }.then(if (bold) Modifier else Modifier.fillMaxWidth()).semantics { contentDescription = label }.testTag(label),
        textStyle = style, cursorBrush = SolidColor(Hue.ink),
    ) { inner -> Box(Modifier.defaultMinSize(44.dp, 36.dp).padding(vertical = 7.dp)) { if (bold && text.isEmpty()) Txt("제목", style.copy(color = Hue.sub), Modifier.clearAndSetSemantics {}, lines = 1); inner() } }
}
