package com.b1ueseoyoung.forus

import android.graphics.Bitmap
import android.graphics.Path
import com.b1ueseoyoung.forus.Paint.C
import com.b1ueseoyoung.forus.Paint.DARK
import com.b1ueseoyoung.forus.Paint.IN
import com.b1ueseoyoung.forus.Paint.INK
import com.b1ueseoyoung.forus.Paint.NIGHT
import com.b1ueseoyoung.forus.Paint.PALE
import com.b1ueseoyoung.forus.Paint.TAU
import com.b1ueseoyoung.forus.Paint.W
import com.b1ueseoyoung.forus.Paint.WHITE
import com.b1ueseoyoung.forus.Paint.X
import com.b1ueseoyoung.forus.Paint.both
import com.b1ueseoyoung.forus.Paint.clamp
import com.b1ueseoyoung.forus.Paint.land
import com.b1ueseoyoung.forus.Paint.mix
import com.b1ueseoyoung.forus.Paint.num
import com.b1ueseoyoung.forus.Paint.on
import com.b1ueseoyoung.forus.Paint.pop
import com.b1ueseoyoung.forus.Paint.rnd
import com.b1ueseoyoung.forus.Pen.Side
import com.b1ueseoyoung.forus.core.Both
import com.b1ueseoyoung.forus.core.RGB
import com.b1ueseoyoung.forus.core.Recap
import com.b1ueseoyoung.forus.core.Remember
import com.b1ueseoyoung.forus.core.Season
import com.b1ueseoyoung.forus.core.cut
import com.b1ueseoyoung.forus.core.letters
import com.b1ueseoyoung.forus.core.sum
import java.time.ZoneId
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/** 리포트의 한 장. 봄은 피어나고, 여름은 출렁이고, 가을은 떨어지고, 겨울은 쌓인다 */
class Slide(
    val id: String, val ms: Double = 5400.0,
    /** 바탕이 어두워서 단추를 희게 그린다 */
    val light: Boolean,
    /** 화면을 읽어 주는 말 */
    val say: String,
    /** 이 장만 따로 보낼 수 있는지. 대화 내용이 들어간 장은 보내지 않는다 */
    val share: Boolean = true,
    val question: String? = null,
    val draw: (g: Pen, t: Double, e: Stage, st: Memo) -> Unit,
) {
    /** 한 번 계산해 두고 장면이 끝날 때까지 쓰는 것과, 퀴즈에서 고른 답 */
    class Memo {
        /** 고른 사람이 나인지와 고른 때 */
        var pick: Boolean? = null
        var at = 0.0
        private val kept = mutableMapOf<String, Any>()
        @Suppress("UNCHECKED_CAST") fun <T : Any> keep(key: String, make: () -> T): T = kept.getOrPut(key, make) as T
    }
}

object Slides {
    private fun ga(p: Stage.Person) = Remember.josa(p.name, "이", "가")

    /** 그 계절의 장면들. 셀 것이 없는 장면은 나오지 않는다 */
    fun all(d: Recap, e: Stage): List<Slide> = listOfNotNull(cover(e)) + (if (d.count == 0) emptyList() else when (e.season) {
        Season.SPRING -> listOf(
            garden(d, e), quiz(e, listOf("누가 먼저", "말을 걸었을까?"), d.opener, "번", "번갈아 불렀나 봐요") { who, n -> "${ga(who)} ${n}번 더 먼저 불렀어요" },
            hello(d), walk(d, e),
        )
        Season.SUMMER -> listOf(
            rays(d), d.reply.mine?.let { a -> d.reply.yours?.let { b -> quiz(e, listOf("누가 답장이", "더 빨랐을까?"), Both(a, b), "분", "속도까지 똑같네요", true) { who, n -> "${ga(who)} 보통 ${n}분 더 빨라요" } } },
            laugh(d), nights(d),
        )
        Season.AUTUMN -> listOf(
            pile(d), fruits(d), quiz(e, listOf("누가 더", "길게 썼을까?"), d.chars, "자", "글자 수까지 맞췄네요") { who, n -> "${ga(who)} ${num(n)}자 더 썼어요" },
            letter(d),
        )
        Season.WINTER -> listOf(
            snow(d), warm(d), quiz(e, listOf("누가 더 많이", "챙겨 줬을까?"), d.care, "번", "서로 똑같이 챙겼어요") { who, n -> "${ga(who)} ${n}번 더 챙겼어요" },
            heart(d), clock(d),
        )
    } + (if (e.photos.isEmpty()) null else photo(e))).filterNotNull() + nickname(d, e) +
        Slide("end", 0.0, e.light, "${e.word} 요약") { g, t, s, _ -> (if (s.safe) s else s.copy(bottom = s.bottom - 50)).poster(g, d, t) }

    // MARK: 모든 계절에 나오는 장

    private fun cover(e: Stage) = Slide("cover", 4200.0, e.light, "${e.word}의 우리. ${e.range}", share = false) { g, t, s, _ ->
        val big = 250.0; val y1 = s.top + big * 0.95; val y2 = y1 + big * 1.1; val cy = mix(y2, s.bottom, 0.53); val r = min(400.0, (s.bottom - y2) * 0.44)
        s.fill(g, s.bg); if (s.season == Season.AUTUMN) s.air(g, t, 9)
        s.art(g, t - 200, cy, r, s.photos.firstOrNull(), land(on(t, 1700, 700)))
        if (s.season != Season.AUTUMN) s.air(g, t, if (s.season == Season.SPRING) 20 else if (s.season == Season.SUMMER) 9 else 46)
        s.rise(g, s.word, X - 10, y1, big, s.ink, on(t, 250, 1000)); s.rise(g, "우리", X - 10, y2, big, s.ink, on(t, 420, 1000))
        s.rise(g, "${s.year}년 ${s.range}", X, s.bottom, 48.0, s.ink, on(t, 1200, 700), Suite.BOLD)
    }

