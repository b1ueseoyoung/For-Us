package com.b1ueseoyoung.forus

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.b1ueseoyoung.forus.core.Dates
import com.b1ueseoyoung.forus.core.Remember
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.start
import java.time.LocalDate

/** 내 프로필 */
@Composable
fun MeView(back: () -> Unit, open: (Page) -> Unit) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val me = store.pair.me
    val there = Tone(store.pair.you.tint, me.tint, false) // 상대 화면에서 보는 색
    var name by remember { mutableStateOf(me.name) }
    var line by remember { mutableStateOf(me.line) }
    var picking by remember { mutableStateOf(false) }
    DisposableEffect(Unit) { store.editing = true; onDispose { store.editing = false; store.settle() } } // 다 고친 뒤에 한 번만 보낸다
    PageFrame("내 프로필", back) {
        Box(Modifier.fillMaxWidth().padding(bottom = 20.dp), Alignment.Center) { Avatar(me.name, tone.mine, 116, tone.myInk) }
        Panel {
            LineField("이름", me.name, 10, name, { name = it; val s = it.trim(); if (s.isNotEmpty() && s != store.pair.me.name) store.edit { copy(me = this.me.copy(name = s)) } }); Rule()
            LineField("한마디", "지금 뭐 해?", 16, line, { line = it; val s = it.trim(); if (s != store.pair.me.line) store.edit { copy(me = this.me.copy(line = s)) } }); Rule()
            Line("생일", Modifier.tap(sink = false) { picking = true }) { Value(me.birth?.let { Say.full(it.day()) } ?: "적어 두기") }
        }
        Panel(Modifier.padding(top = 12.dp)) {
            val names = remember(store.messages) { store.pastTerms.filter { store.count(it) > 0 }.take(3).joinToString(", ") { it.season.label } }
            Line("지난 리포트", Modifier.tap(sink = false) { open(Page.Past) }) { Value(names.ifEmpty { "아직 없어요" }, true) }
        }
        Heading("내 색")
        Swatches(me.tint) { t -> store.edit { copy(me = this.me.copy(tint = t)) } }
        Row(Modifier.padding(start = 2.dp, end = 2.dp, top = 18.dp), Arrangement.spacedBy(16.dp), Alignment.CenterVertically) {
            Rings(Modifier.width(86.dp))
            val you = store.pair.you.tint
            Txt(if (me.tint == you) "둘 다 ${Remember.josa(me.tint.label, "이라서", "라서")} ${store.partner} 색은 조금 옅게 보여요. 겹친 가운데가 우리 색이에요." else "${store.partner}의 ${Remember.josa(you.label, "과", "와")} 겹친 가운데가 우리 색이에요.", type(14.5, gap = 4, color = Hue.sub))
        }
        Heading("${store.partner} 화면에는 이렇게 보여요")
        Row(Modifier.semantics(true) {}.height(46.dp).background(there.yours, CircleShape).padding(start = 5.dp, end = 22.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Avatar(me.name, Color.White.copy(alpha = 0.6f), 36)
            Column { Txt(me.name, type(15.5, Suite.EXTRABOLD, -0.035, color = there.yourInk), lines = 1); if (me.line.isNotEmpty()) Txt(me.line, type(12.5, color = there.yourInk), lines = 1) }
        }
        Panel(Modifier.padding(top = 30.dp)) { Line("설정", Modifier.tap(sink = false) { open(Page.Settings) }) { Value("", true) } }
    }
    if (picking) Sheet({ picking = false }) { done ->
        val birth = me.birth
        DayBody("내 생일", birth?.day() ?: LocalDate.of(2000, 1, 1), if (birth == null) null else ({ done { store.edit { copy(me = this.me.copy(birth = null)) } } })) { d -> done { store.edit { copy(me = this.me.copy(birth = d.start())) } } }
    }
}

