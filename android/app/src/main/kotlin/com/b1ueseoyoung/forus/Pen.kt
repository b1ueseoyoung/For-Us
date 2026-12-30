package com.b1ueseoyoung.forus

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.BlendMode
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Path
import android.graphics.PathEffect
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import com.b1ueseoyoung.forus.core.RGB
import com.b1ueseoyoung.forus.core.cut
import com.b1ueseoyoung.forus.core.letters
import java.util.Locale
import kotlin.math.PI
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * 계절 리포트를 그리는 도구. 가로는 늘 1080 이고 세로만 화면을 따른다.
 * 그림은 시각 t(밀리초)만으로 정해지므로 화면과 공유할 그림이 같은 코드를 쓴다
 */
object Paint {
    const val W = 1080.0
    const val X = 84.0
    const val IN = 912.0
    const val C = 540.0
    const val TAU = PI * 2
    val INK = RGB(0x15161A)
    val NIGHT = RGB(0x111216)
    val WHITE = RGB(0xFFFFFF)
    val DARK = INK.solid
    const val PALE = -1

    fun clamp(v: Double, a: Double = 0.0, b: Double = 1.0): Double = min(b, max(a, v))
    fun mix(a: Double, b: Double, p: Double): Double = a + (b - a) * p
    /** at 부터 ms 동안 0 에서 1 로 */
    fun on(t: Double, at: Double, ms: Double): Double = clamp((t - at) / ms)
    fun on(t: Double, at: Int, ms: Int): Double = clamp((t - at) / ms)
    fun on(t: Double, at: Double, ms: Int): Double = clamp((t - at) / ms)
    fun land(p: Double): Double = 1 - (1 - p).pow(4)
    fun both(p: Double): Double = if (p < 0.5) 8 * p.pow(4) else 1 - (2 - 2 * p).pow(4) / 2
    fun pop(p: Double): Double = if (p <= 0) 0.0 else 1 + 2.7 * (p - 1).pow(3) + 1.7 * (p - 1).pow(2)
    /** 번호마다 늘 같은 값이 나오는 난수 */
    fun rnd(i: Int, k: Double = 1.0): Double { val v = sin(i * 127.1 + k * 311.7) * 43758.5453; return v - floor(v) }
    fun num(n: Int): String = String.format(Locale.KOREA, "%,d", n)
}

val RGB.solid: Int get() = value or (0xFF shl 24)
/** 투명하게 만든 색 */
fun Int.dim(p: Double): Int = (this and 0xFFFFFF) or (((this ushr 24) * Paint.clamp(p)).roundToInt() shl 24)
fun pic(x: Double, y: Double, w: Double, h: Double) = RectF(x.toFloat(), y.toFloat(), (x + w).toFloat(), (y + h).toFloat())
fun Path.to(x: Double, y: Double) = lineTo(x.toFloat(), y.toFloat())
fun Path.from(x: Double, y: Double) = moveTo(x.toFloat(), y.toFloat())
fun Path.bend(cx: Double, cy: Double, x: Double, y: Double) = quadTo(cx.toFloat(), cy.toFloat(), x.toFloat(), y.toFloat())
/** 보이는 글자 하나씩 */
val String.each: List<String> get() { val out = mutableListOf<String>(); var left = this; while (left.isNotEmpty()) { val c = left.cut(1).ifEmpty { left }; out += c; left = left.drop(c.length) }; return out }