    /** 계절마다 묻는 것과 경계의 움직임이 다르다. less 면 작은 쪽이 이긴다 */
    private fun quiz(stage: Stage, lines: List<String>, n: Both<Int>, unit: String, same: String, less: Boolean = false, tell: (Stage.Person, Int) -> String): Slide? {
        val a = n.yours; val b = n.mine
        if (a <= 0 || b <= 0) return null
        val f = clamp((if (less) a else b).toDouble() / (a + b), 0.3, 0.7)
        val winner = if (a == b) null else (b > a) != less
        val deep = stage.season == Season.AUTUMN
        val ink = if (deep) PALE else DARK
        val asked = lines.joinToString(" ")
        return Slide("quiz", 3800.0, deep, "$asked ${stage.left.name} ${num(a)}$unit, ${stage.right.name} ${num(b)}$unit", question = asked) { g, t, e, st ->
            val known = st.pick != null || e.safe
            val q = if (e.safe) 9e3 else if (known) t - st.at else 0.0
            val edge = mix(e.H * 0.54, e.H * mix(0.75, 0.33, (f - 0.3) / 0.4), if (known) pop(on(q, 250, 1200)) else 0.0)
            val low = if (deep) e.right.deep else e.right.wash
            e.fill(g, if (deep) e.left.deep else e.left.wash)
            when (e.season) {
                Season.SPRING -> g.dot(C, edge + 1700 + sin(t / 700) * 10, 1700.0, low)
                Season.SUMMER -> g.fill(e.hill(edge + 24, 24 * (if (known) 1 + 2.2 * (1 - on(q, 300, 1500)) else 1.0), 700.0, t / 420), low)
                Season.AUTUMN -> {
                    val lean = if (winner == null) 0.0 else if (winner) -90.0 else 90.0
                    val tilt = if (known) lean * exp(-q / 900) * cos(q / 170) else sin(t / 800) * 26
                    g.fill(Path().apply { from(0.0, edge + 20 - tilt); to(W, edge + 20 + tilt); to(W, e.H + 60); to(0.0, e.H + 60); close() }, low)
                }
                Season.WINTER -> g.fill(e.hill(edge + 20, 20.0, 900.0, 1.2, 12.0), low)
            }
            if (e.season != Season.SUMMER) e.air(g, t, if (e.season == Season.WINTER) 34 else 7, PALE.dim(if (e.season == Season.WINTER) 0.85 else if (deep) 0.16 else 0.4))
            e.ask(g, if (known) q + 1500 else min(t, 1400.0), lines, ink, from = e.top + 100)
            val p = if (known) land(on(q, 0, 400)) else 0.0
            fun side(who: Stage.Person, all: Int, y: Double, at: Int) {
                e.rise(g, who.name, X, y, g.fit(who.name, 400.0, mix(150.0, 96.0, p)), ink, on(t, at, 700))
                if (!known) return
                val now = (all * land(on(q, 350, 1000))).roundToInt(); val s = g.fit(num(all) + unit, 500.0, 210.0)
                g.put(unit, W - X, y, s * 0.42, ink, Suite.HEAVY, Side.RIGHT); g.put(num(now), W - X - g.width(unit, s * 0.42) - 8, y, s, ink, Suite.HEAVY, Side.RIGHT)
            }
            side(e.left, a, max(edge - 80, e.top + 330), 500); side(e.right, b, min(edge + 290, e.bottom - if (known) 200 else 110), 620)
            if (!known) return@Slide e.rise(g, "눌러서 맞혀 볼까요?", X, e.bottom, 46.0, ink, on(t, 1000, 700), Suite.SEMIBOLD)
            val gap = abs(a - b); val one = winner?.let { tell(e.person(it), gap) } ?: "둘이 똑같아요"
            val two = if (winner == null) same else if (gap <= (a + b) * 0.06) "거의 무승부예요" else if (e.safe) "" else if (st.pick == winner) "바로 맞혔어요" else "생각이랑 달랐죠?"
            e.rise(g, one, X, e.bottom - if (two.isEmpty()) 0 else 74, g.fit(one, IN, 62.0), ink, on(q, 1300, 700)); if (two.isNotEmpty()) e.rise(g, two, X, e.bottom, 46.0, ink, on(q, 1450, 700), Suite.SEMIBOLD)
        }
    }

    /** 봄은 꽃 모양으로 열리고, 여름은 물결이 걷히고, 가을은 한 장씩 쌓이고, 겨울은 김 서린 창을 닦는다 */
    private fun photo(stage: Stage) = Slide("photo", 6000.0, true, "${stage.word}에 남긴 사진 ${stage.photos.size}장") { g, t, e, st ->
        val pics = e.photos; val order = pics.drop(1) + pics[0]; val step = 900.0; val last = 1500 + (pics.size - 1) * step
        fun Pen.full(b: Bitmap, z: Double = 0.0) = cover(b, pic(-W * z / 2, -e.H * z / 2, W * (1 + z), e.H * (1 + z)))
        fun shade(k: Double) = g.fill(e.all, Shades.down(e.H, 0.0 to DARK.dim(0.5 * k), 0.3 to DARK.dim(0.0), 0.6 to DARK.dim(0.0), 1.0 to DARK.dim(0.76 * k)))
        var ink = PALE
        when (e.season) {
            Season.SPRING, Season.SUMMER -> {
                e.fill(g, if (e.season == Season.SPRING) e.left.wash else e.right.wash)
                order.forEachIndexed { i, b ->
                    val p = on(t, 1500 + i * step, 1100)
                    if (p == 0.0 || (i < order.lastIndex && on(t, 1500 + (i + 1) * step, 1100) == 1.0)) return@forEachIndexed // 다음 사진에 다 가린 것은 그리지 않는다
                    g.layer { clip(if (e.season == Season.SPRING) Shapes.set(Shapes.blossom, C, e.H * 0.52, both(p) * 3400, (1 - p) * 2) else e.hill(mix(e.H + 90, -120.0, both(p)), 60.0, 760.0, t / 260)); full(b, 0.12 * (1 - land(p))) }
                }
                ink = if (t > 1900) PALE else DARK; shade(on(t, 1700, 700))
            }
            Season.AUTUMN -> {
                e.fill(g, e.bg); e.air(g, t, 6)
                val w = 800.0; val h = min(1000.0, e.bottom - e.top - 480); val cy = e.top + 190 + h / 2; val card = pic(-w / 2, -h / 2, w, h); val shape = Shapes.round(card, 44.0)
                order.forEachIndexed { i, b ->
                    val u = land(on(t, 1500 + i * step, 1000)); if (u == 0.0) return@forEachIndexed
                    g.layer {
                        move(C + sin(u * 7) * 190 * (1 - u), mix(-h, cy, u)); turn((if (i == order.lastIndex) -0.02 else (rnd(i, 8.0) - 0.5) * 0.26) + sin(u * 6) * 0.7 * (1 - u))
                        cast(shape, PALE, DARK.dim(0.35), 36.0, 0.0, 16.0); clip(shape); cover(b, card)
                    }
                }
            }
            Season.WINTER -> {
                val b = pics[0]; val clear = on(t, 4100, 900)
                if (clear < 1) {
                    val fog = st.keep("fog") { b.soft(e.H / W) }; val q = both(on(t, 1700, 2300))
                    g.full(fog); g.fill(e.all, 0x70E3E8F0) // 흐리게 만들고 김을 얹는다
                    if (q > 0) g.layer { // 손으로 닦은 자리
                        clip(Path().apply { for (i in 0..(70 * q).toInt()) { val u = i / 70.0; addCircle((C + sin(u * 15.7) * 400).toFloat(), mix(e.H * 0.27, e.H * 0.72, u).toFloat(), (150 + rnd(i, 6.0) * 40).toFloat(), Path.Direction.CW) } }); full(b)
                    }
                }
                if (clear > 0) g.layer(clear) { full(b) }
                shade(0.35 + 0.65 * clear); e.air(g, t, 26)
            }
        }
        e.ask(g, t, listOf("${e.word}에", "남긴 장면"), ink, until = 1400)
        val at = if (e.season == Season.WINTER) 3600.0 else last + 700
        e.rise(g, e.best, X - 4, e.bottom - 76, g.fit(e.best, IN, 150.0), PALE, on(t, at, 900)); e.rise(g, e.bestNote, X, e.bottom, 46.0, PALE, on(t, at + 250, 700), Suite.SEMIBOLD)
    }

