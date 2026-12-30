package com.b1ueseoyoung.forus

import android.graphics.Bitmap
import android.graphics.Path
import android.graphics.RectF
import com.b1ueseoyoung.forus.Paint.C
import com.b1ueseoyoung.forus.Paint.DARK
import com.b1ueseoyoung.forus.Paint.IN
import com.b1ueseoyoung.forus.Paint.INK
import com.b1ueseoyoung.forus.Paint.PALE
import com.b1ueseoyoung.forus.Paint.TAU
import com.b1ueseoyoung.forus.Paint.W
import com.b1ueseoyoung.forus.Paint.WHITE
import com.b1ueseoyoung.forus.Paint.X
import com.b1ueseoyoung.forus.Paint.both
import com.b1ueseoyoung.forus.Paint.clamp
import com.b1ueseoyoung.forus.Paint.land
import com.b1ueseoyoung.forus.Paint.mix
import com.b1ueseoyoung.forus.Paint.on
import com.b1ueseoyoung.forus.Paint.pop
import com.b1ueseoyoung.forus.Paint.rnd
import com.b1ueseoyoung.forus.Pen.Side
import com.b1ueseoyoung.forus.core.RGB
import com.b1ueseoyoung.forus.core.Recap
import com.b1ueseoyoung.forus.core.Season
import com.b1ueseoyoung.forus.core.sum
import kotlin.math.PI
import kotlin.math.min
import kotlin.math.sin

