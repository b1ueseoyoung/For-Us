package com.b1ueseoyoung.forus

import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.intl.LocaleList
import androidx.compose.ui.text.style.LineBreak
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.b1ueseoyoung.forus.core.Dates
import com.b1ueseoyoung.forus.core.RGB
import com.b1ueseoyoung.forus.core.Tint
import com.b1ueseoyoung.forus.core.day
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

val RGB.c: Color get() = Color(r.toFloat(), g.toFloat(), b.toFloat())

/** 화면 바탕의 색. 밝은 화면과 어두운 화면이 따로 있다 */
@Immutable
class Palette(val dark: Boolean) {
    val canvas = if (dark) Color.Black else Color.White
    val field = Color(if (dark) 0xFF1C1C1E else 0xFFF3F3F1)
    val ink = Color(if (dark) 0xFFF5F5F7 else 0xFF15161A)
    val sub = Color(if (dark) 0xFF97999F else 0xFF6C6E74)
    val raised = Color(if (dark) 0xFF29292C else 0xFFFFFFFF)
    val sheet = Color(if (dark) 0xFF141416 else 0xFFFFFFFF)
    val paper = Color(if (dark) 0xFF26262A else 0xFFFBFAF5)
    val hairline = if (dark) Color.White.copy(alpha = 0.11f) else Color(0xFF15161A).copy(alpha = 0.09f)
}
val LocalPalette = staticCompositionLocalOf { Palette(false) }

object Hue {
    val canvas: Color @Composable @ReadOnlyComposable get() = LocalPalette.current.canvas
    val field: Color @Composable @ReadOnlyComposable get() = LocalPalette.current.field
    val ink: Color @Composable @ReadOnlyComposable get() = LocalPalette.current.ink
    val sub: Color @Composable @ReadOnlyComposable get() = LocalPalette.current.sub
    val raised: Color @Composable @ReadOnlyComposable get() = LocalPalette.current.raised
    val sheet: Color @Composable @ReadOnlyComposable get() = LocalPalette.current.sheet
    val paper: Color @Composable @ReadOnlyComposable get() = LocalPalette.current.paper
    val hairline: Color @Composable @ReadOnlyComposable get() = LocalPalette.current.hairline
    /** 우리 색 위에 놓는 글자. 화면 모드와 상관없이 어둡다 */
    val on = Color(0xFF15161A)
}

/** 이 휴대폰에서 본 두 사람의 색과, 둘이 만난 우리 색 */
@Immutable
data class Tone(val me: Tint, val you: Tint, val dark: Boolean) {
    private val other = you.beside(me)
    private val mix = Tint.ours(me, you)
    val mine = me.fill.c
    val yours = other.fill.c
    val ours = mix.fill.c
    val oursDeep = (if (dark) mix.fill else mix.deep).c
    /** 내 색과 상대의 색 위에 놓는 글자 */
    val myInk = me.fill.ink.c
    val yourInk = other.fill.ink.c
    private val myLine = (if (dark) me.lit else me.deep).c
    private val yourLine = (if (dark) other.lit else other.deep).c
    fun bubble(isMine: Boolean) = if (isMine) mine else yours
    fun ink(isMine: Boolean) = if (isMine) myInk else yourInk
    /** 회색 판 위에 긋는 선. 말풍선 색 그대로는 밝은 화면에서 묻힌다 */
    fun line(isMine: Boolean) = if (isMine) myLine else yourLine
}
val LocalTone = compositionLocalOf { Tone(Tint.APRICOT, Tint.LILAC, false) }
val tone: Tone @Composable @ReadOnlyComposable get() = LocalTone.current

/** 다른 화면에 가려져 있다. 그동안은 움직임을 멈추고, 온 말을 읽은 것으로 치지 않는다 */
val LocalCovered = compositionLocalOf { false }
/** 휴대폰 설정에서 움직임을 껐다 */
val LocalCalm = staticCompositionLocalOf { false }

// MARK: 글자

