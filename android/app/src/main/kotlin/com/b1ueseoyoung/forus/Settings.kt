package com.b1ueseoyoung.forus

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.b1ueseoyoung.forus.core.Dates
import com.b1ueseoyoung.forus.core.RelayError
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.start
import java.time.Instant
import java.time.LocalDate
import kotlinx.coroutines.launch

object Notify {
    /** 휴대폰 설정에서 이 앱의 알림을 막아 두었는지 */
    fun blocked(context: Context): Boolean = !context.getSystemService(NotificationManager::class.java).areNotificationsEnabled()
    fun settings(context: Context) = context.startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName))
}

private enum class Leaving(val title: String) {
    LOGOUT("로그아웃"), UNLINK("연결 끊기"), ERASE("계정 삭제");
    fun say(partner: String) = when (this) {
        LOGOUT -> "대화는 이 휴대폰에 남아 있어요. 다시 로그인하면 이어져요."
        UNLINK -> "이 휴대폰의 대화와 사진, 기억함이 모두 지워지고 되돌릴 수 없어요. $partner 휴대폰에 있는 대화는 지워지지 않아요."
        ERASE -> "계정과 이 휴대폰의 대화, 사진, 기억함이 모두 지워지고 되돌릴 수 없어요. 구독은 Google Play에서 따로 해지해야 해요."
    }
}

/** 설정. 내 프로필의 맨 아래 줄에서 들어간다 */
@Composable
fun SettingsView(back: () -> Unit, open: (Page) -> Unit) {
    val store = LocalStore.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var asking by remember { mutableStateOf<Leaving?>(null) }
    var consent by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var note by remember { mutableStateOf<String?>(null) }
    var blocked by remember { mutableStateOf(false) }
    val permit = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { blocked = !it }
    LaunchedEffect(Unit) { store.count() }
    LifecycleResumeEffect(Unit) { if (store.live) blocked = Notify.blocked(context); onPauseOrDispose {} } // 휴대폰 설정에서 바꾸고 돌아올 수 있다

    fun notify(bell: Boolean, shows: Boolean) { scope.launch { try { store.notify(bell, shows) } catch (_: RelayError) { note = OFFLINE } } }
    fun bell(on: Boolean) {
        if (blocked && Build.VERSION.SDK_INT >= 33 && (context as? Activity)?.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS) == true) return permit.launch(Manifest.permission.POST_NOTIFICATIONS)
        if (blocked) return Notify.settings(context)
        notify(on, store.prefs.shows)
    }
    fun lock(on: Boolean) {
        if (!on) return store.prefer { copy(lock = false) }
        val activity = context as? Activity ?: return
        scope.launch { when (Lock.owner(activity)) { null -> note = "휴대폰에 암호가 있어야 화면을 잠글 수 있어요"; true -> store.prefer { copy(lock = true) }; false -> {} } }
    }
    fun run(a: Leaving) {
        busy = true
        scope.launch { try { when (a) { Leaving.LOGOUT -> store.logout(); Leaving.UNLINK -> store.unlink(); Leaving.ERASE -> store.erase() } } catch (_: RelayError) { note = OFFLINE } finally { busy = false } }
    }
    val ai = when {
        store.adult == false -> "만 18세부터 쓸 수 있어요. 지금은 이 휴대폰 안에서 정리해요"
        !store.sends -> "꺼 두면 이 휴대폰 안에서만 정리해요"
        store.plus.until != null -> "구독 중이라 마음껏 쓸 수 있어요"
        else -> store.plus.left?.let { "이번 달 ${it}번 남았어요" } ?: "고른 메시지와 장소만 Google AI로 보내요"
    }

    PageFrame("설정", back) {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Panel {
                Line("화면과 글자", Modifier.tap(sink = false) { open(Page.Look) }) { Value("", true) }; Rule()
                Toggle("화면 잠금", store.prefs.lock, "앱을 열 때 지문이나 암호로 확인해요", flip = ::lock)
            }
            Panel {
                Toggle("새 메시지 알림", store.prefs.bell && !blocked, if (blocked) "휴대폰 설정에서 꺼져 있어요" else null, flip = ::bell); Rule()
                Toggle("알림과 위젯에 내용 보이기", store.prefs.shows, "꺼 두면 ‘메시지를 보냈어요’라고만 보여요") { notify(store.prefs.bell, it) }
            }
            if (store.thinks) Panel(Modifier.alpha(if (store.adult == false) 0.5f else 1f)) { Toggle("AI로 정리하기", store.sends, ai, store.adult != false) { on -> if (on) consent = true else store.edit { copy(ai = false) } } }
            Panel {
                if (store.shop != null && (store.adult != false || store.plus.until != null)) { Line("ForUS Pro", Modifier.tap(sink = false) { open(Page.Pro) }) { Value(if (store.plus.until == null) "" else "구독 중", true) }; Rule() }
                Line("개인정보 처리방침", Modifier.tap(sink = false) { open(Page.Privacy) }) { Value("", true) }
            }
            Panel(Modifier.alpha(if (busy) 0.5f else 1f)) {
                @Composable fun Leave(a: Leaving) = Line(a.title, Modifier.tap(!busy, sink = false) { asking = a })
                if (store.door != null) { Leave(Leaving.LOGOUT); Rule() }
                Leave(Leaving.UNLINK)
                if (store.door != null) { Rule(); Leave(Leaving.ERASE) }
            }
            Txt("버전 ${BuildConfig.VERSION_NAME}", type(13, color = Hue.sub), Modifier.padding(horizontal = 2.dp))
        }
    }
    if (consent) Sheet({ consent = false }) { done -> ConsentBody { done {} } }
    asking?.let { a -> Ask(a.title, a.say(store.partner), a.title, danger = true, close = { asking = null }) { run(a) } }
    note?.let { Ask(it, no = null, close = { note = null }) }
}
private const val OFFLINE = "지금은 할 수 없어요. 인터넷이 끊겼을 수 있어요."

