package com.b1ueseoyoung.forus

import android.graphics.Bitmap
import android.graphics.BlendMode
import android.graphics.DashPathEffect
import android.graphics.Path
import com.b1ueseoyoung.forus.Paint.C
import com.b1ueseoyoung.forus.Paint.INK
import com.b1ueseoyoung.forus.Paint.PALE
import com.b1ueseoyoung.forus.Paint.W
import com.b1ueseoyoung.forus.Paint.num
import com.b1ueseoyoung.forus.Pen.Side
import com.b1ueseoyoung.forus.core.RGB
import com.b1ueseoyoung.forus.core.Recap
import com.b1ueseoyoung.forus.core.Remember
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

/** 리포트를 보내는 모양. 한 장 요약은 리포트의 마지막 장과 같다 */
enum class Format(val label: String) { RECAP("한 장 요약"), TICKET("티켓"), POLAROID("폴라로이드") }
/** 넣고 뺄 수 있는 것 */
enum class Part(val label: String) { TOPICS("많이 한 얘기"), MOMENTS("함께 보낸 날"), STATS("메시지·사진 수"), QUOTE("반응 받은 말") }

private val paper = RGB(0xFDFDFC)
private val faint = RGB(0x6D727C)
private val pencil = RGB(0x23262E)

fun Stage.keepsake(g: Pen, format: Format, d: Recap) = when (format) { Format.RECAP -> poster(g, d, 2e4); Format.TICKET -> ticket(g, d); Format.POLAROID -> polaroid(g, d) }

// MARK: 티켓. 아래쪽은 두 사람의 색으로 나뉜 보관용 반쪽이고, 가운데 도장은 두 반쪽에 걸쳐 찍힌다

