package com.b1ueseoyoung.forus.core

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cbrt
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * 사람마다 고르는 색. fill 은 말풍선, deep 은 흰 바탕 위의 글자와 아이콘,
 * wash 는 어두운 글자를 얹는 넓은 바탕, lit 은 밤처럼 어두운 바탕에 놓는 색. 어두운 두 색만 옅게 풀거나 밝힌다
 */
@Serializable
enum class Tint(val label: String, val fill: RGB, val deep: RGB, wash: RGB? = null, lit: RGB? = null) {
    @SerialName("apricot") APRICOT("살구", RGB(0xFFBA90), RGB(0xAD4A14)),
    @SerialName("lilac") LILAC("라일락", RGB(0xCDB7FF), RGB(0x6F45C6)),
    @SerialName("sky") SKY("하늘", RGB(0x8CC6FF), RGB(0x1767C2)),
    @SerialName("lime") LIME("연두", RGB(0xC3E66A), RGB(0x526E08)),
    @SerialName("mint") MINT("민트", RGB(0x84E2C7), RGB(0x0C7460)),
    @SerialName("lemon") LEMON("레몬", RGB(0xFFDF57), RGB(0x7A6200)),
    @SerialName("navy") NAVY("딥 블루", RGB(0x2A4A9E), RGB(0x1F3A85), RGB(0x93A9E0), RGB(0x556EB1)),
    @SerialName("charcoal") CHARCOAL("차콜", RGB(0x474B55), RGB(0x343840), RGB(0xC6C9D0), RGB(0x6C6F77));

    val wash: RGB = wash ?: fill
    val lit: RGB = lit ?: fill
    /** 딥 블루와 차콜은 어두워서 위에 흰 글자를 얹는다 */
    val dark: Boolean = wash != null

    /** 화면과 리포트에서 한 사람을 나타내는 색들 */
    data class Look(val fill: RGB, val deep: RGB, val wash: RGB, val lit: RGB)
    val look: Look get() = Look(fill, deep, wash, lit)

    /** 옆 사람과 나란히 놓을 때의 색. 둘이 같은 색을 골랐으면 상대 쪽을 옅게 풀어서 누구 것인지 보이게 한다 */
    fun beside(me: Tint): Look {
        if (this != me) return look
        val white = RGB(0xFFFFFF)
        val pale = if (dark) wash else fill.toward(white, 0.55)
        return Look(pale, deep.toward(RGB(0), 0.4), if (dark) wash.toward(white, 0.55) else pale, pale)
    }

    data class Mix(val fill: RGB, val deep: RGB)
    companion object {
        /** 두 사람의 색이 만난 "우리 색". 순서를 바꿔도 같은 색이다 */
        fun ours(a: Tint, b: Tint): Mix {
            val p = a.fill.lch
            val q = b.fill.lch
            val ph = if (a == CHARCOAL) q.h else p.h // 차콜은 색감이 거의 없어서 상대의 색을 따른다
            val qh = if (b == CHARCOAL) ph else q.h
            var turn = qh - ph
            if (turn > 180) turn -= 360 else if (turn < -180) turn += 360
            val calm = 1 - 0.5 * max(0.0, abs(turn) - 115) / 65 // 색감이 서로 반대인 두 색은 가운데가 형광색으로 튀어서 그만큼 차분하게 낮춘다
            val l = if (a.dark || b.dark) 0.66 else (p.l + q.l) / 2 - 0.07
            val c = ((p.c + q.c) / 2 + 0.02) * calm
            val h = ph + turn / 2
            return Mix(RGB.lch(l, c, h), RGB.lch(0.47, c, h))
        }
    }
}

data class RGB(val r: Double, val g: Double, val b: Double) {
    constructor(hex: Int) : this((hex shr 16 and 255) / 255.0, (hex shr 8 and 255) / 255.0, (hex and 255) / 255.0)

    internal data class LCH(val l: Double, val c: Double, val h: Double)
    internal val lch: LCH
        get() {
            val (x, y, z) = Triple(linear(r), linear(g), linear(b))
            val l = cbrt(0.4122214708 * x + 0.5363325363 * y + 0.0514459929 * z)
            val m = cbrt(0.2119034982 * x + 0.6806995451 * y + 0.1073969566 * z)
            val s = cbrt(0.0883024619 * x + 0.2817188376 * y + 0.6299787005 * z)
            val a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
            val b2 = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
            return LCH(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, hypot(a, b2), atan2(b2, a) * 180 / PI)
        }

    /** 다른 색 쪽으로 p 만큼 다가간 색 */
    fun toward(o: RGB, p: Double) = RGB(r + (o.r - r) * p, g + (o.g - g) * p, b + (o.b - b) * p)
    /** 0xRRGGBB */
    val value: Int get() = ((r * 255).roundToInt() shl 16) or ((g * 255).roundToInt() shl 8) or (b * 255).roundToInt()
    val hex: String get() = "#%06x".format(value)
    /** 이 색 위에 얹을 글자색. 어두운 글자가 읽히지 않으면 흰 글자 */
    val ink: RGB get() { val dark = RGB(0x15161A); return if (dark.contrast(this) >= 4.5) dark else RGB(0xFFFFFF) }
    /** 두 색의 명암비 */
    fun contrast(o: RGB): Double = max(bright, o.bright) / min(bright, o.bright)
    private val bright: Double get() = 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b) + 0.05

    companion object {
        private fun linear(v: Double) = if (v <= 0.04045) v / 12.92 else ((v + 0.055) / 1.055).pow(2.4)
        private fun gamma(raw: Double): Double { val v = raw.coerceIn(0.0, 1.0); return if (v <= 0.0031308) 12.92 * v else 1.055 * v.pow(1 / 2.4) - 0.055 }
        /** OKLCH 에서. 화면이 낼 수 없는 값은 잘라 낸다 */
        internal fun lch(l: Double, c: Double, h: Double): RGB {
            val a = c * cos(h * PI / 180)
            val b = c * sin(h * PI / 180)
            val x = (l + 0.3963377774 * a + 0.2158037573 * b).pow(3)
            val y = (l - 0.1055613458 * a - 0.0638541728 * b).pow(3)
            val z = (l - 0.0894841775 * a - 1.2914855480 * b).pow(3)
            return RGB(gamma(4.0767416621 * x - 3.3077115913 * y + 0.2309699292 * z), gamma(-1.2684380046 * x + 2.6097574011 * y - 0.3413193965 * z), gamma(-0.0041960863 * x - 0.7034186147 * y + 1.7076147010 * z))
        }
    }
}