/** AI 로 보내도 되는지 묻고, 동의하면 쓸 수 있는 나이인지 확인한다. 처음 기억하기를 누를 때와, 설정에서 켤 때 뜬다 */
@Composable
fun ConsentBody(done: () -> Unit) {
    val store = LocalStore.current
    var step by remember { mutableStateOf(0) } // 묻기, 나이, 아직 어림
    var born by remember { mutableStateOf(store.pair.me.birth?.day()) } // 고르기 전에는 비워 두어 처음 보이는 날짜로 그냥 넘어가지 않게 한다
    fun answer(yes: Boolean) {
        if (yes && store.adult != true) { step = if (store.adult == null) 1 else 2; return }
        store.edit { copy(ai = yes) }; done()
    }
    SheetBody {
        Column(Modifier.padding(horizontal = 4.dp)) {
            val head = type(23, Suite.EXTRABOLD, -0.05)
            when (step) {
                0 -> {
                    Txt("AI로 정리할까요?", head)
                    Txt("선택한 메시지와 장소만 일회성 분석되며 서버 저장 및 AI 학습에 사용되지 않습니다.", type(16, Suite.SEMIBOLD, gap = 4), Modifier.padding(top = 10.dp))
                    Column(Modifier.padding(top = 16.dp, bottom = 22.dp), Arrangement.spacedBy(9.dp)) {
                        listOf(
                            "‘기억하기’로 고른 메시지 하나, 또는 데이트 코스에 적은 장소와 시간만 Google LLC(미국)의 AI로 보내요. 나머지 대화는 보내지 않아요.",
                            "전화번호, 이메일, 비밀번호, 계좌번호, 카드번호, 주민등록번호, 상세 주소는 가리고 보내요.",
                            "Google은 부정 사용을 막으려고 보낸 내용을 최대 55일 동안 보관할 수 있어요.",
                            "동의하지 않아도 이 휴대폰 안에서 정리해 드려요. 설정에서 언제든 바꿀 수 있어요.",
                        ).forEach { Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { Txt("·", type(14.5, color = Hue.sub), Modifier.clearAndSetSemantics {}); Txt(it, type(14.5, gap = 3, color = Hue.sub)) } }
                    }
                    WideButton("동의하고 AI로 정리하기", fill = Hue.ink, text = Hue.canvas) { answer(true) }
                    Spacer(Modifier.height(8.dp))
                    WideButton("AI 없이 정리하기") { answer(false) }
                }
                1 -> {
                    val now = remember { LocalDate.now() }
                    Txt("언제 태어났어요?", head)
                    Txt("AI로 정리하기를 쓸 수 있는 나이인지 확인할게요. 여기에 적은 날짜는 이 휴대폰에만 남아요.", type(16, gap = 4, color = Hue.sub), Modifier.padding(top = 10.dp))
                    DayWheels(born ?: now, PAST, now, Modifier.padding(vertical = 12.dp)) { born = it }
                    val b = born
                    WideButton(b?.let { "${Say.full(it)}이에요" } ?: "확인", Modifier.alpha(if (b == null) 0.35f else 1f), Hue.ink, Hue.canvas, enabled = b != null) {
                        val day = Dates.grown(b ?: return@WideButton)
                        store.edit { copy(grown = day.start(), ai = day <= LocalDate.now()) }
                        if (store.sends) done() else step = 2
                    }
                }
                else -> {
                    Txt("만 18세부터 쓸 수 있어요", head)
                    Txt("그때까지는 AI 없이 이 휴대폰 안에서 정리해 드려요. 다른 기능은 그대로 쓸 수 있어요.", type(16, gap = 4, color = Hue.sub), Modifier.padding(top = 10.dp, bottom = 22.dp))
                    WideButton("확인", fill = Hue.ink, text = Hue.canvas, run = done)
                }
            }
        }
    }
}