    private fun nickname(d: Recap, stage: Stage) = Slide("type", 6200.0, stage.light, "${stage.word}의 우리는 ${d.persona.name}. ${d.persona.line}") { g, t, e, _ ->
        val sea = e.season == Season.SUMMER; val cy = e.top + (e.bottom - e.top) * 0.42
        e.fill(g, if (sea) e.left.fill else e.bg)
        if (t > 1400) e.art(g, t - 1400, cy, if (sea) 330.0 else 360.0, null)
        e.air(g, t, when (e.season) { Season.SPRING -> 16; Season.SUMMER -> 8; Season.AUTUMN -> 7; Season.WINTER -> 40 }); e.ask(g, t, listOf("${e.word}의 우리를", "한마디로 하면"), e.ink)
        e.rise(g, d.persona.name, X - 4, e.bottom - 96, g.fit(d.persona.name, IN, 168.0), e.ink, on(t, 2900, 1000)); e.rise(g, d.persona.line, X, e.bottom, g.fit(d.persona.line, IN, 50.0, Suite.SEMIBOLD), e.ink, on(t, 3300, 800), Suite.SEMIBOLD)
    }

    // MARK: 봄, 시작하는 계절 — 자란 대화, 먼저 말 건 사람, 첫마디, 함께 간 곳

    private fun garden(d: Recap, stage: Stage): Slide {
        val weeks = d.weeks.dropWhile { it.n.sum == 0 }; val best = weeks.maxByOrNull { it.n.sum }!!; val top = max(1, best.n.sum).toDouble()
        return Slide("garden", 7000.0, false, "주고받은 말 ${num(d.count)}개. ${Say.short(best.at)}부터 한 주가 제일 많았다") { g, t, e, _ ->
            e.fill(g, e.bg)
            val base = e.bottom - 150; val room = base - e.top - 620; val gap = IN / max(6, weeks.size)
            var grown = 0.0; var was = -1
            weeks.forEachIndexed { i, w ->
                val at = i * 130; val n = w.n.sum.toDouble(); val x = X + gap * (i + 0.5); val q = both(on(t, 1500 + at, 1200)); val tall = (70 + room * n / top) * q; val x1 = x + sin(t / 900 + i * 1.3) * 16 * (tall / room); val y1 = base - tall
                val month = w.at.monthValue
                if (month != was && (was > 0 || w.at.dayOfMonth < 25)) e.rise(g, "${month}월", x, base + 56, 36.0, e.sub, on(t, 1700 + at, 600), Suite.SEMIBOLD, Side.CENTER)
                was = month; grown += n * q; if (n == 0.0 || q == 0.0) return@forEachIndexed
                g.line(Path().apply { from(x, base); bend(x, base - tall * 0.5, x1, y1) }, INK, 7.0)
                val s = if (i % 2 == 1) 1.0 else -1.0; if (tall > 130) g.shape(Shapes.petal, x + s * 20, base - tall * 0.42, 19 * q, s * 0.9, INK)
                val r = min(gap * 0.74, 78.0) * pop(on(t, 2450 + at, 560)); if (r <= 0) return@forEachIndexed
                g.shape(Shapes.blossom, x1, y1, r, i + t / 6000, if (w.n.mine == w.n.yours) e.ours else e.person(w.n.mine > w.n.yours).fill); g.dot(x1, y1, r * 0.2, WHITE)
            }
            g.fill(pic(X - 20, base, (IN + 40) * land(on(t, 1300, 700)), 7.0), INK)
            e.air(g, t, 9); e.ask(g, t, listOf("봄 내내", "자라난 말"), e.ink); if (grown > 0) e.count(g, grown.roundToInt(), d.count, e.top + 370, e.ink, on(t, 1700, 700))
            e.legend(g, e.top + 460, e.ink, on(t, 3000, 600), "그 주에 더 말한 사람의 색"); e.rise(g, "${Say.short(best.at)}부터 한 주가 제일 활짝 폈어요", X, e.bottom, 46.0, e.ink, on(t, 4300, 800), Suite.BOLD)
        }
    }