/** 리포트의 장면이 읽는 것. 왼쪽은 상대, 오른쪽은 나 */
data class Stage(
    val left: Person, val right: Person, val ours: RGB, val together: String, val season: Season, val year: Int, val range: String,
    /** 앞의 것부터 크게 쓴다 */
    val photos: List<Bitmap> = emptyList(),
    val bits: List<Bit> = emptyList(),
    /** 맨 앞 사진의 제목과 설명 */
    val best: String = "", val bestNote: String = "",
    /** 사진마다 약속 이름과 날짜. 직접 올린 사진은 비어 있다 */
    val notes: List<Note> = emptyList(),
    val H: Double = 1920.0, val top: Double = 130.0, val bottom: Double = 1790.0,
    /** 남에게 보낼 그림. 내가 부르는 이름과 대화 내용은 뺀다 */
    val safe: Boolean = false,
    /** 오늘 하루만 담은 것, 공유할 때 넣을 것, 직접 적은 한 줄 */
    val today: Boolean = false, val show: Set<Part> = setOf(Part.TOPICS, Part.MOMENTS, Part.STATS), val line: String = "",
    /** 가로로 넓은 배너 */
    val wide: Boolean = false,
) {
    /** wash 는 어두운 글자를 얹는 넓은 바탕에 쓴다 */
    data class Person(val mine: Boolean, val name: String, val fill: RGB, val deep: RGB, val wash: RGB)
    /** 쌓이는 그림에 쓰는 말 한마디 */
    class Bit(val mine: Boolean, val text: String?, val photo: Bitmap?)
    class Note(val label: String = "", val date: String = "")

    val word: String get() = if (today) "오늘" else season.label
    val people: List<Person> = listOf(left, right)
    fun person(mine: Boolean): Person = if (mine) right else left
    val all: RectF = pic(0.0, 0.0, W, H)

    // MARK: 계절의 빛. 색은 모두 두 사람 색에서 나온다

    /** 밝은 바탕인 봄과 여름은 어두운 글자, 가을과 겨울은 흰 글자 */
    val light: Boolean = season.night
    val ink: Int = if (light) PALE else DARK
    val sub: Int = ink.dim(if (light) 0.72 else 0.62)
    val bg: RGB = bg(season, left.fill, right.fill, left.deep, right.deep)

    companion object {
        fun bg(season: Season, left: RGB, right: RGB, leftDeep: RGB, rightDeep: RGB): RGB = when (season) {
            Season.SPRING -> WHITE.toward(left.toward(right, 0.5), 0.22)
            Season.SUMMER -> WHITE
            Season.AUTUMN -> leftDeep.toward(rightDeep, 0.5).toward(RGB(0), 0.45)
            Season.WINTER -> Paint.NIGHT
        }
    }

    fun fill(g: Pen, c: RGB) = g.fill(if (wide) pic(-W, 0.0, W * 4, H) else all, c)

    /** 글자가 나타나는 법도 계절을 따른다: 봄은 돋아나고, 여름은 튀어 오르고, 가을은 흔들리며 떨어지고, 겨울은 내려앉는다 */
    fun rise(g: Pen, s: String, x: Double, y: Double, size: Double, color: Int, p: Double, weight: Suite = Suite.HEAVY, side: Side = Side.LEFT) {
        if (p <= 0) return
        if (p >= 1) return g.put(s, x, y, size, color, weight, side)
        if (season == Season.SPRING) return g.layer { clip(pic(0.0, y - size * 1.05, W, size * 1.38)); put(s, x, y + (1 - land(p)) * size * 1.35, size, color, weight, side) }
        val w = g.width(s, size, weight)
        val x0 = when (side) { Side.LEFT -> x; Side.CENTER -> x - w / 2; Side.RIGHT -> x - w }
        val lag = if (season == Season.WINTER) 1.4 else 0.9
        val each = s.each
        var head = ""
        each.forEachIndexed { i, ch ->
            val q = clamp(p * (1 + lag) - i.toDouble() / each.size * lag)
            val at = x0 + if (head.isEmpty()) 0.0 else g.width(head, size, weight)
            head += ch
            if (q == 0.0 || ch == " ") return@forEachIndexed
            val late = 1 - land(q)
            val dy = when (season) { Season.SUMMER -> (1 - pop(q)) * size * 0.8; Season.AUTUMN -> -late * size; else -> -late * size * 0.4 }
            g.layer(clamp(q * if (season == Season.WINTER) 1.2 else 3.0)) {
                move(at + size * 0.4, y + dy - size * 0.35)
                if (season == Season.AUTUMN) turn(late * if (i % 2 == 1) 0.7 else -0.7)
                put(ch, -size * 0.4, size * 0.35, size, color, weight)
            }
        }
    }
    /** 먼저 크게 묻고, 답이 나올 때 위로 올라가 작아진다 */
    fun ask(g: Pen, t: Double, lines: List<String>, color: Int, until: Int = 1500, from: Double = H * 0.4) {
        val p = both(on(t, until, 560)); val s = mix(112.0, 56.0, p); val y = mix(from, top + 44, p)
        lines.forEachIndexed { i, l -> rise(g, l, X, y + i * s * 1.24, s, color, on(t, 120 + i * 130, 800)) }
    }
    fun count(g: Pen, n: Int, all: Int, y: Double, color: Int, p: Double, unit: String = "개") {
        val s = g.fit(Paint.num(all) + unit, IN, 260.0)
        rise(g, Paint.num(n), X - 8, y, s, color, p); rise(g, unit, X + g.width(Paint.num(n), s) + 6, y, s * 0.42, color, p)
    }
    fun legend(g: Pen, y: Double, color: Int, k: Double, tail: String = "") {
        if (k <= 0) return
        g.layer(k) {
            var x = X
            for (q in people) { dot(x + 15, y - 14, 15.0, q.fill); put(q.name, x + 42, y, 40.0, color, Suite.BOLD); x += 82 + width(q.name, 40.0, Suite.BOLD) }
            if (tail.isNotEmpty()) put(tail, W - X, y, 34.0, sub, Suite.SEMIBOLD, Side.RIGHT)
        }
    }

    /** 물결이나 눈 언덕처럼 위쪽만 굽은 면 */
    fun hill(y: Double, amp: Double, len: Double, phase: Double, amp2: Double = 0.0): Path = Path().apply {
        val a = if (wide) -W else 0.0; val b = if (wide) W * 3 else W
        from(a, H + 50)
        var x = a
        while (x <= b) { to(x, y + sin(x / len * TAU + phase) * amp + sin(x / len * 14.3 + phase * 0.6) * amp2); x += 18 }
        to(b, H + 50); close()
    }
    /** 두 사람의 모양이 겹친 자리는 우리 색이거나, 우리 사진이다 */
    private fun overlap(g: Pen, a: Path, b: Path, img: Bitmap?, at: RectF, k: Double) {
        g.fill(a, left.fill); g.fill(b, right.fill)
        g.layer { clip(a); clip(b); fill(a, ours); if (img != null && k > 0) layer(k) { cover(img, at) } }
    }

    /** 공기: 봄은 꽃잎이 날리고, 여름은 물방울이 오르고, 가을은 잎이 구르고, 겨울은 눈이 내린다 */
    fun air(g: Pen, t: Double, n: Int, tint: Int? = null) {
        val span = H + 300
        val long = when (season) { Season.SPRING -> 9500.0; Season.SUMMER -> 7000.0; Season.AUTUMN -> 6500.0; Season.WINTER -> 12000.0 }
        for (i in 0 until n) {
            val v = 0.65 + rnd(i, 3.0) * 0.7
            val life = (t / long * v + rnd(i)).mod(1.0)
            val base = rnd(i, 2.0) * W
            val sway = sin(t / 900 * v + i * 2.1)
            val k = rnd(i, 4.0)
            val color = tint ?: when (i % 3) { 0 -> left.fill; 1 -> right.fill; else -> ours }.solid
            when (season) {
                Season.SUMMER -> g.ring(base + sway * 26, H + 150 - life * span, 9 + k * 22, tint ?: PALE.dim(0.75), 5.0)
                Season.WINTER -> g.dot(base + sway * 46, -150 + life * span, 5 + k * 11, tint ?: PALE.dim(0.45 + rnd(i, 5.0) * 0.5))
                Season.SPRING -> g.shape(Shapes.petal, (base + life * 420 + sway * 50 + W + 80).mod(W + 80) - 40, -150 + life * span, 13 + k * 13, t / 1300 * v + i, color)
                Season.AUTUMN -> g.shape(Shapes.leaf, base + sway * 130, -150 + life * span, 26 + k * 26, sway * 1.1 + i, color)
            }
        }
    }

    // MARK: 계절의 그림. 표지, 한마디, 요약, 배너에 함께 쓴다

    fun art(g: Pen, t: Double, cy: Double, r: Double, img: Bitmap?, k: Double = 1.0) {
        val p = pop(on(t, 0, 1500))
        when (season) {
            Season.SPRING -> { // 두 송이가 자라, 꽃잎 한 장씩이 마주 보고 겹친다
                val far = mix(700.0, r * 0.575, p); val turn = -PI / 2 + (1 - p) * 2.2 + sin(t / 2600) * 0.03; val s = r * (0.25 + 0.75 * clamp(p, 0.0, 1.1)) * (1 + sin(t / 1100) * 0.012)
                overlap(g, Shapes.set(Shapes.blossom, C - far, cy, s, -turn), Shapes.set(Shapes.blossom, C + far, cy, s, turn), img, pic(C - r * 0.52, cy - r * 0.52, r * 1.04, r * 1.04), k)
            }
            Season.SUMMER -> { // 해가 두 사람 색의 수평선에 걸린다
                fill(g, left.wash)
                val sun = mix(cy - 900, cy - r * 0.18, p) + sin(t / 1500) * 8
                g.dot(C, sun, r, WHITE); g.dot(C, sun, r * 0.94, ours)
                if (img != null && k > 0) g.layer(k) { clip(Shapes.circle(C, sun, r * 0.94)); cover(img, pic(C - r, sun - r, r * 2, r * 2)) }
                g.layer(0.86) { fill(hill(cy + r * 0.3, 26.0, 620.0, t / 700), ours) }
                g.fill(hill(cy + r * 0.5, 30.0, 780.0, -t / 900 + 2), right.wash)
            }
            Season.AUTUMN -> { // 잎 두 장이 흔들리며 내려와 포갠다
                val q = on(t, 0, 2100); val s = r * 1.16
                fun fall(side: Double, late: Int): Triple<Double, Double, Double> {
                    val u = land(on(t, late, 1900))
                    return Triple(C + side * r * 0.4 + sin(u * 10) * 260 * (1 - u) * side, mix(-r * 1.4, cy, u), side * 0.5 + sin(u * 8) * 1.4 * (1 - u) + sin(t / 1400 + side) * 0.02 * q)
                }
                val a = fall(-1.0, 0); val b = fall(1.0, 220)
                overlap(g, Shapes.set(Shapes.leaf, a.first, a.second, s, a.third), Shapes.set(Shapes.leaf, b.first, b.second, s, b.third), img, pic(C - r * 0.62, cy - r * 0.95, r * 1.24, r * 2.1), k)
                for ((at, who) in listOf(a to left, b to right)) g.layer { move(at.first, at.second); turn(at.third); line(Path().apply { from(0.0, s * 0.96); to(0.0, s * 1.16) }, who.fill, 20.0) }
            }
            Season.WINTER -> { // 눈덩이 둘이 굴러와 붙고, 위에 눈이 쌓인다
                val far = mix(780.0, r * 0.47, p); val a = Shapes.circle(C - far, cy, r); val b = Shapes.circle(C + far, cy, r)
                overlap(g, a, b, img, pic(C - r * 0.56, cy - r, r * 1.12, r * 2), k)
                val cap = r * 0.3 * land(on(t, 1300, 5200))
                if (cap > 2) for ((one, x) in listOf(a to C - far, b to C + far)) g.layer {
                    clip(one)
                    fill(Path().apply { from(x - r, cy - r - 10); for (i in 0..40) to(x - r + i / 20.0 * r, cy - r + cap + sin(i * 0.9 + x) * cap * 0.16 + sin(i * 0.37) * cap * 0.14); to(x + r, cy - r - 10); close() }, WHITE)
                }
            }
        }
    }

    /** 달력 위에 뜨는 가로 배너. 왼쪽에 그 계절의 모양이 움직이고, 오른쪽은 글자 자리로 비워 둔다 */
    fun banner(g: Pen, t: Double) {
        val k = 0.36; val z = 0.4
        fill(g, bg)
        val big = copy(H = H / k, wide = true)
        g.layer { move(215 - C * k, 0.0); grow(k); big.art(this, t - 150, big.H * 0.5, when (season) { Season.SPRING -> 390.0; Season.AUTUMN -> 400.0; else -> 360.0 }, photos.firstOrNull(), land(on(t, 1300, 700))) }
        g.layer { grow(z); copy(H = H / z, wide = true).air(this, t, when (season) { Season.SPRING -> 9; Season.SUMMER -> 6; Season.AUTUMN -> 5; Season.WINTER -> 16 }) }
    }

    /** 장면 사이: 꽃이 열리고, 물이 차고, 낙엽처럼 떨어지고, 눈이 덮는다 */
    fun cross(g: Pen, p: Double, way: Double, old: () -> Unit, next: () -> Unit) {
        val k = both(p)
        if (season == Season.AUTUMN) {
            next(); g.layer { move(C + sin(p * 5) * 160 * way, H / 2 + p * p * H * 1.3); turn(p * 0.55 * way); move(-C, -H / 2); clip(all); old() }
            return
        }
        old() // 앞서 지나가는 테두리가 있어야 바탕색이 같은 두 장면 사이에서도 움직임이 보인다
        g.layer {
            when (season) {
                Season.SPRING -> { val turn = (1 - p) * 1.6 * way; shape(Shapes.blossom, C, H * 0.54, k * 3944, turn, ours); clip(Shapes.set(Shapes.blossom, C, H * 0.54, k * 3400, turn)) }
                Season.SUMMER -> { val y = mix(H + 230, -140.0, k); fill(hill(y - 110, 50.0, 860.0, p * 7 * way + 1), ours); clip(hill(y, 58.0, 720.0, p * 9 * way)) }
                else -> {
                    val s = W / 6
                    fun snow(late: Double) = Path().apply {
                        var y = 0.0; var r = 0
                        while (y < H + s) {
                            for (x in 0..6) { val q = land(clamp(p * 2.4 - late - y / H * 0.8 - rnd(x + r * 9, 4.0) * 0.28)); if (q > 0) addCircle(((x + r % 2 / 2.0) * s).toFloat(), y.toFloat(), (q * s * 0.78).toFloat(), Path.Direction.CW) }
                            y += s * 0.86; r += 1
                        }
                    }
                    fill(snow(0.0), WHITE); clip(snow(0.3))
                }
            }
            next()
        }
    }

    // MARK: 마지막 장. 그대로 공유 그림이 된다

    fun poster(g: Pen, d: Recap, t: Double) {
        val sea = season == Season.SUMMER
        val facts = mutableListOf<Pair<String, String>>()
        fun add(k: String, v: String?, part: Part = Part.STATS) { if (v != null && part in show && facts.size < 4 && facts.none { it.first == k }) facts += k to v }
        val first = if (d.opener.mine == d.opener.yours) "똑같이" else person(d.opener.mine > d.opener.yours).name
        val days = if (d.days > 0) "${d.days}일" else null
        val peak = if (d.count > 4) d.peak else null
        val top1 = d.topics.firstOrNull()?.label
        if (!today) when (season) {
            Season.SPRING -> { add("먼저 말 건 사람", first); add("함께 보낸 날", days, Part.MOMENTS) }
            Season.SUMMER -> { add("제일 뜨거웠던 날", d.hot?.let { Say.short(it.at) }); add("자정을 넘긴 밤", if (d.nights > 0) "${d.nights}번" else null); add("같이 친 ${d.laughs}", if (d.giggle.length > 2) "${Paint.num(d.giggle.length)}개" else null) }
            Season.AUTUMN -> { add("많이 거둔 얘기", top1, Part.TOPICS); add("함께 쓴 글자", "${Paint.num(d.chars.sum)}자"); add("함께 보낸 날", days, Part.MOMENTS) }
            Season.WINTER -> { add("따뜻한 말", if (d.care.sum > 0) "${d.care.sum}번" else null); add("잘 통하는 시간", peak) }
        }
        add("주고받은 말", "${Paint.num(d.count)}개"); if (today || season != Season.AUTUMN) add("제일 많이 한 얘기", top1, Part.TOPICS); add("함께 보낸 날", days, Part.MOMENTS); add("잘 통하는 시간", peak)
        val said = line.ifEmpty { if (Part.QUOTE in show) d.loved?.let { "“${it.text}”" } ?: "" else "" }

        val low = bottom - 96 - (facts.size + 1) / 2 * 158
        val y0 = top + 262 + if (said.isEmpty()) 0 else 70
        val cy = (y0 + low) / 2
        val r = min(352.0, (low - y0) / 2 - 34)
        fill(g, bg); if (season == Season.AUTUMN) g.layer(0.28) { air(this, t, 6) }
        art(g, t - 150, if (sea) cy - r * 0.06 else cy, if (sea) r * 0.92 else r, photos.firstOrNull(), land(on(t, 1300, 700)))
        if (season != Season.AUTUMN) g.layer(0.6) { air(this, t, if (season == Season.SPRING) 10 else if (sea) 6 else 34) }
        rise(g, if (today) "오늘 우리는" else "${word}의 우리는", X, top + 40, 48.0, ink, on(t, 80, 600), Suite.BOLD); rise(g, d.persona.name, X - 4, top + 196, g.fit(d.persona.name, IN, 150.0), ink, on(t, 180, 900))
        if (said.isNotEmpty()) rise(g, g.cut(said, IN, 46.0, Suite.SEMIBOLD), X, top + 278, 46.0, ink, on(t, 400, 600), Suite.SEMIBOLD)
        g.layer(on(t, 1200, 500)) {
            fun tag(p: Person, x: Double, y: Double, side: Side) = put(p.name, x, y, fit(p.name, r * 0.72, 54.0), if (sea) INK else p.fill.ink, Suite.HEAVY, side)
            if (sea) { tag(left, X, cy + r * 0.12, Side.LEFT); tag(right, W - X, cy + r * 0.66, Side.RIGHT) } else {
                val far = if (season == Season.AUTUMN) 0.72 else 0.98; val dy = if (season == Season.AUTUMN) -r * 0.12 else 18.0
                tag(left, C - r * far, cy + dy, Side.CENTER); tag(right, C + r * far, cy + dy, Side.CENTER)
            }
        }
        facts.forEachIndexed { i, f ->
            val x = X + i % 2 * (IN / 2 + 10); val y = low + 62 + i / 2 * 158; val p = on(t, 900 + i * 130, 700)
            rise(g, f.first, x, y, 36.0, sub, p, Suite.SEMIBOLD); rise(g, f.second, x - 2, y + 74, g.fit(f.second, IN / 2 - 20, 66.0), ink, p)
        }
        g.put("${left.name} & ${right.name}, $together", X, bottom, 36.0, sub, Suite.BOLD); g.put("ForUS", W - X, bottom, 36.0, sub, Suite.EXTRABOLD, Side.RIGHT)
    }
}

/** 어두운 바탕에 흰 글자를 쓰는 계절 */
val Season.night: Boolean get() = this == Season.AUTUMN || this == Season.WINTER
/** 이 계절에 친 웃음소리의 종류 */
val Recap.laughs: String get() = if ('ㅎ' in giggle) (if ('ㅋ' in giggle) "ㅋㅎ" else "ㅎ") else "ㅋ"
