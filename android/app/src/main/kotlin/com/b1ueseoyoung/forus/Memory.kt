package com.b1ueseoyoung.forus

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.b1ueseoyoung.forus.core.Dates
import com.b1ueseoyoung.forus.core.Season
import com.b1ueseoyoung.forus.core.Term
import com.b1ueseoyoung.forus.core.When
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.start
import java.time.LocalDate
import java.util.UUID
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** 기억함. 날짜가 있으면 달력, 없으면 메모장 */
@Composable
fun MemoryView(place: Place, move: (Place) -> Unit, open: (Page) -> Unit, detail: (UUID) -> Unit, enlarge: (Message) -> Unit, added: (Memory) -> Unit, report: (Term) -> Unit, dismissed: (Term) -> Unit) {
    val store = LocalStore.current
    val tone = LocalTone.current
    @Composable fun RowScope.Pick(p: Place, name: String, what: String) {
        val on = place == p
        val under = if (on) tone.ours else Hue.field
        Column(Modifier.weight(1f).tap(sink = false) { move(p) }.semantics { selected = on }.drawBehind { val h = (if (on) 3 else 1.5).toFloat() * density; drawRect(under, Offset(0f, size.height - h), Size(size.width, h)) }.padding(bottom = 11.dp), Arrangement.spacedBy(1.dp)) {
            Txt(name, type(21, Suite.EXTRABOLD, -0.05, color = if (on) Hue.ink else Hue.sub)); Txt(what, type(13, Suite.SEMIBOLD, -0.035, color = Hue.sub), lines = 1, least = 0.8f)
        }
    }
    Column(Modifier.fillMaxSize()) {
        Row(Modifier.padding(start = 16.dp, end = 16.dp, top = 16.dp), Arrangement.spacedBy(10.dp)) { // 아래로 내려도 어디인지 보이게 스크롤 밖에 둔다
            Pick(Place.CALENDAR, "달력", "약속, 기념일, 그날 사진")
            Pick(Place.NOTES, "메모장", "좋아하는 거, 가고 싶은 곳")
        }
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 22.dp, bottom = 50.dp)) {
        when (place) {
            Place.CALENDAR -> {
                store.news?.let { t ->
                    Box(Modifier.padding(bottom = 22.dp)) {
                        SeasonCard(t, news = true) { report(t) }
                        Box(Modifier.align(Alignment.TopEnd).size(46.dp).tap { dismissed(t) }.semantics { contentDescription = "${t.season.label} 리포트 배너 지우기" }, Alignment.Center) { Icon(Icons.close, 18, color = if (t.season == Season.AUTUMN || t.season == Season.WINTER) Color.White else Hue.on) }
                    }
                }
                MonthView(detail, enlarge, added)
            }
            Place.NOTES -> Column(verticalArrangement = Arrangement.spacedBy(16.dp)) { listOf(false, true).forEach { me -> PadView(me) { open(Page.Memo(me)) } } }
        }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun MonthView(show: (UUID) -> Unit, enlarge: (Message) -> Unit, added: (Memory) -> Unit) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val scope = rememberCoroutineScope()
    val now = LocalDate.now()
    var month by rememberSaveable { mutableStateOf(now) }
    var day by rememberSaveable { mutableStateOf(now) }
    var adding by remember { mutableStateOf(false) }
    val near = remember { BringIntoViewRequester() }
    val grid = remember(month, store.pair) { Dates.month(month, store.pair.start?.day(), store.births) }
    val shots = remember(month, store.messages) { val first = grid.days[0].date; store.photos(first.start(), first.plusMonths(1).start()).groupBy { it.at.day() } }
    val plans = remember(store.memories) { store.memories.filter { it.time != null }.sortedBy { it.time!!.at } }
    fun turn(n: Long) { val first = month.plusMonths(n).withDayOfMonth(1); month = first; day = if (first.month == now.month && first.year == now.year) now else first }

    Row(Modifier.fillMaxWidth().height(44.dp), verticalAlignment = Alignment.CenterVertically) {
        Txt((if (month.year == now.year) "" else "${month.year}년 ") + "${month.monthValue}월", type(27, Suite.HEAVY, -0.055, digits = true), Modifier.weight(1f).semantics { heading() })
        Box(Modifier.size(42.dp, 44.dp).tap { turn(-1) }.semantics { contentDescription = "지난달" }, Alignment.Center) { Icon(Icons.back, 21) }
        Box(Modifier.size(42.dp, 44.dp).tap { turn(1) }.semantics { contentDescription = "다음 달" }, Alignment.Center) { Icon(Icons.next, 21) }
    }
    Spacer(Modifier.height(4.dp))
    Row(Modifier.fillMaxWidth().clearAndSetSemantics {}) { "일월화수목금토".forEach { Txt(it.toString(), type(12.5, Suite.SEMIBOLD, color = Hue.sub, align = TextAlign.Center), Modifier.weight(1f).height(29.dp).padding(top = 5.dp)) } }
    Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
        (List<Dates.Day?>(grid.blanks) { null } + grid.days).chunked(7).forEach { week ->
            Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                repeat(7) { i ->
                    val d = week.getOrNull(i)
                    if (d == null) Spacer(Modifier.weight(1f)) else DayCell(d, shots[d.date].orEmpty(), plans.firstOrNull { it.time!!.at.day() == d.date }, d.date == day, Modifier.weight(1f)) { day = d.date; scope.launch { delay(60); near.bringIntoView() } }
                }
            }
        }
    }
    grid.days.firstOrNull { it.date == day }?.let { d ->
        Column(Modifier.bringIntoViewRequester(near).padding(bottom = 12.dp)) {
            Row(Modifier.padding(start = 2.dp, end = 2.dp, top = 20.dp)) {
                Column(Modifier.weight(1f).padding(end = 12.dp), Arrangement.spacedBy(2.dp)) {
                    Txt(Say.day(d.date), type(20, Suite.EXTRABOLD, -0.045))
                    Txt((listOf(if (d.date == now) "오늘" else null, if (d.together > 0) "${d.together}일째" else null) + d.marks.filter { it != "${d.together}일" }).filterNotNull().joinToString(", "), type(14, Suite.SEMIBOLD, digits = true, color = Hue.sub))
                }
                Box(Modifier.padding(vertical = 4.dp).tap { adding = true }.heightIn(36.dp).background(Hue.field, CircleShape).padding(horizontal = 14.dp), Alignment.Center) { Txt("약속 적기", type(14.5, Suite.BOLD)) }
            }
            val here = plans.filter { it.time!!.at.day() == d.date }
            if (here.isNotEmpty()) Plans(here, Modifier.padding(top = 10.dp), show)
            val photos = shots[d.date].orEmpty()
            if (photos.isNotEmpty()) Row(Modifier.padding(top = 10.dp).bleed().horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp), Arrangement.spacedBy(8.dp)) {
                photos.forEachIndexed { i, s -> key(s.id) { Box(Modifier.tap { enlarge(s) }.size(132.dp).clip(RoundedCornerShape(20.dp)).semantics { contentDescription = "그날 사진 ${photos.size}장 중 ${i + 1}번째, 크게 보기" }) { PhotoView(s.id, Modifier.fillMaxSize(), 420) } } }
            }
        }
    }
    val coming = plans.filter { x -> x.time!!.at.day().let { it >= now && it != day } }
    if (coming.isNotEmpty()) { Txt("다가오는 약속", type(20, Suite.EXTRABOLD, -0.045), Modifier.padding(top = 30.dp, bottom = 10.dp).semantics { heading() }); Plans(coming, Modifier, show) }
    if (plans.isEmpty()) Txt("채팅에서 “토요일 7시에 볼까?” 같은 말을 꾹 누르고 ‘기억하기’를 누르면 달력에 들어와요. 날짜를 고르고 ‘약속 적기’로 바로 적어도 돼요.", type(15, gap = 5, color = Hue.sub, align = TextAlign.Center), Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 40.dp))

    if (adding) Sheet({ adding = false }) { done ->
        SheetBody {
            PlanForm("약속 적기", "${store.partner} 달력에도 함께 보여요.", "적기", null, "", "", When(day.start(), false), { done {} }) { name, time, place -> done { val x = store.plan(name, time, place); month = time.at.day(); day = month; added(x) } }
        }
    }
}
/** 좌우 여백을 넘어 화면 끝까지 */
private fun Modifier.bleed(): Modifier = layout { m, c -> val e = 16.dp.roundToPx(); val p = m.measure(c.copy(minWidth = c.maxWidth + 2 * e, maxWidth = c.maxWidth + 2 * e)); layout(c.maxWidth, p.height) { p.place(-e, 0) } }