    private fun hello(d: Recap): Slide? {
        val said = d.hello ?: return null
        return Slide("hello", light = false, say = "봄의 첫마디: ${said.text}", share = false) { g, t, e, st ->
            val who = e.person(said.mine); val mine = said.mine; val f = if (said.length < 9) 124.0 else 96.0; val lh = f * 1.3
            e.fill(g, WHITE.toward(who.fill, 0.5))
            val lines = st.keep("lines") { g.wrap(said.text, IN - 150, 4, f, Suite.EXTRABOLD) }
            val w = lines.maxOf { g.width(it, f, Suite.EXTRABOLD) } + f * 1.4; val bh = lines.size * lh + f * 1.05; val x = if (mine) W - X - w else X; val y = e.top + (e.bottom - e.top) * 0.44 - bh / 2
            val root = x + w / 2; val q = both(on(t, 1400, 1100)); val y0 = e.H + 20; val y1 = mix(y0, y + bh - 30, q) // 땅에서 줄기가 올라와 말풍선이 핀다
            if (q > 0) {
                g.line(Path().apply { from(root, y0); bend(root + 70, (y0 + y1) / 2, root, y1) }, INK, 12.0)
                for ((k, s) in listOf(0.36 to 1.0, 0.6 to -1.0)) { val u = pop(on(q, k, 0.3)); if (u > 0) g.shape(Shapes.petal, root + 34 + s * 52, mix(y0, y + bh, k), 58 * u, s * 0.95, INK) }
            }
            val p = pop(on(t, 2350, 620))
            if (p > 0) g.layer {
                move(root, y + bh); grow(p); move(-root, -y - bh)
                fill(Shapes.bubble(pic(x, y, w, bh), mine, 72.0), who.fill); lines.forEachIndexed { i, l -> put(l, x + f * 0.7, y + f * 1.41 + i * lh, f, who.fill.ink, Suite.EXTRABOLD) }
            }
            e.air(g, t, 12, PALE); e.ask(g, t, listOf("우리 봄의", "첫마디"), DARK); e.rise(g, "${Say.short(said.at)}, ${ga(who)} 먼저", if (mine) W - X else X, y - 44, 50.0, DARK, on(t, 3000, 700), Suite.BOLD, if (mine) Side.RIGHT else Side.LEFT)
        }
    }

    private fun walk(d: Recap, stage: Stage): Slide? {
        val stops = d.walks.take(6); val n = stops.size
        if (n < 2) return null
        return Slide("walk", 3200.0 + n * 750, false, "봄에 함께한 날: " + stops.joinToString(", ") { "${Say.short(it.at)} ${it.label}" }) { g, t, e, _ ->
            e.fill(g, e.bg)
            val y0 = e.top + 270; val dy = (e.bottom - 40 - y0) / (n - 0.4); val at = List(n) { (if (it % 2 == 1) W * 0.68 else W * 0.2) to y0 + dy * (it + 0.35) }; val far = on(t, 1500, n * 750) * (n - 1)
            for (i in 0 until n - 1) for (k in 1..12) {
                val u = k / 13.0; if (i + u > far) break
                val a = at[i]; val b = at[i + 1]; g.dot(mix(a.first, b.first, u * u * (3 - 2 * u)) + if (k % 2 == 1) 9 else -9, mix(a.second, b.second, u), 7.0, INK)
            }
            stops.forEachIndexed { i, s ->
                val p = if (far >= i) pop(on(t, 1500 + i * 750, 520)) else 0.0; if (p <= 0) return@forEachIndexed
                val (x, y) = at[i]; val right = i % 2 == 1; val tx = if (right) x - 112 else x + 112; val q = on(t, 1650 + i * 750, 600); val side = if (right) Side.RIGHT else Side.LEFT
                g.shape(Shapes.blossom, x, y, 84 * p, t / 5000 + i, if (right) e.right.fill else e.left.fill); g.dot(x, y, 17 * p, WHITE)
                e.rise(g, s.label, tx, y + 8, g.fit(s.label, 560.0, 68.0), e.ink, q, Suite.HEAVY, side); e.rise(g, Say.short(s.at), tx, y + 60, 36.0, e.sub, q, Suite.SEMIBOLD, side)
            }
            e.air(g, t, 9); e.ask(g, t, listOf("봄에 함께", "걸은 길"), e.ink, until = 1200)
        }
    }

    // MARK: 여름, 뜨거운 계절 — 제일 뜨거웠던 날, 답장 속도, 웃음, 자정을 넘긴 밤

    /** 고리 위에 두 사람의 몫을 이어 쌓는다. 유난히 많은 때가 있어도 나머지가 묻히지 않게 제곱근으로 줄인다 */
    private fun spoke(g: Pen, e: Stage, cy: Double, r0: Double, tall: Double, n: Both<Int>, a: Double, half: Double, gap: Double) {
        var r = r0
        if (n.sum == 0) return
        for (p in e.people) { val len = tall * n[p.mine] / n.sum; if (len < 1) continue; g.fill(Shapes.slice(C, cy, r, r + len, a, half), p.fill); r += len + gap }
    }

    private fun rays(d: Recap): Slide? {
        val hot = d.hot
        if (d.count <= 9 || hot == null) return null
        val much = hot.n.sum.toDouble(); val all = d.daily.size.toDouble()
        return Slide("rays", 6400.0, false, "제일 뜨거웠던 날은 ${Say.short(hot.at)}, 하루에 ${hot.n.sum}개. 여름 내내 주고받은 말 ${num(d.count)}개") { g, t, e, _ ->
            e.fill(g, e.bg)
            val cy = e.top + (e.bottom - e.top) * 0.45; val r0 = 214.0; val r1 = 456.0; val slot = TAU / max(60.0, all); val sweep = both(on(t, 1500, 2300)) * all; val heat = 1 + sin(t / 420) * 0.012
            d.daily.forEachIndexed { i, x ->
                val a = i * slot - PI / 2
                g.layer(if (t > 3900 && x.at != hot.at) mix(1.0, 0.5, on(t, 3900, 500)) else 1.0) { spoke(this, e, cy, r0 * heat, (r1 - r0) * sqrt(x.n.sum / much) * pop(clamp(sweep - i)), x.n, a, slot * 0.37, 3.0) }
                if (x.at.dayOfMonth == 1) g.layer(on(t, 1800, 500)) { put("${x.at.monthValue}월", C + cos(a) * (r1 + 50), cy + sin(a) * (r1 + 44) + 12, 34.0, e.sub, Suite.BOLD, Side.CENTER) }
            }
            g.dot(C, cy, (r0 - 14) * heat * pop(on(t, 1300, 600)), e.ours)
            val p = on(t, 1500, 500)
            if (p > 0) { e.rise(g, "여름 내내", C, cy - 42, 42.0, DARK, p, Suite.BOLD, Side.CENTER); g.put("${num((d.count * clamp(sweep / all)).roundToInt())}개", C, cy + 54, g.fit("${num(d.count)}개", 330.0, 112.0), INK, Suite.HEAVY, Side.CENTER) }
            e.ask(g, t, listOf("여름에 제일", "뜨거웠던 날"), DARK); e.rise(g, Say.short(hot.at), X - 6, e.bottom - 80, 156.0, DARK, on(t, 4000, 900)); e.legend(g, e.top + 170, DARK, on(t, 2200, 500)); e.rise(g, "하루에 ${hot.n.sum}개를 주고받았어요", X, e.bottom, 46.0, DARK, on(t, 4300, 700), Suite.BOLD)
        }
    }