enum class Suite(val w: FontWeight) { MEDIUM(FontWeight.W500), SEMIBOLD(FontWeight.W600), BOLD(FontWeight.W700), EXTRABOLD(FontWeight.W800), HEAVY(FontWeight.W900) }
val SUITE = FontFamily(
    Font(R.font.suite_medium, FontWeight.W500), Font(R.font.suite_semibold, FontWeight.W600), Font(R.font.suite_bold, FontWeight.W700),
    Font(R.font.suite_extrabold, FontWeight.W800), Font(R.font.suite_heavy, FontWeight.W900),
)
val LocalInk = compositionLocalOf { Color.Unspecified }
@Composable fun Ink(color: Color, content: @Composable () -> Unit) = CompositionLocalProvider(LocalInk provides color, content = content)

/** 시제품의 글꼴 단위 그대로: 크기, 굵기, 자간(em). gap 은 줄 사이에 더 띄울 만큼 */
@Composable
fun type(size: Number, weight: Suite = Suite.MEDIUM, em: Double = -0.02, gap: Number = 0, digits: Boolean = false, color: Color = Color.Unspecified, align: TextAlign = TextAlign.Unspecified): TextStyle {
    val ink = LocalInk.current
    val base = Hue.ink
    return TextStyle(
        localeList = LocaleList("ko"), color = if (color != Color.Unspecified) color else if (ink != Color.Unspecified) ink else base,
        fontSize = size.toFloat().sp, fontFamily = SUITE, fontWeight = weight.w, letterSpacing = em.em, lineHeight = (1.25f + gap.toFloat() / size.toFloat()).em, textAlign = align,
        fontFeatureSettings = if (digits) "tnum" else null, platformStyle = PlatformTextStyle(includeFontPadding = false),
        lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.None),
        lineBreak = LineBreak(LineBreak.Strategy.Simple, LineBreak.Strictness.Strict, LineBreak.WordBreak.Phrase), // 낱말 중간에서 줄을 바꾸지 않는다
    )
}
/** least 가 1 보다 작으면 자리가 모자랄 때 그만큼까지 줄어든다 */
@Composable
fun Txt(text: String, style: TextStyle, modifier: Modifier = Modifier, lines: Int = Int.MAX_VALUE, least: Float = 1f) {
    if (least < 1f) BasicText(text, modifier, style, maxLines = lines, overflow = TextOverflow.Ellipsis, autoSize = TextAutoSize.StepBased(minFontSize = style.fontSize * least, maxFontSize = style.fontSize, stepSize = 0.25.sp))
    else BasicText(text, modifier, style, maxLines = lines, overflow = TextOverflow.Ellipsis)
}

// MARK: 움직임

private val soft = CubicBezierEasing(0f, 0f, 0.58f, 1f)
/** 기획서의 스프링. 전송과 꾹 누르기가 함께 쓴다 */
fun <T> forus(): FiniteAnimationSpec<T> = spring(dampingRatio = 0.78f, stiffness = 385f)
fun <T> ease(ms: Int): FiniteAnimationSpec<T> = tween(ms, easing = soft)

/** 누르면 살짝 들어간다 */
fun Modifier.tap(enabled: Boolean = true, label: String? = null, role: Role? = Role.Button, sink: Boolean = true, run: () -> Unit): Modifier = composed {
    val touch = remember { MutableInteractionSource() }
    val down by touch.collectIsPressedAsState()
    val k by animateFloatAsState(if (down && sink) 0.97f else 1f, ease(150), label = "press")
    graphicsLayer { scaleX = k; scaleY = k }.clickable(touch, null, enabled, label, role, run)
}
/** 뒤에 있는 것이 눌리지 않게 막는다 */
fun Modifier.wall(): Modifier = pointerInput(Unit) {}
/** 다른 화면에 덮인 동안에는 화면을 읽어 주는 기능도 읽지 않는다 */
fun Modifier.mute(on: Boolean): Modifier = if (on) clearAndSetSemantics {} else this

// MARK: 그림