private fun Stage.ticket(g: Pen, d: Recap) {
    val tw = 880.0; val th = 1640.0; val x0 = (W - tw) / 2; val y0 = 118.0; val pad = 62.0; val room = tw - pad * 2; val stub = 250.0; val s = th - stub; val notch = 30.0
    val top = if (Part.TOPICS in show) d.topics.firstOrNull() else null
    val photo = photos.firstOrNull()
    var y = 0.0
    val ops = mutableListOf<(Double) -> Unit>()
    fun add(h: Double, draw: ((Double) -> Unit)? = null) { val at = y; if (draw != null) ops += { draw(it + at) }; y += h }

    add(54.0)
    if (top != null) add(50.0) { g.put("${if (today) "오늘" else word + "에"} 제일 많이 한 얘기", pad, it + 34, 34.0, faint, Suite.SEMIBOLD) }
    val title = top?.label ?: "$word 우리"
    val big = if (g.width(title, 104.0) <= room) 104.0 else 78.0
    for (l in g.wrap(title, room, 2, big, Suite.HEAVY)) add(big * 1.16) { g.put(l, pad - 4, it + big * 0.92, big, INK) }
    if (line.isNotEmpty()) { add(8.0); for (l in g.wrap(line, room, 2, 40.0, Suite.SEMIBOLD)) add(54.0) { g.put(l, pad, it + 40, 40.0, INK, Suite.SEMIBOLD) } }
    add(38.0)
    val facts = mutableListOf("날짜" to range, "우리" to together)
    if (Part.STATS in show) { facts += "메시지" to "${num(d.count)}개"; if (d.photos.isNotEmpty()) facts += "사진" to "${d.photos.size}장" }
    val widths = facts.map { g.width(it.second, 40.0, Suite.EXTRABOLD) }
    val space = min(64.0, (room - widths.sum()) / max(1, facts.size - 1))
    add(88.0) { at ->
        var x = pad
        facts.forEachIndexed { i, f -> g.put(f.first, x, at + 26, 28.0, faint, Suite.SEMIBOLD); g.put(f.second, x, at + 74, 40.0, INK, Suite.EXTRABOLD); x += widths[i] + space }
    }
    /** 다 들어가는 만큼만 적고 중간에서 자르지 않는다 */
    fun list(xs: List<String>): String { var out = xs[0]; for (x in xs.drop(1)) { if (g.width("$out, $x", 32.0, Suite.BOLD) > room - 240) break; out += ", $x" }; return out }
    val rows = mutableListOf<Pair<String, String>>()
    if (Part.TOPICS in show && d.topics.size > 1) rows += "또 많이 한 얘기" to list(d.topics.drop(1).take(3).map { "${it.label} ${it.n}" })
    if (Part.MOMENTS in show && d.walks.isNotEmpty()) rows += "함께 보낸 날" to list(d.walks.map { it.label })
    if (Part.QUOTE in show) d.loved?.let { rows += "반응 받은 말" to "“${it.text}”" }
    if (rows.isNotEmpty()) add(26.0)
    for (r in rows) add(72.0) { at ->
        g.fill(pic(pad, at, room, 2.0), INK.solid.dim(0.12)); g.put(r.first, pad, at + 48, 30.0, faint, Suite.SEMIBOLD)
        g.put(g.cut(r.second, room - 240, 32.0, Suite.BOLD), tw - pad, at + 48, 32.0, INK, Suite.BOLD, Side.RIGHT)
    }
    add(44.0)

    // 바탕은 사진을 아주 흐리게 깐 것이다
    if (photo != null) { g.cover(photo.soft(H / W), all); g.fill(all, Shades.down(H, 0.0 to 0x24000000, 1.0 to (0x94 shl 24))) } else g.fill(all, RGB(0xE9E9E6))

    val ph = s - y; val half = tw / 2
    val shape = Shapes.round(pic(0.0, 0.0, tw, th), 46.0).apply { op(Shapes.circle(0.0, s, notch), Path.Op.DIFFERENCE); op(Shapes.circle(tw, s, notch), Path.Op.DIFFERENCE) }
    g.layer {
        move(x0, y0)
        cast(shape, paper.solid, 0x57 shl 24, 60.0, 0.0, 30.0)
        clip(shape)
        if (photo != null) cover(photo, pic(0.0, 0.0, tw, ph)) else { // 사진이 없으면 두 색이 겹친 그림을 놓는다
            val r = min(ph * 0.44, 270.0); val c = ph / 2 + 14; val a = Shapes.circle(half - r * 0.6, c, r); val b = Shapes.circle(half + r * 0.6, c, r)
            fill(a, left.fill); fill(b, right.fill); a.op(b, Path.Op.INTERSECT); fill(a, ours)
        }
        for (op in ops) op(ph)
        fill(pic(0.0, s, half, stub), left.fill); fill(pic(half, s, half, stub), right.fill)
        val hole = if (left.fill.ink == right.fill.ink) left.fill.ink else INK
        dots(Path().apply { from(notch + 24, s); to(tw - notch - 20, s); from(half, s + 24); to(half, th - 14) }, hole.solid.dim(0.5), 7.0, 20.0)
        dot(half, s + stub / 2 + 4, 82.0, ours); put(together, half, s + stub / 2 + 18, fit(together, 140.0, 38.0), INK, Suite.HEAVY, Side.CENTER)
        for ((p, x, side) in listOf(Triple(left, pad, Side.LEFT), Triple(right, tw - pad, Side.RIGHT))) {
            put("보관용", x, s + 96, 28.0, p.fill.ink, Suite.SEMIBOLD, side); put(cut(p.name, half - pad - 100, 60.0, Suite.HEAVY), x, s + 170, 60.0, p.fill.ink, Suite.HEAVY, side)
        }
    }
    g.put("ForUS", C, y0 + th + 76, 36.0, if (photo == null) faint.solid else PALE.dim(0.82), Suite.BOLD, Side.CENTER)
}

// MARK: 폴라로이드. 메모장 한 장에 즉석사진을 붙이고 아래에 적은 모양

private const val RULE = 96.0
private class Spot(val x: Double, val y: Double, val w: Double, val h: Double, val turn: Double, val tape: RGB)