    private fun laugh(d: Recap): Slide? {
        val total = d.giggle.length
        if (total < 3) return null
        val all = d.giggle.take(220).map { it.toString() }
        return Slide("laugh", light = false, say = "${d.laughs} ${num(total)}개") { g, t, e, _ ->
            val who = d.funny?.let { e.person(!it) } ?: e.right
            e.fill(g, who.wash); e.air(g, t, 8)
            val top = e.top + 190; val room = e.bottom - 430 - top
            var c = 4; while (ceil(all.size.toDouble() / c) * (IN / c) * 1.02 > room) c += 1
            val cell = IN / c; val step = min(120.0, 1900.0 / all.size) // 탄산처럼 아래에서 솟아 물 위에 떠 있는다
            for ((i, ch) in all.withIndex()) {
                val q = on(t, 1500 + i * step, 620); if (q == 0.0) break
                val col = i % c; val row = i / c; val bob = sin(t / 380 + col * 0.8 + row * 0.5) * cell * 0.09
                g.layer { move(X + (col + 0.5) * cell, mix(e.H + 90, top + (row + 0.5) * cell * 1.02, pop(q)) + bob); turn(bob * 0.012); put(ch, 0.0, cell * 0.36, cell * 1.02, INK, Suite.HEAVY, Side.CENTER) }
            }
            e.ask(g, t, listOf("여름에 친", "${d.laughs}만 모으면"), DARK)
            val n = clamp(floor((t - 1500) / step) + 1, 0.0, all.size.toDouble()); val y = e.bottom - if (d.funny == null) 20 else 150
            if (n > 0) g.put("${num((n / all.size * total).roundToInt())}개", X - 6, y, g.fit("${num(total)}개", IN, 230.0), INK)
            d.funny?.let { e.rise(g, "${ga(e.person(it))} 웃기면", X, e.bottom - 56, 50.0, DARK, on(t, 3700, 600), Suite.BOLD); e.rise(g, "${Remember.josa(who.name, "은", "는")} 못 참아요", X, e.bottom + 8, 50.0, DARK, on(t, 3820, 600), Suite.BOLD) }
        }
    }

    private fun nights(d: Recap): Slide? {
        if (d.nights < 2) return null
        return Slide("nights", 6600.0, true, "자정을 넘긴 밤 ${d.nights}번") { g, t, e, _ ->
            e.fill(g, NIGHT)
            val n = min(26, d.nights); val gap = min(260.0, 3000.0 / n); val y0 = e.top + 470; val y1 = e.bottom - 240
            var seen = 0
            for (i in 0 until n) { // 밤 하나가 불꽃 하나
                val at = 1500 + i * gap; val x = 130 + (0.5 + i * 0.7549).mod(1.0) * (W - 260); val y = mix(y0, y1, (0.3 + i * 0.5698).mod(1.0)); val up = on(t, at, 420); val b = on(t, at + 420, 900)
                val r = (74 + rnd(i, 4.0) * 96) * land(b); val color = e.people[i % 2].wash
                if (up > 0 && b == 0.0) { val h = mix(e.H, y, land(up)); g.line(Path().apply { from(x, h + 90 * (1 - up)); to(x, h) }, color, 7.0) }
                if (b == 0.0) continue
                seen += 1
                val long = Path(); val short = Path(); val rays = 12 + i % 3 * 3
                for (j in 0 until rays) {
                    val a = j.toDouble() / rays * TAU + i; val r2 = r * if (j % 2 == 1) 0.74 else 1.0; val ra = r2 * mix(0.05, 0.62, b)
                    (if (j % 2 == 1) short else long).apply { from(x + cos(a) * ra, y + sin(a) * ra + 22 * b); to(x + cos(a) * r2, y + sin(a) * r2 + 22 * b) }
                }
                g.layer(clamp(0.55 + 0.45 * (1 - on(t, at + 1300, 900)) + 0.12 * sin(t / 240 + i))) { line(long, color, mix(11.0, 7.0, b)); line(short, if (i % 3 == 0) e.ours else color, mix(11.0, 7.0, b)) }
            }
            e.ask(g, t, listOf("잠들기 아까워", "자정을 넘긴 밤"), PALE); if (seen > 0) e.count(g, (seen.toDouble() / n * d.nights).roundToInt(), d.nights, e.top + 370, PALE, on(t, 1900, 600), "번")
            d.latest?.atZone(ZoneId.systemDefault())?.let { e.rise(g, "제일 늦은 말은 ${if (it.hour < 5) "새벽" else "밤"} ${if (it.hour % 12 == 0) 12 else it.hour % 12}시 ${it.minute}분", X, e.bottom, 46.0, PALE, on(t, 4700, 700), Suite.BOLD) }
        }
    }

    // MARK: 가을, 거두는 계절 — 쌓인 말, 많이 거둔 얘기, 글자 수, 제일 긴 말