@Composable
private fun DayCell(d: Dates.Day, shots: List<Message>, plan: Memory?, chosen: Boolean, modifier: Modifier, pick: () -> Unit) {
    val tone = LocalTone.current
    val plain = shots.isEmpty()
    val today = d.date == LocalDate.now()
    val label = plan?.name ?: d.marks.firstOrNull()
    // 바탕이 사진이면 흰 글자, 약속이면 어두운 글자, 아니면 화면의 글자색. 오늘은 그 색으로 동그라미를 채우고 숫자를 뒤집는다
    val paint = if (!plain) Color.White else if (plan != null) Hue.on else Hue.ink
    val flipped = if (!plain) Hue.on else if (plan != null) Color.White else Hue.canvas
    val shape = RoundedCornerShape(15.dp)
    val spoken = (listOf(Say.day(d.date), plan?.name, if (plain) null else "사진 ${shots.size}장") + d.marks).filterNotNull().joinToString(", ")
    Box(modifier.height(62.dp).tap(sink = false, run = pick).clearAndSetSemantics { contentDescription = spoken; selected = chosen; role = Role.Button; onClick { pick(); true } }.testTag("day.${d.number}").clip(shape)) {
        if (!plain) { PhotoView(shots[0].id, Modifier.fillMaxSize(), 420); Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.56f))) } else if (plan != null) Box(Modifier.fillMaxSize().background(tone.ours))
        Column(Modifier.fillMaxWidth().padding(top = 5.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Box(Modifier.widthIn(27.dp).heightIn(27.dp).then(if (today) Modifier.background(paint, CircleShape) else Modifier), Alignment.Center) { Txt("${d.number}", type(16, Suite.SEMIBOLD, digits = true, color = if (today) flipped else paint), lines = 1) }
            if (label != null) Txt(label, type(11.5, Suite.BOLD, -0.055, color = if (plan == null && plain) tone.oursDeep else paint, align = TextAlign.Center), Modifier.padding(horizontal = 2.dp), lines = 2, least = 0.8f)
        }
        if (chosen) Box(Modifier.fillMaxSize().border(2.5.dp, Hue.ink, shape))
    }
}

