package com.b1ueseoyoung.forus

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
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
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.b1ueseoyoung.forus.core.Course
import com.b1ueseoyoung.forus.core.Play
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.letters
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.ZoneId
import java.time.temporal.TemporalAdjusters
import kotlinx.coroutines.launch

/** 같이 정하기: 룰렛, 사다리, 데이트 코스 */
@Composable
fun DecideBody(first: Play.Way, done: (Play) -> Unit) {
    val store = LocalStore.current
    val scope = rememberCoroutineScope()
    var way by remember { mutableStateOf(first) }
    var menu by remember { mutableStateOf(emptyList<String>()) }
    var chores by remember { mutableStateOf(emptyList<String>()) }
    var places by remember { mutableStateOf(emptyList<String>()) }
    var day by remember { mutableStateOf(weekend()) }
    var clock by remember { mutableStateOf(LocalTime.of(14, 0)) }
    /** 정해진 순서. by 가 없으면 직접 바꾼 순서다 */
    var course by remember { mutableStateOf<List<Course.Place>?>(null) }
    var by by remember { mutableStateOf<Store.By?>(null) }
    var busy by remember { mutableStateOf(false) }
    var asking by remember { mutableStateOf(false) }
    val start: Instant = day.atTime(clock).atZone(ZoneId.systemDefault()).toInstant()
    fun arrange() { busy = true; scope.launch { val (xs, how) = store.route(places, start); course = xs; by = how; busy = false } }
    /** 내 메모장에서 그 제목 아래 적어 둔 것. 두 사람 것을 모두 본다 */
    fun notes(list: String) = store.memories.filter { it.time == null && it.list == list }.map { it.title }.distinct()
    val small = type(14, gap = 3, color = Hue.sub)

    Column(Modifier.fillMaxWidth().fillMaxHeight(0.94f)) {
        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 28.dp, bottom = 20.dp)) {
            val xs = course
            if (way == Play.Way.COURSE && xs != null) {
                Txt("데이트 코스", type(23, Suite.EXTRABOLD, -0.05), Modifier.padding(horizontal = 4.dp).semantics { heading() })
                Txt(Say.day(day), type(15, Suite.SEMIBOLD, color = Hue.sub), Modifier.padding(start = 4.dp, end = 4.dp, top = 3.dp, bottom = 18.dp))
                Box(Modifier.fillMaxWidth().background(Hue.field, RoundedCornerShape(24.dp)).padding(18.dp)) {
                    CourseList(Course.build(xs, start)) { i -> // 한마디는 앞의 순서에 맞춘 말이라 옮기면 지운다
                        course = xs.toMutableList().apply { val a = this[i - 1].copy(tip = null); this[i - 1] = this[i].copy(tip = null); this[i] = a }; by = null
                    }
                }
                Txt(about(xs, by), type(14, gap = 4, color = Hue.sub), Modifier.padding(start = 4.dp, end = 4.dp, top = 14.dp))
                return@Column
            }
            Txt("같이 정하기", type(23, Suite.EXTRABOLD, -0.05), Modifier.padding(start = 4.dp, end = 4.dp, bottom = 16.dp).semantics { heading() })
            Row(Modifier.padding(bottom = 18.dp), Arrangement.spacedBy(7.dp)) {
                Play.Way.entries.forEach { w ->
                    val on = way == w
                    Box(Modifier.tap(!busy) { way = w }.semantics { selected = on }.heightIn(40.dp).background(if (on) Hue.ink else Hue.field, CircleShape).padding(horizontal = 14.dp), Alignment.Center) { Txt(w.label, type(15.5, Suite.BOLD, color = if (on) Hue.canvas else Hue.ink), lines = 1) }
                }
            }
            when (way) {
                Play.Way.WHEEL -> {
                    Picks(menu, "메뉴나 하고 싶은 거", way.most) { menu = it }
                    val odd = Play.clash(menu, notes("못 먹는 거"))
                    if (odd.isNotEmpty()) Txt("메모장의 못 먹는 거와 겹쳐요: ${odd.joinToString(", ")}", type(14, Suite.SEMIBOLD, color = Hue.sub), Modifier.padding(start = 4.dp, end = 4.dp, top = 12.dp))
                    Ideas("메모장에 있는 먹고 싶은 거", notes("먹고 싶은 거").filter { it.letters <= Play.LONGEST }, menu, way.most) { menu = it }
                    Ideas("자주 고르는 메뉴", listOf("한식", "중식", "일식", "양식", "분식", "치킨", "피자", "고기"), menu, way.most) { menu = it }
                }
                Play.Way.LADDER -> {
                    Picks(chores, "할 일이나 낼 것", way.most) { chores = it }
                    Txt("둘이 번갈아 나눠 맡아요. 하나만 적으면 한 사람은 통과예요.", small, Modifier.padding(start = 4.dp, end = 4.dp, top = 12.dp))
                    Ideas("자주 나누는 것", listOf("설거지", "빨래", "장보기", "청소", "운전", "밥값", "커피값"), chores, way.most) { chores = it }
                }
                Play.Way.COURSE -> {
                    Picks(places, "가고 싶은 곳", way.most, Course.LONGEST) { places = it }
                    Txt("두 곳부터 순서를 짜요. ‘영화 7시’처럼 시각을 함께 적으면 그때에 맞춰요.", small, Modifier.padding(start = 4.dp, end = 4.dp, top = 12.dp, bottom = 16.dp))
                    Panel { val now = remember { LocalDate.now() }; DayLine("날짜", day, now, now.plusYears(2)) { day = it }; Rule(); TimeLine("만나는 때", clock) { clock = it } }
                    Ideas("메모장에 있는 가고 싶은 곳", notes("가고 싶은 곳").filter { it.letters <= Course.LONGEST }, places, way.most) { places = it }
                }
            }
        }
        Column(Modifier.background(Hue.sheet).padding(horizontal = 16.dp, vertical = 10.dp), Arrangement.spacedBy(8.dp)) {
            val xs = course
            if (way == Play.Way.COURSE && xs != null) {
                WideButton("대화에 보내기", fill = Hue.ink, text = Hue.canvas) { done(Play.course(Course.build(xs, start))) }
                WideButton("다시 고르기") { course = null }
            } else {
                val ready = when (way) { Play.Way.WHEEL -> menu.size > 1; Play.Way.LADDER -> chores.isNotEmpty(); Play.Way.COURSE -> places.size > 1 } && !busy
                WideButton(when (way) { Play.Way.WHEEL -> "돌리기"; Play.Way.LADDER -> "사다리 타기"; Play.Way.COURSE -> if (busy) "순서를 짜고 있어요" else "순서 짜기" }, Modifier.alpha(if (ready) 1f else 0.35f), Hue.ink, Hue.canvas, enabled = ready) {
                    when (way) { Play.Way.WHEEL -> done(Play.wheel(menu)); Play.Way.LADDER -> done(Play.ladder(chores)); Play.Way.COURSE -> if (store.shouldAsk) asking = true else arrange() }
                }
            }
        }
    }
    if (asking) Sheet({ asking = false }) { close -> ConsentBody { close { arrange() } } }
}
/** 다가오는 토요일. 토요일 오후 2시가 지났으면 다음 주다 */
private fun weekend(): LocalDate { val now = LocalDateTime.now(); return now.toLocalDate().with(TemporalAdjusters.nextOrSame(DayOfWeek.SATURDAY)).let { if (it.atTime(14, 0) <= now) it.plusWeeks(1) else it } }