private fun Stage.polaroid(g: Pen, d: Recap) {
    val pics = photos.take(3); val x = 72.0; val room = W - x * 2
    if (pics.isEmpty()) return
    g.fill(all, RGB(0xFBFAF5))
    var rule = RULE; while (rule < H) { g.fill(pic(0.0, rule, W, 2.5), RGB(0x3A4878).solid.dim(0.15)); rule += RULE }
    g.fill(all, Shades.tile(Texture.grain)); daylight(g, 0.24)

    // 반응이 많은 사진이 마지막(맨 위)에 온다. 가로 사진은 와이드, 세로 사진은 미니 필름에 넣는다
    val spots = when (pics.size) {
        1 -> listOf(Spot(540.0, 836.0, 940.0, 1230.0, -0.025, ours))
        2 -> listOf(Spot(720.0, 440.0, 640.0, 700.0, 0.085, right.fill), Spot(470.0, 912.0, 930.0, 1080.0, -0.035, ours))
        else -> listOf(Spot(290.0, 416.0, 560.0, 640.0, -0.1, left.fill), Spot(778.0, 400.0, 580.0, 640.0, 0.07, right.fill), Spot(548.0, 912.0, 930.0, 1080.0, -0.035, ours))
    }
    spots.forEachIndexed { n, s -> val i = pics.lastIndex - n; val note = notes.getOrNull(i) ?: Stage.Note(); film(g, pics[i], s, if (Part.MOMENTS in show) note.label else "", note.date) }
    if (Part.QUOTE in show) d.loved?.let { sticker(g, it.text, person(it.mine).fill, it.mine) }

    val top = if (Part.TOPICS in show) d.topics.firstOrNull() else null
    val said = line.ifEmpty { top?.let { "${if (today) "오늘은" else word + "엔"} ${Remember.josa(it.label, "을", "를")} 제일 많이 했다" } ?: "$word 우리" }
    val big = max(64.0, g.fit(said, room, 84.0, Suite.BOLD)); val lead = g.wrap(said, room, 2, big, Suite.BOLD)
    val facts = mutableListOf(range)
    if (Part.STATS in show) { facts += "메시지 ${num(d.count)}개"; if (d.photos.isNotEmpty()) facts += "사진 ${d.photos.size}장" }
    var y = RULE * if (lead.size > 1) 16 else 17
    for (l in lead) {
        if (top != null && line.isEmpty() && top.label in l) { // 제일 많이 한 얘기에 형광펜
            val a = x + g.width(l.substringBefore(top.label), big, Suite.BOLD); val w = g.width(top.label, big, Suite.BOLD)
            g.layer(0.75) { fill(Path().apply { from(a - 12, y - 58); to(a + w + 14, y - 64); to(a + w + 8, y - 6); to(a - 6, y - 2); close() }, ours.solid, BlendMode.MULTIPLY) }
        }
        g.put(l, x, y - 14, big, pencil, Suite.BOLD); y += RULE
    }
    g.put(facts.joinToString(", "), x, y - 18, 46.0, pencil, Suite.MEDIUM)
    val foot = RGB(0x3C3E47); g.put("${left.name} & ${right.name}, $together", x, H - 60, 40.0, foot, Suite.BOLD); g.put("ForUS", W - x, H - 60, 40.0, foot, Suite.BOLD, Side.RIGHT)
    daylight(g, 0.08) // 사진과 글씨 위에도 같은 빛이 옅게 걸린다
}

/** 창으로 들어온 빛 */
private fun Stage.daylight(g: Pen, k: Double) = g.multiply(Texture.window, pic(-40.0, -40.0, W + 80, H + 80), k)