object Icons {
    private fun make(d: String, width: Float = 1.9f): ImageVector = ImageVector.Builder(defaultWidth = 24.dp, defaultHeight = 24.dp, viewportWidth = 24f, viewportHeight = 24f)
        .addPath(addPathNodes(d), stroke = SolidColor(Color.Black), strokeLineWidth = width, strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round).build()
    private fun solid(d: String): ImageVector = ImageVector.Builder(defaultWidth = 24.dp, defaultHeight = 24.dp, viewportWidth = 24f, viewportHeight = 24f).addPath(addPathNodes(d), fill = SolidColor(Color.Black)).build()
    private fun dot(x: Double, y: Double, r: Double) = "M${x - r} ${y}a$r $r 0 1 0 ${2 * r} 0a$r $r 0 1 0 ${-2 * r} 0"

    val photo = make("M7 5h10a3.5 3.5 0 0 1 3.5 3.5v7a3.5 3.5 0 0 1-3.5 3.5H7a3.5 3.5 0 0 1-3.5-3.5v-7A3.5 3.5 0 0 1 7 5z M5 17.2 9.5 13l3 2.5L16 12l4.2 4.2 " + dot(9.0, 10.0, 1.4))
    val dice = make("M8 4h8a4 4 0 0 1 4 4v8a4 4 0 0 1-4 4H8a4 4 0 0 1-4-4V8a4 4 0 0 1 4-4z " + dot(8.7, 8.7, 0.35) + dot(15.3, 8.7, 0.35) + dot(12.0, 12.0, 0.35) + dot(8.7, 15.3, 0.35) + dot(15.3, 15.3, 0.35))
    val spark = solid("M12 3c.7 5 3.7 8.2 9 9-5.3.8-8.3 4-9 9-.7-5-3.7-8.2-9-9 5.3-.8 8.3-4 9-9z")
    val calendar = make("M7.5 5.5h9A3.5 3.5 0 0 1 20 9v7.5a3.5 3.5 0 0 1-3.5 3.5h-9A3.5 3.5 0 0 1 4 16.5V9a3.5 3.5 0 0 1 3.5-3.5z M4 10.5h16 M8.5 3.5v4 M15.5 3.5v4")
    val calendarAdd = make("M20 11V9a3.5 3.5 0 0 0-3.5-3.5h-9A3.5 3.5 0 0 0 4 9v7.5A3.5 3.5 0 0 0 7.5 20H12 M4 10.5h16 M8.5 3.5v4 M15.5 3.5v4 M18 15v6 M15 18h6")
    val map = make("M9 4.5 4 6.7v12.8l5-2.2 6 2.2 5-2.2V4.5l-5 2.2-6-2.2z M9 4.5v12.8 M15 6.7v12.8")
    val close = make("M6 6l12 12M18 6 6 18", 2.4f)
    val next = make("m9 5 7 7-7 7", 2.3f)
    val back = make("m15 4.5-7.5 7.5 7.5 7.5", 2.3f)
    val plus = make("M12 5v14M5 12h14", 3f)
    val up = make("M12 19V5M6 11l6-6 6 6", 2.6f)
    val check = make("m5 12.5 4.7 4.7L19.200 7.500", 2.6f)
    val copy = make("M11.5 8.5h5.500a3 3 0 0 1 3 3V17a3 3 0 0 1-3 3h-5.500a3 3 0 0 1-3-3v-5.500a3 3 0 0 1 3-3z M15.500 8.500V7a3 3 0 0 0-3-3H7a3 3 0 0 0-3 3v5.500a3 3 0 0 0 3 3h1.500")
    val bookmark = make("M7.500 3.800h9A1.700 1.700 0 0 1 18.200 5.500v14.700L12 16l-6.200 4.200V5.500a1.700 1.700 0 0 1 1.700-1.700z")
    val bubble = make("M12 4c5 0 8.500 3.100 8.500 7.200S17 18.400 12 18.400c-.9 0-1.800-.1-2.600-.3L5.300 20l.6-3.500c-1.500-1.300-2.400-3.200-2.400-5.300C3.500 7.100 7 4 12 4z")
    val pencil = make("M4.500 19.500l1-4.300L15.800 4.900a2 2 0 0 1 2.800 0l.5.5a2 2 0 0 1 0 2.800L8.800 18.500l-4.300 1z M14 6.700l3.300 3.300")
    val trash = make("M4.500 7h15M9.500 7V4.500h5V7M6.500 7l.9 12.500h9.200L17.500 7")
    val flag = make("M6 20.500V4.500 M6 5c4-2.200 8 2.200 12.500 0v9c-4.500 2.200-8.500-2.200-12.500 0")
    val save = make("M12 4v11 M7.500 10.800 12 15.300l4.500-4.500 M5 19.500h14")
    val share = make(dot(17.5, 5.8, 2.4) + dot(6.5, 12.0, 2.4) + dot(17.5, 18.2, 2.4) + "M8.700 10.800l6.700-3.800 M8.700 13.200l6.700 3.800")
}
@Composable
fun Icon(icon: ImageVector, size: Number, modifier: Modifier = Modifier, color: Color = LocalInk.current) {
    Image(icon, null, modifier.size(size.toFloat().dp), colorFilter = ColorFilter.tint(if (color == Color.Unspecified) Hue.ink else color))
}