class Pen(context: Context) {
    enum class Side { LEFT, CENTER, RIGHT }
    lateinit var c: Canvas
    /** 지금부터 그리는 것의 진하기 */
    var show = 1.0
    private val faces = listOf(R.font.suite_medium, R.font.suite_semibold, R.font.suite_bold, R.font.suite_extrabold, R.font.suite_heavy).map { context.resources.getFont(it) }
    private val area = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG)
    private val edge = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply { style = android.graphics.Paint.Style.STROKE; strokeCap = android.graphics.Paint.Cap.ROUND; strokeJoin = android.graphics.Paint.Join.ROUND }
    private val film = android.graphics.Paint(android.graphics.Paint.FILTER_BITMAP_FLAG or android.graphics.Paint.ANTI_ALIAS_FLAG)
    private val word = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG or android.graphics.Paint.SUBPIXEL_TEXT_FLAG or android.graphics.Paint.LINEAR_TEXT_FLAG)

    /** 안에서 옮기고 자르고 옅게 한 것은 끝나면 되돌린다 */
    inline fun layer(k: Double = 1.0, draw: Pen.() -> Unit) {
        val n = c.save(); val old = show
        show *= k; draw(); show = old
        c.restoreToCount(n)
    }
    fun move(x: Double, y: Double) = c.translate(x.toFloat(), y.toFloat())
    fun turn(rad: Double) = c.rotate(Math.toDegrees(rad).toFloat())
    fun grow(k: Double) = c.scale(k.toFloat(), k.toFloat())
    fun clip(p: Path) { c.clipPath(p) }
    fun clip(r: RectF) { c.clipRect(r) }

    private fun android.graphics.Paint.set(color: Int): android.graphics.Paint { this.color = color.dim(show); return this }
    fun fill(p: Path, color: Int) { c.drawPath(p, area.set(color)) }
    fun fill(p: Path, color: RGB) = fill(p, color.solid)
    fun fill(r: RectF, color: Int) { c.drawRect(r, area.set(color)) }
    fun fill(r: RectF, color: RGB) = fill(r, color.solid)
    fun dot(x: Double, y: Double, r: Double, color: Int) { if (r > 0) c.drawCircle(x.toFloat(), y.toFloat(), r.toFloat(), area.set(color)) }
    fun dot(x: Double, y: Double, r: Double, color: RGB) = dot(x, y, r, color.solid)
    fun ring(x: Double, y: Double, r: Double, color: Int, width: Double) { edge.strokeWidth = width.toFloat(); c.drawCircle(x.toFloat(), y.toFloat(), r.toFloat(), edge.set(color)) }
    fun line(p: Path, color: Int, width: Double, dash: PathEffect? = null) { edge.strokeWidth = width.toFloat(); edge.pathEffect = dash; c.drawPath(p, edge.set(color)); edge.pathEffect = null }
    fun line(p: Path, color: RGB, width: Double) = line(p, color.solid, width)
    /** 단위 크기로 그려 둔 모양을 돌리고 키워서 놓는다 */
    fun shape(p: Path, x: Double, y: Double, r: Double, spin: Double, color: Int) { if (r > 0) layer { move(x, y); turn(spin); grow(r); fill(p, color) } }
    fun shape(p: Path, x: Double, y: Double, r: Double, spin: Double, color: RGB) = shape(p, x, y, r, spin, color.solid)
    fun fill(p: Path, look: Shader, mode: BlendMode? = null) { area.set(Paint.DARK); area.shader = look; area.blendMode = mode; c.drawPath(p, area); area.shader = null; area.blendMode = null }
    fun fill(r: RectF, look: Shader, mode: BlendMode? = null) { area.set(Paint.DARK); area.shader = look; area.blendMode = mode; c.drawRect(r, area); area.shader = null; area.blendMode = null }
    fun fill(p: Path, color: Int, mode: BlendMode) { area.blendMode = mode; fill(p, color); area.blendMode = null }
    /** 그림자를 드리운 모양 */
    fun cast(p: Path, color: Int, shade: Int, soft: Double, dx: Double, dy: Double) { area.setShadowLayer(soft.toFloat(), dx.toFloat(), dy.toFloat(), shade.dim(show)); fill(p, color); area.clearShadowLayer() }

    // MARK: 글자. y 는 글자의 밑줄이다

    private fun style(size: Double, weight: Suite): android.graphics.Paint = word.apply { typeface = faces[weight.ordinal]; textSize = size.toFloat(); letterSpacing = if (weight >= Suite.EXTRABOLD) -0.055f else -0.035f }
    fun width(s: String, size: Double, weight: Suite = Suite.HEAVY): Double = style(size, weight).measureText(s).toDouble()
    /** 너비 안에 들어가는 크기. big 보다 커지지는 않는다 */
    fun fit(s: String, most: Double, big: Double, weight: Suite = Suite.HEAVY): Double { val w = width(s, big, weight); return if (w > most) big * most / w else big }
    fun put(s: String, x: Double, y: Double, size: Double, color: Int, weight: Suite = Suite.HEAVY, side: Side = Side.LEFT) {
        val p = style(size, weight).set(color)
        val x0 = when (side) { Side.LEFT -> x; Side.CENTER -> x - p.measureText(s) / 2; Side.RIGHT -> x - p.measureText(s) }
        c.drawText(s, x0.toFloat(), y.toFloat(), p)
    }
    fun put(s: String, x: Double, y: Double, size: Double, color: RGB, weight: Suite = Suite.HEAVY, side: Side = Side.LEFT) = put(s, x, y, size, color.solid, weight, side)
    /** 넘치면 끝을 줄인다 */
    fun cut(s: String, most: Double, size: Double, weight: Suite): String {
        if (width(s, size, weight) <= most) return s
        var t = s
        while (t.isNotEmpty() && width("$t…", size, weight) > most) t = t.cut(t.letters - 1)
        return t.trim() + "…"
    }
    fun wrap(s: String, most: Double, limit: Int, size: Double, weight: Suite): List<String> {
        val lines = mutableListOf<String>()
        var row = ""
        for (w in s.split(Regex("\\s+")).filter { it.isNotEmpty() }) {
            if (row.isNotEmpty() && width(row + w, size, weight) > most) { lines += row.trim(); row = "" }
            row += "$w "
        }
        lines += row.trim()
        val all = if (lines.size > limit) lines.take(limit - 1) + lines.drop(limit - 1).joinToString(" ") else lines
        return all.map { cut(it, most, size, weight) }
    }

    /** 사진을 칸에 가득 채운다 */
    fun cover(b: Bitmap, r: RectF) = layer {
        clip(r)
        val k = max(r.width() / b.width, r.height() / b.height)
        val w = b.width * k / 2; val h = b.height * k / 2
        film.alpha = (255 * Paint.clamp(show)).roundToInt()
        c.drawBitmap(b, null, RectF(r.centerX() - w, r.centerY() - h, r.centerX() + w, r.centerY() + h), film)
    }
    fun multiply(b: Bitmap, r: RectF, k: Double) { film.alpha = (255 * Paint.clamp(show * k)).roundToInt(); film.blendMode = BlendMode.MULTIPLY; c.drawBitmap(b, null, r, film); film.blendMode = null }
    /** 가운데에서 번지는 빛 */
    fun glow(x: Double, y: Double, r: Double, color: RGB, all: RectF) = fill(all, Shades.round(x, y, 20.0, r, color.solid, color.solid.dim(0.0)))
}