private fun film(g: Pen, img: Bitmap, s: Spot, label: String, date: String) {
    val wide = img.width > img.height * 1.12; val fw = if (wide) 108.0 else 54.0; val fx = if (wide) 4.5 else 4.0; val fi = if (wide) 99.0 else 46.0 // 실제 필름 치수(mm)
    val k = min(s.w / fw, s.h / 86); val w = fw * k; val h = 86 * k; val px = fx * k; val py = 7 * k; val pw = fi * k; val ph = 62 * k; val at = pic(px, py, pw, ph)
    val card = Shapes.round(pic(0.0, 0.0, w, h), k * 1.1); val glass = Shapes.round(at, k * 0.5); val shade = RGB(0x30241C).solid; val base = RGB(0xF6F4EE).solid
    g.layer {
        move(s.x, s.y); turn(s.turn); move(-w / 2, -h / 2)
        cast(card, base, shade.dim(0.34), 56.0, 20.0, 38.0); cast(card, base, shade.dim(0.3), 9.0, 2.0, 4.0)
        fill(card, Shades.slant(w, h, RGB(0xFFFEFB).solid, RGB(0xF1EEE6).solid)); fill(card, Shades.tile(Texture.grain))

        // 검정이 살짝 뜨고 밝은 곳이 따뜻한 즉석필름의 색
        val far = sqrt(pw * pw + ph * ph); val warm = RGB(0xFFFAF0).solid; val dim = RGB(0x281E32).solid
        layer {
            clip(glass); cover(img, at)
            fill(glass, RGB(0x222A3A).solid, BlendMode.LIGHTEN); fill(glass, RGB(0xFFF5E6).solid, BlendMode.MULTIPLY)
            fill(glass, Shades.round(px + pw * 0.45, py + ph * 0.4, 0.0, far * 0.34, warm.dim(0.2), warm.dim(0.0)), BlendMode.SCREEN)
            fill(glass, Shades.round(px + pw / 2, py + ph / 2, min(pw, ph) * 0.4, far * 0.55, dim.dim(0.0), dim.dim(0.36)), BlendMode.MULTIPLY)
        }
        line(glass, RGB(0x14121A).solid.dim(0.36), 3.0)

        val size = min(k * 5, 60.0); val low = py + ph + (h - py - ph) * 0.62; val dw = if (date.isEmpty()) 0.0 else width(date, size * 0.74, Suite.MEDIUM)
        if (date.isNotEmpty()) put(date, px + pw - 6, low, size * 0.74, pencil, Suite.MEDIUM, Side.RIGHT)
        if (label.isNotEmpty()) put(cut(label, pw - dw - 30, size, Suite.BOLD), px + 6, low, size, pencil, Suite.BOLD)
    }
    // 종이테이프
    val tw = max(150.0, min(w * 0.34, 230.0)); val th = 58.0
    g.layer(0.84) {
        move(s.x + sin(s.turn) * (h / 2 - 8), s.y - cos(s.turn) * (h / 2 - 8)); turn(s.turn - 0.07)
        cast(Path().apply {
            from(-tw / 2, -th / 2); to(tw / 2, -th / 2)
            for (i in 1..8) to(tw / 2 - if (i % 2 == 1) 7 else 0, -th / 2 + th * i / 8)
            for (i in 8 downTo 0) to(-tw / 2 + if (i % 2 == 1) 7 else 0, -th / 2 + th * i / 8)
            close()
        }, s.tape.solid, RGB(0x282018).solid.dim(0.22), 7.0, 0.0, 3.0)
        layer(0.36) { fill(pic(-tw / 2 + 8, -th / 2, tw - 16, 9.0), PALE) }
    }
}
/** 반응 받은 말: 그 사람 색의 말풍선 스티커 */
private fun sticker(g: Pen, text: String, color: RGB, mine: Boolean) {
    val lines = g.wrap(text, 520.0, 2, 46.0, Suite.BOLD); val w = lines.maxOf { g.width(it, 46.0, Suite.BOLD) } + 72; val h = lines.size * 62.0 + 44; val x = if (mine) -w else 0.0
    g.layer {
        move(if (mine) 1000.0 else 80.0, 1130.0); turn(if (mine) 0.05 else -0.05)
        cast(Shapes.bubble(pic(x - 11, -11.0, w + 22, h + 22), mine, 48.0), PALE, RGB(0x30241C).solid.dim(0.36), 18.0, 0.0, 8.0)
        fill(Shapes.bubble(pic(x, 0.0, w, h), mine, 38.0), color)
        lines.forEachIndexed { n, l -> put(l, x + 36, 68 + n * 62.0, 46.0, color.ink, Suite.BOLD) }
    }
}
/** 점을 이은 선 */
private fun Pen.dots(p: Path, color: Int, width: Double, gap: Double) = line(p, color, width, DashPathEffect(floatArrayOf(0.1f, gap.toFloat()), 0f))