    private class Piece(val bit: Stage.Bit, val text: String, val x: Double, val y: Double, val w: Double, val h: Double, val size: Double)
    /** 오래된 말이 맨 아래에 깔린다. 많으면 고르게 덜어 글자가 읽히게 한다 */
    private fun pack(g: Pen, e: Stage, room: Double): List<Piece> {
        val bits = if (e.bits.size > 64) List(64) { e.bits[it * e.bits.size / 64] } else e.bits
        val full = W - 48; val wide = bits.map { b -> b.text?.let { g.width(it, 40.0, Suite.SEMIBOLD) } ?: 0.0 }
        var s = 1.5
        while (true) {
            val h = 92 * s; val gap = 11 * s; val rows = mutableListOf(mutableListOf<Pair<Int, Double>>()); var x = 0.0
            bits.forEachIndexed { i, b ->
                val w = if (b.text == null) h * 1.5 else clamp((wide[i] + 62) * s, h * 1.15, full * 0.72)
                if (x + w > full && rows.last().isNotEmpty()) { rows += mutableListOf<Pair<Int, Double>>(); x = 0.0 }
                rows.last() += i to w; x += w + gap
            }
            if (rows.size * (h + gap) > room && s > 0.3) { s *= 0.94; continue }
            return rows.flatMapIndexed { r, row ->
                val used = row.sumOf { it.second + gap } - gap; val extra = if (r < rows.lastIndex) (full - used) / row.size else 0.0; var at = 24.0
                row.map { (i, w) -> Piece(bits[i], bits[i].text?.let { g.cut(it, w + extra - 40 * s, 40 * s, Suite.SEMIBOLD) } ?: "", at, e.H - 24 - (r + 1) * (h + gap) + gap, w + extra, h, 40 * s).also { at += w + extra + gap } }
            }
        }
    }

    private fun pile(d: Recap) = Slide("pile", 6400.0, true, "쌓인 말 ${num(d.count)}개") { g, t, e, st ->
        e.fill(g, e.bg)
        val items = st.keep("pack") { pack(g, e, (e.H - e.top) * 0.54) }; val n = items.size.toDouble(); val span = min(3000.0, n * 90)
        var landed = 0
        items.forEachIndexed { i, q ->
            val p = on(t, 1500 + i / n * span, 1050); if (p > 0.8) landed += 1; if (p == 0.0) return@forEachIndexed
            val loose = (1 - p) * (1 - p); val card = pic(-q.w / 2, -q.h / 2, q.w, q.h); val fill = e.person(q.bit.mine).fill // 낙엽처럼 좌우로 흔들리며 내려앉는다
            g.layer {
                move(q.x + q.w / 2 + sin(p * 9 + i) * 190 * loose, mix(-q.h, q.y, 1 - loose) + q.h / 2); turn(sin(p * 8 + i * 2) * 0.85 * loose)
                fill(Shapes.bubble(card, q.bit.mine), fill)
                val b = q.bit.photo
                if (b != null) { clip(Shapes.round(card, q.h * 0.42)); cover(b, card) } else if (!e.safe && q.text.isNotEmpty()) put(q.text, 0.0, q.size * 0.35, q.size, fill.ink, Suite.SEMIBOLD, Side.CENTER)
            }
        }
        e.ask(g, t, listOf("낙엽처럼", "쌓인 말"), e.ink); if (landed > 0) e.count(g, (landed / n * d.count).roundToInt(), d.count, e.top + 370, e.ink, on(t, 1900, 700))
    }

    private class Ball(val topic: Int?, val word: String, val r: Double, val at: Int, var x: Double) { var y = -r - 60; var vx = (rnd(r.toInt(), 3.0) - 0.5) * 2; var vy = 0.0 }
    /** 열매가 떨어져 서로 밀어내며 자리 잡는 움직임을 미리 계산해 둔다 */
    private fun tumble(b: List<Ball>, floor: Double): List<List<Pair<Double, Double>>> = List(330) { f ->
        val live = b.filter { f >= it.at }
        repeat(3) {
            for (o in live) {
                o.vy += 5200.0 / 180 / 180; o.vx *= 0.996; o.x += o.vx; o.y += o.vy
                if (o.y > floor - o.r) { o.y = floor - o.r; o.vy *= -0.28; o.vx *= 0.97 }
                if (o.x < o.r + 20) { o.x = o.r + 20; o.vx = abs(o.vx) * 0.4 }
                if (o.x > W - 20 - o.r) { o.x = W - 20 - o.r; o.vx = -abs(o.vx) * 0.4 }
            }
            for ((n, i) in live.withIndex()) for (j in live.drop(n + 1)) {
                val dx = j.x - i.x; val dy = j.y - i.y; val len = max(sqrt(dx * dx + dy * dy), 0.001); val over = i.r + j.r + 6 - len; if (over <= 0) continue
                val nx = dx / len; val ny = dy / len; val mi = j.r * j.r / (i.r * i.r + j.r * j.r); val mj = 1 - mi; val v = (j.vx - i.vx) * nx + (j.vy - i.vy) * ny
                i.x -= nx * over * mi; i.y -= ny * over * mi; j.x += nx * over * mj; j.y += ny * over * mj
                if (v < 0) { i.vx += v * nx * mi * 1.25; i.vy += v * ny * mi * 1.25; j.vx -= v * nx * mj * 1.25; j.vy -= v * ny * mj * 1.25 }
            }
        }
        b.map { it.x to min(it.y, floor - it.r) }
    }