/** 구독 */
@Composable
fun ProView(back: () -> Unit, open: (Page) -> Unit) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var offers by remember { mutableStateOf<List<Offer>?>(null) }
    var pick by remember { mutableStateOf<String?>(null) }
    var busy by remember { mutableStateOf(false) }
    var says by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(Unit) { val xs = try { store.shop?.offers() } catch (_: RelayError) { null }.orEmpty(); offers = xs; pick = xs.lastOrNull()?.id }
    fun act(none: String?, work: suspend () -> Instant?) {
        busy = true
        scope.launch { try { val until = work(); if (until != null) store.bought(until) else says = none } catch (_: RelayError) { says = "Google Play에 연결하지 못했어요. 잠시 뒤에 다시 해 볼까요?" } finally { busy = false } }
    }
    PageFrame("ForUS Pro", back) {
        Column(Modifier.padding(horizontal = 4.dp).alpha(if (busy) 0.5f else 1f)) {
            Rings(Modifier.width(104.dp))
            Txt("한 사람만 구독하면\n둘 다 쓸 수 있어요", type(30, Suite.HEAVY, -0.055), Modifier.padding(top = 22.dp))
            Txt("AI로 정리하기를 횟수 제한 없이 써요. 구독하지 않으면 한 사람이 한 달에 30번까지 쓸 수 있어요. AI는 만 18세부터 쓸 수 있어요.", type(16, gap = 4, color = Hue.sub), Modifier.padding(top = 12.dp, bottom = 28.dp))
            val until = store.plus.until
            val xs = offers
            if (until != null) Panel { Line("구독 중") { Value(if (until.day().year > 2900) "" else "${Say.full(until.day())}까지") } }
            else if (xs == null) Box(Modifier.fillMaxWidth().padding(vertical = 40.dp), Alignment.Center) { Busy() }
            else if (xs.isEmpty()) Txt("지금은 가격을 불러올 수 없어요.", type(15, color = Hue.sub))
            else {
                xs.forEach { o ->
                    val shape = RoundedCornerShape(19.dp)
                    Row(Modifier.padding(bottom = 8.dp).fillMaxWidth().tap(!busy) { pick = o.id }.semantics { selected = o.id == pick }.heightIn(68.dp).background(Hue.field, shape).then(if (o.id == pick) Modifier.border(2.5.dp, tone.oursDeep, shape) else Modifier).padding(horizontal = 18.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
                        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) { Txt(o.name, type(17, Suite.BOLD)); o.note?.let { Txt(it, type(13.5, color = Hue.sub)) } }
                        Txt(o.price, type(17, Suite.EXTRABOLD, digits = true))
                    }
                }
                WideButton("구독하기", Modifier.padding(top = 10.dp), Hue.ink, Hue.canvas, enabled = !busy) { act(null) { store.shop?.buy(pick ?: "", context) } }
                Txt("구독은 자동으로 이어지고, 다음 결제일 전까지 Google Play의 구독 화면에서 해지할 수 있어요.", type(13, gap = 3, color = Hue.sub), Modifier.padding(top = 14.dp))
            }
            Wrap(18.dp, Modifier.padding(top = 14.dp)) {
                @Composable fun Small(word: String, run: () -> Unit) = Box(Modifier.tap(!busy, run = run).heightIn(40.dp), Alignment.Center) { Txt(word, type(14, Suite.SEMIBOLD, color = Hue.sub)) }
                Small("구독 복원") { act("복원할 구독이 없어요.") { store.shop?.restore() } }
                Small("이용약관") { runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/intl/ko_kr/about/play-terms/"))) } }
                Small("개인정보 처리방침") { open(Page.Privacy) }
            }
        }
    }
    says?.let { Ask(it, no = null, close = { says = null }) }
}