/** 두 사람의 색이 겹치면 우리 색이 된다. 로고와 가입 화면에서 같은 그림을 쓴다 */
@Composable
fun Rings(modifier: Modifier = Modifier, waiting: Boolean = false) {
    val t = tone
    val sub = Hue.sub
    Canvas(modifier.aspectRatio(1.6f)) {
        val k = size.width / 160
        val l = Path().apply { addOval(Rect(0f, 0f, 100 * k, 100 * k)) }
        val r = Path().apply { addOval(Rect(60 * k, 0f, 160 * k, 100 * k)) }
        if (waiting) drawCircle(sub, 49 * k, Offset(50 * k, 50 * k), style = Stroke(1.6f * k, pathEffect = PathEffect.dashPathEffect(floatArrayOf(5 * k, 5 * k)))) else drawPath(l, t.yours)
        drawPath(r, t.mine)
        if (!waiting) drawPath(Path().apply { op(l, r, PathOperation.Intersect) }, t.ours)
    }
}

@Composable
fun Avatar(name: String, color: Color, size: Number, ink: Color = Hue.on, modifier: Modifier = Modifier) {
    val s = size.toFloat()
    Box(modifier.size(s.dp).background(color, CircleShape).clearAndSetSemantics {}, Alignment.Center) { Txt(name.take(1), type(s * 0.4f, Suite.EXTRABOLD, color = ink), lines = 1) }
}

/** 날짜와 시간을 화면에 적는 말 */
object Say {
    private fun make(f: String) = DateTimeFormatter.ofPattern(f, Locale.KOREAN)
    private val clockF = make("a h:mm")
    private val dayF = make("M월 d일 EEEE")
    private val shortF = make("M월 d일")
    private val weekF = make("EEEE")
    private val week1F = make("EEE")
    private val fullF = make("yyyy년 M월 d일")
    fun clock(d: Instant): String = clockF.format(d.atZone(ZoneId.systemDefault()))
    fun clock(t: LocalTime): String = clockF.format(t)
    fun day(d: LocalDate): String = dayF.format(d)
    fun day(d: Instant): String = day(d.day())
    fun short(d: LocalDate): String = shortF.format(d)
    fun short(d: Instant): String = short(d.day())
    fun weekday(d: LocalDate): String = weekF.format(d)
    fun week1(d: LocalDate): String = week1F.format(d)
    fun full(d: LocalDate): String = fullF.format(d)
    fun soon(days: Int): String = if (days == 0) "오늘" else "${days}일 남음"
    fun left(d: LocalDate, now: LocalDate = LocalDate.now()): Int = Dates.count(now, d) - 1
    fun left(d: Instant): Int = left(d.day())
    fun title(at: Instant): String { val d = at.day(); return when (left(d)) { 0 -> "오늘, " + day(d); -1 -> "어제, " + day(d); else -> day(d) } }
    fun stamp(at: Instant): String { val d = at.day(); return when (left(d)) { 0 -> "오늘"; -1 -> "어제"; in -6..-2 -> weekday(d); else -> day(d) } }
}