    private fun fruits(d: Recap): Slide? {
        val win = d.topics.firstOrNull() ?: return null
        val count = d.topics.size; val spots = listOf(300.0, 800.0, 420.0, 700.0, 540.0)
        fun balls() = List(count) { i -> val k = count - 1 - i; Ball(k, "", mix(104.0, 252.0, sqrt(d.topics[k].n.toDouble() / win.n)), 14 + i * 26 + if (k == 0) 22 else 0, spots[(i + 5 - count) % 5]) } + // 제일 큰 열매가 맨 나중에 떨어진다
            d.words.take(7).mapIndexed { i, w -> Ball(null, w, 74.0, 150 + i * 13, 200 + rnd(i, 9.0) * 680) }
        val all = balls()
        return Slide("fruits", 7600.0, true, "제일 많이 거둔 얘기: " + d.topics.joinToString(", ") { "${it.label} ${it.n}번" }) { g, t, e, st ->
            e.fill(g, e.bg)
            val floor = e.bottom - 20; val path = st.keep("path") { tumble(balls(), floor) }; val f = clamp((t - 1300) / 16.67, 0.0, path.size - 1.0); val a = path[f.toInt()]; val b = path[ceil(f).toInt()]; val k = f - floor(f)
            g.fill(pic(20.0, floor + 6, W - 40, 6.0), PALE.dim(0.2))
            val colors = listOf(e.ours, e.left.fill, e.right.fill, e.left.fill.toward(WHITE, 0.4), e.right.fill.toward(WHITE, 0.4))
            all.forEachIndexed { i, o ->
                if (f < o.at) return@forEachIndexed
                val x = mix(a[i].first, b[i].first, k); val y = mix(a[i].second, b[i].second, k); val r = o.r; val color = o.topic?.let { colors[it] } ?: WHITE
                g.dot(x, y, r, color); g.line(Path().apply { from(x, y - r * 0.94); bend(x + r * 0.05, y - r * 1.12, x + r * 0.2, y - r * 1.17) }, color, r * 0.09)
                val topic = o.topic?.let { d.topics[it] } ?: return@forEachIndexed g.put(o.word, x, y + 16, g.fit(o.word, r * 1.55, 46.0), INK, Suite.EXTRABOLD, Side.CENTER)
                g.put(topic.label, x, y + r * 0.02, g.fit(topic.label, r * 1.62, r * 0.42), color.ink, Suite.HEAVY, Side.CENTER); g.put("${topic.n}번", x, y + r * 0.36, r * 0.24, color.ink, Suite.BOLD, Side.CENTER)
            }
            e.ask(g, t, listOf("가을에 제일 많이", "거둔 얘기"), e.ink, until = 1200); e.rise(g, win.label, X - 6, e.top + 330, g.fit(win.label, IN, 200.0), e.ink, on(t, 4300, 1000)); e.rise(g, "${num(win.n)}번이나 나왔어요", X, e.top + 410, 48.0, e.ink, on(t, 4700, 700), Suite.BOLD)
        }
    }

    private fun letter(d: Recap): Slide? {
        val said = d.long?.takeIf { it.length > 11 } ?: return null
        return Slide("letter", 5200.0 + said.length * 45, true, "제일 길게 써 준 말: ${said.text}", share = false) { g, t, e, st ->
            val who = e.person(said.mine); val top = e.top + 200; val w = IN + 40; val room = e.bottom - 130 - top; val u = land(on(t, 1400, 1300))
            e.fill(g, e.bg); e.air(g, t, 6)
            if (u > 0) {
                val (f, lines) = st.keep("lines") {
                    var f = 84.0; var lines = g.wrap(said.text, w - 130, 30, f, Suite.SEMIBOLD)
                    while (f > 44 && lines.size * f * 1.5 > room - 170) { f -= 4; lines = g.wrap(said.text, w - 130, 30, f, Suite.SEMIBOLD) }
                    f to lines
                }
                val lh = f * 1.5; val h = max(420.0, lines.size * lh + 170); var left = ((t - 2600) / 45).toInt() // 편지지 한 장이 내려앉고 글씨가 적힌다
                g.layer {
                    move(C + sin(u * 7) * 200 * (1 - u), mix(-h, top + h / 2, u)); turn(-0.018 + sin(u * 6) * 0.5 * (1 - u)); move(-w / 2, -h / 2)
                    fill(Shapes.round(pic(0.0, 0.0, w, h), 36.0), RGB(0xFDFDFB))
                    var y = 84 + lh; while (y <= h - 40) { fill(pic(56.0, y + 6, w - 112, 3.0), DARK.dim(0.1)); y += lh }
                    dot(w - 74, 62.0, 22.0, who.fill)
                    lines.forEachIndexed { i, l -> if (left > 0) put(l.cut(left), 65.0, 84 + lh * (i + 1) - f * 0.2, f, INK, Suite.SEMIBOLD); left -= l.letters }
                }
            }
            e.ask(g, t, listOf("제일 길게", "써 준 말"), e.ink); e.rise(g, "${Say.short(said.at)}, ${ga(who)} 쓴 ${said.length}자", X, e.bottom, 50.0, e.ink, on(t, 2700, 800), Suite.BOLD)
        }
    }

    // MARK: 겨울, 붙어 있는 계절 — 쌓인 말, 챙긴 말, 마음 받은 말, 오래 깨어 있던 시간

    private class Flakes(val r: Double, val at: List<Triple<Double, Double, Boolean>>)
    private fun snow(d: Recap): Slide {
        val per = max(1, ceil(d.count / 640.0).toInt())
        return Slide("snow", 6800.0, true, "눈처럼 쌓인 말 ${num(d.count)}개") { g, t, e, st ->
            val dots = st.keep("dots") {
                val seq = e.bits.filterIndexed { i, _ -> i % per == 0 }.map { it.mine }
                val cols = (W / min(104.0, sqrt(W * (e.H - e.top) * 0.46 / (max(1, seq.size) * 0.87)))).toInt(); val step = W / cols
                val at = mutableListOf<Triple<Double, Double, Boolean>>(); var row = 0
                while (at.size < seq.size) {
                    for (c in (0 until cols - row % 2).sortedBy { rnd(it + row * 31, 5.0) }) if (at.size < seq.size) at += Triple((c + 0.5 + row % 2 / 2.0) * step, e.H - step * 0.5 - row * step * 0.87, seq[at.size])
                    row += 1
                }
                Flakes(step * 0.47, at)
            }
            e.fill(g, e.bg); e.air(g, t, 30, PALE.dim(0.35))
            val all = max(1, dots.at.size).toDouble(); val span = min(3200.0, all * 60)
            var n = 0
            for ((i, q) in dots.at.withIndex()) {
                val p = on(t, 1500 + i / all * span, 1300); if (p == 0.0) break; if (p > 0.95) n += 1
                val u = p * (2 - p); g.dot(q.first + sin(p * 7 + i) * 60 * (1 - u), mix(-dots.r * 2, q.second, u), dots.r, if (q.third) e.right.fill else e.left.fill)
            }
            e.ask(g, t, listOf("눈처럼", "쌓인 말"), e.ink); if (n > 0) e.count(g, (n / all * d.count).roundToInt(), d.count, e.top + 370, e.ink, on(t, 2300, 800))
            e.legend(g, e.top + 460, e.ink, on(t, 2800, 600), if (per > 1) "눈송이 하나에 ${per}마디" else "눈송이 하나에 한마디")
        }
    }