/** 화면과 글자. 고르는 대로 위의 대화가 바뀐다 */
@Composable
fun LookView(back: () -> Unit) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val name = listOf("가장 작게", "작게", "보통", "조금 크게", "크게", "더 크게", "가장 크게")[(store.prefs.size + 2).coerceIn(0, 6)]
    PageFrame("화면과 글자", back) {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            // 가장 크게 해도 넘치지 않는 높이로 고정해서, 아래의 막대가 손가락 밑에서 움직이지 않게 한다
            Column(Modifier.fillMaxWidth().height(216.dp).clearAndSetSemantics {}, Arrangement.spacedBy(14.dp, Alignment.CenterVertically)) {
                listOf("토요일에 뭐 할까?" to false, "우동 먹으러 가자" to true).forEach { (text, mine) ->
                    Box(Modifier.fillMaxWidth(), if (mine) Alignment.CenterEnd else Alignment.CenterStart) { ChatSize { Box(Modifier.widthIn(max = 300.dp).background(tone.bubble(mine), bubbleShape(mine, true))) { BubbleText(text, mine) } } }
                }
            }
            Panel {
                Line("대화 글자 크기", note = "대화와 입력칸에만 적용돼요") { Value(name) }
                Row(Modifier.padding(start = 17.dp, end = 17.dp, bottom = 12.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
                    Txt("가", type(14, Suite.SEMIBOLD), Modifier.clearAndSetSemantics {})
                    Steps((store.prefs.size + 2).coerceIn(0, 6), 7, "대화 글자 크기", name, Modifier.weight(1f)) { store.prefer { copy(size = it - 2) } }
                    Txt("가", type(25, Suite.SEMIBOLD), Modifier.clearAndSetSemantics {})
                }
            }
            Panel {
                listOf(Store.Prefs.Shade.PHONE to "휴대폰 설정대로", Store.Prefs.Shade.LIGHT to "밝게", Store.Prefs.Shade.DARK to "어둡게").forEachIndexed { i, (s, title) ->
                    if (i > 0) Rule()
                    Line(title, Modifier.tap(sink = false) { store.prefer { copy(shade = s) } }.semantics { selected = s == store.prefs.shade }) { if (s == store.prefs.shade) Icon(Icons.check, 20, color = tone.oursDeep) }
                }
            }
        }
    }
}