object Shades {
    fun down(h: Double, vararg stops: Pair<Double, Int>) = LinearGradient(0f, 0f, 0f, h.toFloat(), stops.map { it.second }.toIntArray(), stops.map { it.first.toFloat() }.toFloatArray(), Shader.TileMode.CLAMP)
    fun slant(w: Double, h: Double, a: Int, b: Int) = LinearGradient(0f, 0f, w.toFloat(), h.toFloat(), a, b, Shader.TileMode.CLAMP)
    fun round(x: Double, y: Double, r0: Double, r1: Double, a: Int, b: Int) = RadialGradient(x.toFloat(), y.toFloat(), r1.toFloat(), intArrayOf(a, b), floatArrayOf((r0 / r1).toFloat(), 1f), Shader.TileMode.CLAMP)
    fun tile(b: Bitmap) = BitmapShader(b, Shader.TileMode.REPEAT, Shader.TileMode.REPEAT)
}

/** 단위 크기로 그려 둔 모양들 */
object Shapes {
    val petal = curve(0.0, -0.82, 0.14, -1.0, 0.72, -0.92, 0.7, -0.2, 0.66, 0.4, 0.26, 0.8, 0.0, 1.0, -0.26, 0.8, -0.66, 0.4, -0.7, -0.2, -0.72, -0.92, -0.14, -1.0, 0.0, -0.82)
    val leaf = curve(0.0, -1.0, 0.5, -0.66, 0.74, -0.12, 0.56, 0.34, 0.42, 0.7, 0.16, 0.84, 0.0, 1.0, -0.16, 0.84, -0.42, 0.7, -0.56, 0.34, -0.74, -0.12, -0.5, -0.66, 0.0, -1.0)
    val blossom: Path = circle(0.0, 0.0, 0.34).apply {
        for (i in 0 until 5) op(Path().also { petal.transform(Matrix().apply { postScale(0.5f, 0.5f); postTranslate(0f, -0.52f); postRotate(i * 72f) }, it) }, Path.Op.UNION)
    }
    /** 첫 점에서 시작해 세 점씩 굽은 선으로 잇는다 */
    private fun curve(vararg v: Double): Path = Path().apply {
        val q = v.map { it.toFloat() }
        moveTo(q[0], q[1])
        for (i in 2 until q.size step 6) cubicTo(q[i], q[i + 1], q[i + 2], q[i + 3], q[i + 4], q[i + 5])
        close()
    }
    fun circle(x: Double, y: Double, r: Double): Path = Path().apply { addCircle(x.toFloat(), y.toFloat(), max(0.0, r).toFloat(), Path.Direction.CW) }
    fun round(r: RectF, k: Double): Path = Path().apply { addRoundRect(r, k.toFloat(), k.toFloat(), Path.Direction.CW) }
    /** 모양을 돌리고 키워서 제자리에 놓는다 */
    fun set(p: Path, x: Double, y: Double, r: Double, spin: Double = 0.0): Path = Path().also { p.transform(Matrix().apply { postScale(r.toFloat(), r.toFloat()); postRotate(Math.toDegrees(spin).toFloat()); postTranslate(x.toFloat(), y.toFloat()) }, it) }
    /** 채팅과 같은 말풍선. 말한 쪽 위 모서리만 뾰족하다 */
    fun bubble(r: RectF, mine: Boolean, k: Double = r.height() * 0.42): Path {
        val c = k.toFloat(); val l = if (mine) c else c / 4; val m = if (mine) c / 4 else c
        return Path().apply { addRoundRect(r, floatArrayOf(l, l, m, m, c, c, c, c), Path.Direction.CW) }
    }
    /** 고리의 한 조각 */
    fun slice(x: Double, y: Double, r0: Double, r1: Double, a: Double, half: Double): Path = Path().apply {
        val from = Math.toDegrees(a - half).toFloat(); val span = Math.toDegrees(half * 2).toFloat()
        arcTo(pic(x - r1, y - r1, r1 * 2, r1 * 2), from, span, true); arcTo(pic(x - r0, y - r0, r0 * 2, r0 * 2), from + span, -span); close()
    }
}