    private fun warm(d: Recap): Slide? {
        val all = d.care.sum
        if (all < 3) return null
        return Slide("warm", 6200.0, true, "서로 챙긴 말 ${all}번: " + d.warm.joinToString(", ")) { g, t, e, _ ->
            val heat = on(t, 2700, 2000); val s = 92.0; val bh = s * 1.92
            e.fill(g, e.bg); g.layer(0.34 * heat) { glow(C, e.bottom - 200, 1100.0, e.right.fill, e.all) }
            e.air(g, t, (34 * (1 - heat * 0.7)).toInt()); var x = X; var y = e.top + 500 // 얼어 있던 말이 아래에서부터 두 사람 색으로 녹는다
            for ((i, w) in d.warm.take(11).withIndex()) {
                val bw = g.width(w, s, Suite.EXTRABOLD) + 100; if (x + bw > W - X) { x = X; y += bh + 20 }; if (y + bh > e.bottom - 90) break
                val p = land(on(t, 1500 + i * 110, 800)); val melt = on(t, 2700 + (1 - (y - e.top) / (e.bottom - e.top)) * 1500, 700); val mine = i % 2 == 0; val y0 = y - (1 - p) * 60; val fill = e.person(mine).fill
                g.layer(p) { fill(Shapes.bubble(pic(x, y0, bw, bh), mine), RGB(0x3B3F4A).toward(fill, melt)); put(w, x + bw / 2, y0 + bh * 0.62, s, RGB(0xB9C0CC).toward(fill.ink, melt), Suite.EXTRABOLD, Side.CENTER) }
                x += bw + 18
            }
            e.ask(g, t, listOf("추울 때 건넨", "따뜻한 말"), e.ink); e.count(g, (all * land(on(t, 1700, 1400))).roundToInt(), all, e.top + 370, e.ink, on(t, 1700, 700), "번"); e.rise(g, "한마디씩 온도가 올라갔어요", X, e.bottom, 50.0, e.ink, on(t, 4300, 800), Suite.BOLD)
        }
    }

    private fun heart(d: Recap): Slide? {
        val said = d.loved ?: return null
        return Slide("heart", light = true, say = "반응을 제일 많이 받은 말: ${said.text}", share = false) { g, t, e, st ->
            val mine = said.mine; val who = e.person(mine); val n = said.text.letters; val f = if (n < 11) 124.0 else if (n < 24) 100.0 else 82.0; val lh = f * 1.3; val pad = f * 0.72
            e.fill(g, e.bg)
            val lines = st.keep("lines") { g.wrap(said.text, IN - pad * 2, 5, f, Suite.EXTRABOLD) }
            val w = lines.maxOf { g.width(it, f, Suite.EXTRABOLD) } + pad * 2; val bh = lines.size * lh + f * 1.05; val x = if (mine) W - X - w else X; val y = e.top + (e.bottom - e.top) * 0.5 - bh / 2
            val p = land(on(t, 1600, 1000)); val k = pop(on(t, 2700, 460))
            if (k > 0) g.layer(clamp(k) * (0.42 + 0.07 * sin(t / 500))) { glow(x + w / 2, y + bh / 2, 900.0, who.fill, e.all) }
            e.air(g, t, 30)
            if (p > 0) g.layer(p) { move(0.0, -(1 - p) * 90); fill(Shapes.bubble(pic(x, y, w, bh), mine, 72.0), who.fill); lines.forEachIndexed { i, l -> put(l, x + pad, y + f * 1.41 + i * lh, f, who.fill.ink, Suite.EXTRABOLD) } }
            said.emoji?.let { if (k > 0) g.layer { move(if (mine) x + 30 else x + w - 30, y + bh + 6); grow(k); dot(0.0, 0.0, 78.0, WHITE); put(it, 0.0, 31.0, 84.0, INK, Suite.MEDIUM, Side.CENTER) } }
            e.ask(g, t, listOf("마음을 제일", "많이 받은 말"), e.ink); e.rise(g, "${ga(who)} 한 말", X, e.bottom, 50.0, e.ink, on(t, 2900, 700), Suite.BOLD)
        }
    }

    private fun clock(d: Recap): Slide? {
        val peak = d.peak
        if (d.count <= 4 || peak == null) return null
        val words = peak.split(" "); val top = max(1, d.hours.maxOf { it.sum }).toDouble()
        return Slide("clock", 6000.0, true, "제일 많이 얘기한 시간 $peak") { g, t, e, _ ->
            e.fill(g, NIGHT); e.air(g, t, 18, PALE.dim(0.3))
            val cy = e.top + (e.bottom - e.top) * 0.53; val r0 = 232.0; val r1 = 446.0; val slot = TAU / 24; val sweep = both(on(t, 1500, 2100)) * 24; val seen = on(t, 1400, 500)
            e.ask(g, t, listOf("긴 겨울밤", "제일 잘 통하는 시간"), PALE)
            g.layer(seen) {
                ring(C, cy, r0 - 14, PALE.dim(0.16), 3.0)
                for ((at, name) in listOf(0 to "자정", 6 to "6시", 12 to "정오", 18 to "18시")) { val a = at * slot - PI / 2; put(name, C + cos(a) * 172, cy + sin(a) * 180 + 12, 33.0, e.sub, Suite.SEMIBOLD, Side.CENTER) }
            }
            d.hours.forEachIndexed { i, n -> g.layer(if (t > 3700 && i != d.peakHour) mix(1.0, 0.42, on(t, 3700, 400)) else 1.0) { spoke(this, e, cy, r0, (r1 - r0) * sqrt(n.sum / top) * pop(clamp(sweep - i)), n, i * slot - PI / 2, slot * 0.36, 5.0) } }
            val p = on(t, 3700, 700); e.rise(g, words[0], C, cy - 40, 46.0, PALE, p, Suite.BOLD, Side.CENTER); e.rise(g, words[1], C, cy + 72, 112.0, PALE, p, Suite.HEAVY, Side.CENTER); e.legend(g, e.bottom, PALE, seen)
        }
    }
}