/** 상대 프로필. 띠의 왼쪽을 누르면 열린다 */
@Composable
fun PartnerView(back: () -> Unit, open: (Page) -> Unit) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val you = store.pair.you
    var nick by remember { mutableStateOf(store.pair.nick ?: "") }
    Bars(tone.yourInk == Hue.on) // 시계와 배터리가 상대의 색 위에 놓인다
    PageFrame("", back, tone.yours, tone.yourInk) {
        Column(Modifier.bleedTop().fillMaxWidth().background(tone.yours).padding(20.dp).height(210.dp), Arrangement.SpaceBetween) {
            Box(Modifier.fillMaxWidth().weight(1f).clearAndSetSemantics {}, Alignment.Center) { Txt(you.name.take(1), type(110, Suite.HEAVY, color = tone.yourInk), lines = 1) }
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) { Txt(store.partner, type(34, Suite.HEAVY, -0.055, color = tone.yourInk)); if (you.line.isNotEmpty()) Txt(you.line, type(17, Suite.SEMIBOLD, color = tone.yourInk)) }
        }
        Spacer(Modifier.height(16.dp))
        Panel {
            LineField("내가 부르는 이름", you.name, 10, nick, { nick = it; val s = it.trim(); if (s != (store.pair.nick ?: "")) store.edit { copy(nick = s.ifEmpty { null }) } }, "나에게만 이렇게 보여요"); Rule()
            Line("생일", Modifier.semantics(true) {}) { Value(birthday(store) ?: "아직 적지 않았어요") }
        }
        Spacer(Modifier.height(16.dp))
        PadView(false) { open(Page.Memo(false)) }
    }
}
/** 화면 틀의 위와 좌우 여백까지 채운다 */
private fun Modifier.bleedTop(): Modifier = layout { m, c -> val e = 16.dp.roundToPx(); val t = 12.dp.roundToPx(); val w = c.maxWidth + 2 * e; val p = m.measure(c.copy(minWidth = w, maxWidth = w)); layout(c.maxWidth, p.height - t) { p.place(-e, -t) } }
private fun birthday(store: Store): String? {
    val b = store.pair.you.birth?.day() ?: return null
    val now = LocalDate.now()
    val m = Dates.milestones(now, now, listOf(Dates.Birthday("생일", b))).firstOrNull { it.label == "생일" } ?: return null
    return "${Say.short(m.at)}, ${Say.soon(m.left)}"
}

/** 우리. 띠의 오른쪽을 누르면 열린다 */
@Composable
fun UsView(back: () -> Unit) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val start = store.pair.start?.day() ?: LocalDate.now()
    var picking by remember { mutableStateOf(false) }
    PageFrame("우리", back) {
        Row(Modifier.fillMaxWidth().padding(top = 6.dp, bottom = 16.dp), Arrangement.spacedBy((-23).dp, Alignment.CenterHorizontally)) {
            @Composable fun Face(name: String, color: Color, ink: Color) = Box(Modifier.background(Hue.canvas, CircleShape).padding(5.dp)) { Avatar(name, color, 128, ink) }
            Face(store.partner, tone.yours, tone.yourInk); Face(store.pair.me.name, tone.mine, tone.myInk)
        }
        Column(Modifier.fillMaxWidth().padding(bottom = 24.dp).semantics(true) {}, Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) {
            Txt("${store.dayNumber}일째", type(48, Suite.HEAVY, -0.055, digits = true)); Txt("${store.partner} & ${store.pair.me.name}", type(16, Suite.SEMIBOLD, color = Hue.sub))
        }
        Panel { Line("사귄 날", Modifier.tap(sink = false) { picking = true }, "두 사람 화면이 함께 바뀌어요") { Value(Say.full(start)) } }
        Heading("다가오는 날")
        Panel {
            val days = Dates.milestones(start, LocalDate.now(), store.births)
            days.forEachIndexed { i, m -> Line(m.label, Modifier.semantics(true) {}, Say.day(m.at)) { Value(Say.soon(m.left)) }; if (i < days.lastIndex) Rule() }
        }
    }
    if (picking) Sheet({ picking = false }) { done -> DayBody("사귄 날", start) { d -> done { store.since(d) } } }
}
