package com.b1ueseoyoung.forus

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.provider.CalendarContract
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.b1ueseoyoung.forus.core.Remember
import com.b1ueseoyoung.forus.core.When
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.start
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZoneOffset
import java.util.UUID

sealed interface DetailAct {
    data class Jump(val id: UUID) : DetailAct
    data class Calendar(val x: Memory) : DetailAct
    data class Forget(val id: UUID) : DetailAct
}

/** 약속이나 메모를 누르면 올라오는 판. 열어 둔 사이 상대가 지워도 열 때의 값이 그대로 보인다 */
@Composable
fun DetailCard(opened: Memory, act: (DetailAct) -> Unit) {
    val store = LocalStore.current
    var x by remember { mutableStateOf(opened) }
    var editing by remember { mutableStateOf(false) }
    var photo by remember { mutableStateOf<Message?>(null) }
    val time = x.time
    SheetBody {
        if (editing && time != null) {
            PlanForm("약속 고치기", "${store.partner} 달력도 함께 바뀌어요.", "저장", x.name, x.name, x.place ?: "", time, { editing = false }) { name, at, place ->
                store.change(x.id, name, at, place); store.memory(x.id)?.let { x = it }; editing = false
            }
            return@SheetBody
        }
        val shots = remember(x) { time?.at?.day()?.let { d -> store.photos(d.start(), d.plusDays(1).start()).take(3) }.orEmpty() }
        if (shots.isNotEmpty()) Row(Modifier.padding(bottom = 18.dp).height(220.dp).clip(RoundedCornerShape(22.dp)), Arrangement.spacedBy(4.dp)) {
            shots.forEach { s -> PhotoView(s.id, Modifier.weight(1f).tap(sink = false) { photo = s }.semantics { contentDescription = "그날 주고받은 사진, 크게 보기" }.fillMaxSize(), 900) }
        }
        Txt(x.name, type(23, Suite.EXTRABOLD, -0.05), Modifier.padding(start = 4.dp, end = 4.dp, bottom = 10.dp))
        if (time != null) Column(Modifier.padding(start = 4.dp, end = 4.dp, bottom = 16.dp), Arrangement.spacedBy(4.dp)) {
            val small = type(14, digits = true, color = Hue.sub)
            Txt(listOfNotNull(Say.title(time.at), if (time.hasTime) Say.clock(time.at) else null, x.place?.takeIf { it !in x.name }).joinToString(", "), small)
            Txt("${if (x.mine) "내가" else Remember.josa(store.partner, "이", "가")} 넣은 약속이에요. 둘 다 볼 수 있어요.", small)
        }
        val said = remember(x.from) { store.message(x.from) }
        if (said != null) Column(Modifier.padding(start = 4.dp, end = 4.dp, bottom = 18.dp).semantics(true) {}, Arrangement.spacedBy(7.dp)) {
            BubbleBody(said, true)
            Txt("${if (said.mine) "나" else store.partner}, ${Say.stamp(said.at)} ${Say.clock(said.at)}", type(13, color = Hue.sub), Modifier.padding(horizontal = 4.dp))
        }
        Panel {
            if (said != null) { Item(Icons.bubble, "대화에서 보기") { act(DetailAct.Jump(said.id)) }; Rule() }
            if (time != null) {
                Item(Icons.pencil, "고치기") { editing = true }; Rule()
                if (Say.left(time.at) >= 0) { Item(Icons.calendarAdd, "캘린더에 추가") { act(DetailAct.Calendar(x)) }; Rule() }
            }
            Item(Icons.trash, if (time == null) "지우기" else "두 사람 달력에서 지우기") { act(DetailAct.Forget(x.id)) }
        }
    }
    photo?.let { m -> Dialog({ photo = null }, DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)) { PhotoPage(m) { photo = null } } }
}
@Composable
private fun Item(icon: ImageVector, title: String, run: () -> Unit) = Row(Modifier.fillMaxWidth().tap(sink = false, run = run).heightIn(56.dp).padding(horizontal = 17.dp), Arrangement.spacedBy(13.dp), Alignment.CenterVertically) {
    Box(Modifier.width(24.dp), Alignment.Center) { Icon(icon, 22) }
    Txt(title, type(16, Suite.SEMIBOLD))
}

/** 약속을 적거나 고치는 양식. was 는 고치기 전의 이름이다. 이름을 비워 두면 그대로 쓰고, 새 약속이면 이름을 적어야 넣을 수 있다 */
@Composable
fun ColumnScope.PlanForm(title: String, note: String, ok: String, was: String?, name: String, place: String, time: When, cancel: () -> Unit, save: (String, When, String?) -> Unit) {
    var called by remember { mutableStateOf(name) }
    var where by remember { mutableStateOf(place) }
    var day by remember { mutableStateOf(time.at.day()) }
    var timed by remember { mutableStateOf(time.hasTime) }
    var clock by remember { mutableStateOf(if (time.hasTime) time.at.atZone(ZoneId.systemDefault()).toLocalTime() else LocalTime.NOON) } // 시간이 없던 약속은 정오부터 고른다
    val named = called.trim().ifEmpty { was }
    Txt(title, type(23, Suite.EXTRABOLD, -0.05), Modifier.padding(start = 4.dp, end = 4.dp, bottom = 14.dp))
    Panel {
        LineField("이름", was ?: "영화 보기", 30, called, { called = it }); Rule()
        LineField("장소", "적어 두기", 30, where, { where = it }); Rule()
        val now = remember { LocalDate.now() }
        DayLine("날짜", day, minOf(day, now.minusYears(30)).withDayOfYear(1), now.plusYears(10)) { day = it }; Rule()
        Toggle("시간 정하기", timed) { timed = it }
        if (timed) { Rule(); TimeLine("몇 시", clock) { clock = it } }
    }
    Txt(note, type(14, color = Hue.sub), Modifier.padding(start = 4.dp, end = 4.dp, top = 12.dp, bottom = 18.dp))
    WideButton(ok, Modifier.alpha(if (named == null) 0.35f else 1f), Hue.ink, Hue.canvas, enabled = named != null) {
        save(named ?: return@WideButton, When(if (timed) day.atTime(clock).atZone(ZoneId.systemDefault()).toInstant() else day.start(), timed), where.trim().ifEmpty { null })
    }
    Spacer(Modifier.height(8.dp))
    WideButton("취소", run = cancel)
}

/** 휴대폰의 캘린더 앱에서 약속을 적는 화면을 연다. 캘린더를 볼 권한은 묻지 않는다. 앱이 없으면 false */
fun add(context: Context, x: Memory): Boolean {
    val time = x.time ?: return false
    // 하루 종일인 일정은 그 날짜의 세계 표준시 자정으로 적는다
    val from: Instant = if (time.hasTime) time.at else time.at.day().atStartOfDay(ZoneOffset.UTC).toInstant()
    val intent = Intent(Intent.ACTION_INSERT, CalendarContract.Events.CONTENT_URI).putExtra(CalendarContract.Events.TITLE, x.name).putExtra(CalendarContract.Events.EVENT_LOCATION, x.place)
        .putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, from.toEpochMilli()).putExtra(CalendarContract.EXTRA_EVENT_END_TIME, from.plusSeconds(if (time.hasTime) 3600 else 86400).toEpochMilli()).putExtra(CalendarContract.EXTRA_EVENT_ALL_DAY, !time.hasTime)
    return try { context.startActivity(intent); true } catch (_: ActivityNotFoundException) { false }
}