/** 누가 어떻게 정했는지와, 어림한 것이 무엇인지 */
private fun about(xs: List<Course.Place>, by: Store.By?): String {
    val lost = xs.filter { it.point == null }.map { it.name }
    val near = if (lost.size >= xs.size - 1) "적은 순서대로" else "가까운 순서로"
    val how = when (by) {
        Store.By.AI -> "AI가 정한 순서예요."
        Store.By.OFF -> "$near 정했어요."
        Store.By.USED -> "이번 달 AI를 다 써서 $near 정했어요."
        Store.By.BROKEN -> "AI에 연결하지 못해서 $near 정했어요."
        null -> "직접 바꾼 순서예요."
    }
    return how + (if (lost.size < xs.size - 1) " 이동 시간은 거리로 어림한 값이라 실제와 다를 수 있어요." else "") + if (lost.isEmpty()) "" else " 지도에서 찾지 못한 곳: ${lost.joinToString(", ")}"
}

@Composable
private fun Ideas(title: String, words: List<String>, items: List<String>, most: Int, put: (List<String>) -> Unit) {
    val left = words.filter { it !in items }.take(12)
    if (left.isEmpty()) return
    val full = items.size >= most
    Txt(title, type(14, Suite.SEMIBOLD, color = Hue.sub), Modifier.padding(start = 4.dp, end = 4.dp, top = 26.dp, bottom = 10.dp))
    Wrap(7.dp, Modifier.alpha(if (full) 0.35f else 1f)) {
        left.forEach { w -> // 하나가 빠져 나머지가 당겨져도, 읽어 주는 기능이 옆의 것을 누르지 않게 저마다 이름을 붙인다
            key(w) {
                Row(Modifier.tap(!full) { put(items + w) }.semantics { contentDescription = "$w 넣기" }.heightIn(38.dp).border(1.5.dp, Hue.hairline, CircleShape).padding(start = 11.dp, end = 14.dp), Arrangement.spacedBy(5.dp), Alignment.CenterVertically) {
                    Icon(Icons.plus, 13, color = Hue.sub); Txt(w, type(15, Suite.SEMIBOLD))
                }
            }
        }
    }
}

/** 적는 칸과, 지금까지 고른 것 */
@Composable
private fun Picks(items: List<String>, hint: String, most: Int, longest: Int = Play.LONGEST, put: (List<String>) -> Unit) {
    val tone = LocalTone.current
    var typed by remember { mutableStateOf("") }
    val full = items.size >= most
    fun add() { put(items + Play.items(typed, longest).distinct().filter { it !in items }.take(most - items.size)); typed = "" }
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(Modifier.fillMaxWidth().heightIn(52.dp).background(Hue.field, RoundedCornerShape(19.dp)).padding(start = 16.dp, end = 6.dp), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
            Field(typed, { typed = it }, if (full) "${most}개까지 넣을 수 있어요" else hint, type(16.5), Modifier.weight(1f), !full, tag = "pick", done = { if (typed.isNotBlank()) add() })
            if (typed.isNotBlank()) Box(Modifier.tap { add() }.heightIn(40.dp).background(tone.mine, RoundedCornerShape(14.dp)).padding(horizontal = 15.dp), Alignment.Center) { Txt("넣기", type(15, Suite.BOLD, color = tone.myInk)) }
        }
        if (items.isNotEmpty()) Wrap(7.dp) {
            items.forEach { x ->
                key(x) {
                    Row(Modifier.tap { put(items - x) }.semantics { contentDescription = "$x 빼기" }.heightIn(40.dp).background(tone.ours, CircleShape).padding(start = 15.dp, end = 12.dp), Arrangement.spacedBy(7.dp), Alignment.CenterVertically) {
                        Txt(x, type(15.5, Suite.BOLD, color = Hue.on)); Icon(Icons.close, 13, Modifier.alpha(0.6f), Hue.on)
                    }
                }
            }
        }
    }
}