/** 한 번 만들어 두고 쓰는 무늬 */
object Texture {
    /** 종이 결 */
    val grain: Bitmap by lazy { Bitmap.createBitmap(IntArray(25600) { i -> val g = (Paint.rnd(i, 11.0) * 255).roundToInt(); (13 shl 24) or (g shl 16) or (g shl 8) or g }, 160, 160, Bitmap.Config.ARGB_8888) }
    /** 창살 사이로 들어온 빛 */
    val window: Bitmap by lazy {
        val w = 486; val h = 864
        val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        Canvas(b).apply {
            scale(9f, 9f); drawColor(Color)
            val hole = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply { blendMode = BlendMode.CLEAR }
            listOf(6f to 2f, 27f to -3f, 1f to 37f, 22f to 32f, -4f to 72f, 17f to 67f).forEach { (x, y) -> drawPath(Path().apply { moveTo(x, y + 5); lineTo(x + 18, y); lineTo(x + 14, y + 30); lineTo(x - 4, y + 35); close() }, hole) }
        }
        val px = IntArray(w * h); b.getPixels(px, 0, w, 0, 0, w, h)
        for (i in px.indices) px[i] = (px[i] and (0xFF shl 24)) or (Color and 0xFFFFFF) // 투명한 곳도 같은 색이어야 가장자리가 검게 번지지 않는다
        blur(px, w, h, 7.0)
        Bitmap.createBitmap(px, w, h, Bitmap.Config.ARGB_8888)
    }
    private const val Color = -0x94A5AE // 0xFF6B5A52
}

/** 화면 비율에 맞춰 잘라 흐리게 만든다 */
fun Bitmap.soft(tall: Double): Bitmap {
    val w = 270; val h = (w * tall).roundToInt()
    val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val k = max(w / width.toFloat(), h / height.toFloat()); val iw = width * k / 2; val ih = height * k / 2
    Canvas(b).drawBitmap(this, null, RectF(w / 2f - iw, h / 2f - ih, w / 2f + iw, h / 2f + ih), android.graphics.Paint(android.graphics.Paint.FILTER_BITMAP_FLAG))
    val px = IntArray(w * h); b.getPixels(px, 0, w, 0, 0, w, h); blur(px, w, h, 11.0)
    return Bitmap.createBitmap(px, w, h, Bitmap.Config.ARGB_8888)
}
/** 둘레의 평균을 세 번 내면 고르게 흐려진다 */
private fun blur(px: IntArray, w: Int, h: Int, sigma: Double) {
    val r = ((sqrt(4 * sigma * sigma + 1) - 1) / 2).roundToInt().coerceAtLeast(1)
    val d = 2 * r + 1
    val row = IntArray(max(w, h))
    val s = IntArray(4)
    fun add(v: Int, k: Int) { s[0] += k * (v ushr 24); s[1] += k * (v shr 16 and 255); s[2] += k * (v shr 8 and 255); s[3] += k * (v and 255) }
    fun run(at: Int, step: Int, n: Int) {
        for (i in 0 until n) row[i] = px[at + i * step]
        s.fill(0)
        for (i in -r..r) add(row[i.coerceIn(0, n - 1)], 1)
        for (i in 0 until n) {
            px[at + i * step] = (s[0] / d shl 24) or (s[1] / d shl 16) or (s[2] / d shl 8) or (s[3] / d)
            add(row[(i + r + 1).coerceAtMost(n - 1)], 1); add(row[(i - r).coerceAtLeast(0)], -1)
        }
    }
    repeat(3) { for (y in 0 until h) run(y * w, 1, w); for (x in 0 until w) run(x, w, h) }
}