@Composable
private fun Plans(xs: List<Memory>, modifier: Modifier, show: (UUID) -> Unit) = Panel(modifier) {
    val tone = LocalTone.current
    xs.forEachIndexed { i, x ->
        key(x.id) {
            val at = x.time!!.at
            val left = Say.left(at)
            val about = listOfNotNull(if (left < 0) null else Say.soon(left), if (x.time.hasTime) Say.clock(at) else null, x.place?.takeIf { it !in x.name }).joinToString(", ")
            Row(Modifier.fillMaxWidth().tap(sink = false) { show(x.id) }.padding(horizontal = 12.dp, vertical = 11.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
                Column(Modifier.size(48.dp).background(tone.ours, CircleShape), Arrangement.Center, Alignment.CenterHorizontally) {
                    Txt(Say.week1(at.day()), type(11, Suite.SEMIBOLD, color = Hue.on), lines = 1); Txt("${at.day().dayOfMonth}", type(20, Suite.HEAVY, -0.045, digits = true, color = Hue.on), lines = 1)
                }
                Column(Modifier.weight(1f), Arrangement.spacedBy(1.dp)) { Txt(x.name, type(17, Suite.BOLD)); if (about.isNotEmpty()) Txt(about, type(13, digits = true, color = Hue.sub)) }
            }
            if (i < xs.lastIndex) Box(Modifier.padding(start = 72.dp).fillMaxWidth().height(1.dp).background(Hue.hairline))
        }
    }
}
