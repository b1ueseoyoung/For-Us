package com.b1ueseoyoung.forus

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import kotlin.math.ceil
import kotlin.math.max
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@Composable
fun WideButton(title: String, modifier: Modifier = Modifier, fill: Color = Hue.field, text: Color = Hue.ink, line: Boolean = false, enabled: Boolean = true, icon: ImageVector? = null, run: () -> Unit) {
    val shape = RoundedCornerShape(19.dp)
    Row(
        modifier.fillMaxWidth().tap(enabled, run = run).heightIn(56.dp).background(fill, shape).then(if (line) Modifier.border(1.5.dp, Hue.hairline, shape) else Modifier).padding(horizontal = 16.dp),
        Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
    ) {
        if (icon != null) Icon(icon, 20, color = text)
        Txt(title, type(16.5, Suite.BOLD, color = text, align = TextAlign.Center))
    }
}

/** 여러 줄이면 가장 긴 줄의 너비만큼만 차지한다. 그냥 두면 말풍선 오른쪽에 빈 자리가 남는다 */
@Composable
fun Snug(text: String, style: TextStyle, modifier: Modifier = Modifier) {
    val laid = remember { arrayOfNulls<TextLayoutResult>(1) }
    BasicText(text, modifier.layout { m, c ->
        val p = m.measure(c)
        val r = laid[0]
        val w = if (r == null || r.lineCount < 2) p.width else ceil((0 until r.lineCount).maxOf { r.getLineRight(it) - r.getLineLeft(it) }).toInt().coerceIn(c.minWidth, p.width)
        layout(w, p.height) { p.place(0, 0) }
    }, style, onTextLayout = { laid[0] = it })
}

/** 넘치면 다음 줄로 넘어가는 줄 */
@Composable
fun Wrap(gap: Dp, modifier: Modifier = Modifier, content: @Composable () -> Unit) = Layout(content, modifier) { items, c ->
    val g = gap.roundToPx()
    val all = items.map { it.measure(c.copy(minWidth = 0, minHeight = 0)) }
    var x = 0; var y = 0; var tall = 0; var wide = 0
    val at = all.map { p ->
        if (x > 0 && x + p.width > c.maxWidth) { x = 0; y += tall + g; tall = 0 }
        (x to y).also { x += p.width + g; tall = max(tall, p.height); wide = max(wide, x - g) }
    }
    layout(max(wide, c.minWidth), if (all.isEmpty()) 0 else y + tall) { all.forEachIndexed { i, p -> p.place(at[i].first, at[i].second) } }
}

/** 가운데에 뜨는 물음. no 가 없으면 알림이다 */
@Composable
fun Ask(title: String, body: String? = null, yes: String = "확인", danger: Boolean = false, no: String? = "취소", close: () -> Unit, run: () -> Unit = {}) {
    Dialog(close) {
        Column(Modifier.widthIn(max = 330.dp).background(Hue.raised, RoundedCornerShape(26.dp)).padding(start = 22.dp, end = 22.dp, top = 24.dp, bottom = 16.dp)) {
            Txt(title, type(18.5, Suite.EXTRABOLD, -0.04, gap = 3))
            if (body != null) Txt(body, type(15, gap = 4, color = Hue.sub), Modifier.padding(top = 8.dp))
            Row(Modifier.fillMaxWidth().padding(top = 20.dp), Arrangement.spacedBy(8.dp)) {
                @Composable fun key(word: String, fill: Color, ink: Color, press: () -> Unit) = Box(Modifier.weight(1f).tap(run = press).heightIn(50.dp).background(fill, RoundedCornerShape(17.dp)).padding(horizontal = 8.dp), Alignment.Center) { Txt(word, type(15.5, Suite.BOLD, color = ink, align = TextAlign.Center)) }
                if (no != null) key(no, Hue.field, Hue.ink, close)
                key(yes, if (danger) Danger.fill else Hue.ink, if (danger) Color.White else Hue.canvas) { close(); run() }
            }
        }
    }
}
object Danger {
    val fill = Color(0xFFD63A3A)
    val ink: Color @Composable get() = Color(if (LocalPalette.current.dark) 0xFFFF7A70 else 0xFFC62F2F)
}

/** 아래에서 올라오는 판. content 가 받는 함수는 판이 다 내려간 뒤에 할 일을 넣고 닫는다 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun Sheet(close: () -> Unit, content: @Composable ColumnScope.(done: (() -> Unit) -> Unit) -> Unit) {
    val state = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val scope = rememberCoroutineScope()
    ModalBottomSheet(
        close, sheetState = state, shape = RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp), containerColor = Hue.sheet, contentColor = Hue.ink, tonalElevation = 0.dp,
        scrimColor = Color.Black.copy(alpha = 0.4f), dragHandle = null, contentWindowInsets = { WindowInsets.navigationBars.union(WindowInsets.ime) },
    ) { content { after -> scope.launch { state.hide(); close(); after() } } }
}

data class Toast(val text: String, val action: Action? = null) { class Action(val title: String, val run: () -> Unit) }

/** 화면 아래에 잠깐 떴다 사라지는 말 */
@Composable
fun ToastView(toast: Toast?, modifier: Modifier = Modifier, gone: () -> Unit) {
    var last by remember { mutableStateOf(toast) }
    if (toast != null) last = toast
    val bye by rememberUpdatedState(gone)
    LaunchedEffect(toast) { if (toast != null) { delay(if (toast.action == null) 2600 else 4500); bye() } }
    AnimatedVisibility(toast != null, modifier, fadeIn(forus()) + slideInVertically(forus()) { it / 3 }, fadeOut(ease(200))) {
        last?.let { t ->
            Row(Modifier.shadow(17.dp, RoundedCornerShape(18.dp), spotColor = Color.Black.copy(alpha = 0.5f)).background(Hue.ink, RoundedCornerShape(18.dp)).padding(horizontal = 18.dp).semantics { liveRegion = LiveRegionMode.Polite }, Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
                Txt(t.text, type(14.5, Suite.SEMIBOLD, color = Hue.canvas), Modifier.weight(1f, false).padding(vertical = 13.dp))
                t.action?.let { a -> Box(Modifier.tap(run = a.run).heightIn(46.dp), Alignment.Center) { Txt(a.title, type(14.5, Suite.EXTRABOLD, color = Hue.canvas)) } }
            }
        }
    }
}

/** 도는 동그라미 */
@Composable
fun Busy(modifier: Modifier = Modifier, size: Int = 22, color: Color = Hue.sub) {
    androidx.compose.material3.CircularProgressIndicator(modifier.size(size.dp), color, 2.5.dp, Color.Transparent)
}
/** 기억하기의 표시. 휴대폰마다 다른 글자 대신 그림을 쓴다 */
@Composable fun Star(size: Number, color: Color, modifier: Modifier = Modifier) = Icon(Icons.spark, size, modifier, color)
