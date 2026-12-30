package com.b1ueseoyoung.forus

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.b1ueseoyoung.forus.core.Flag
import com.b1ueseoyoung.forus.core.RelayError
import kotlinx.coroutines.launch

private val Flag.say: String get() = when (this) {
    Flag.THREAT -> "협박하거나 괴롭혀요"
    Flag.SEXUAL -> "원하지 않는 성적인 말이나 사진을 보내요"
    Flag.SCAM -> "돈이나 개인정보를 요구해요"
    Flag.OTHER -> "다른 이유예요"
}

/** 신고. 고른 말이 있으면 그 말과 함께, 없으면 이유만 보낸다. done 이 참이면 연결도 끊는다 */
@Composable
fun FlagBody(message: Message? = null, done: (Boolean) -> Unit) {
    val store = LocalStore.current
    val tone = LocalTone.current
    val scope = rememberCoroutineScope()
    var why by remember { mutableStateOf<Flag?>(null) }
    var sent by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    var leaving by remember { mutableStateOf(false) }
    val head = type(23, Suite.EXTRABOLD, -0.05)
    val body = type(16, gap = 4, color = Hue.sub)
    SheetBody {
        Column(Modifier.padding(horizontal = 4.dp)) {
            if (sent) {
                Txt("신고를 받았어요", head)
                Txt("더 얘기하고 싶지 않으면 연결을 끊을 수 있어요. 끊으면 서로 메시지를 보낼 수 없어요.", body, Modifier.padding(top = 10.dp))
                if (why == Flag.THREAT || why == Flag.SEXUAL) Txt("급할 때는 경찰 112나 여성긴급전화 1366에서 도와줘요.", body, Modifier.padding(top = 10.dp))
                WideButton("확인", Modifier.padding(top = 22.dp), Hue.ink, Hue.canvas) { done(false) }
                Spacer(Modifier.height(8.dp))
                WideButton("연결 끊기") { leaving = true }
            } else {
                val what = when {
                    message == null -> "고른 이유를 운영자에게 보내요. 대화는 보내지 않아요."
                    message.isPhoto -> "고른 이유와 사진을 받은 때를 운영자에게 보내요. 사진은 보내지 않아요."
                    else -> "고른 이유와 이 메시지 하나를 운영자에게 보내요. 나머지 대화는 보내지 않아요."
                }
                Txt("어떤 점이 불편했어요?", head)
                Txt("$what ${store.partner}에게는 알리지 않고, 90일 뒤에 지워요.", body, Modifier.padding(top = 10.dp, bottom = 18.dp))
                Panel {
                    Flag.entries.forEach { f ->
                        if (f != Flag.THREAT) Rule()
                        Line(f.say, Modifier.tap(sink = false) { why = f }.semantics { selected = why == f }) { Box(Modifier.alpha(if (why == f) 1f else 0f)) { Icon(Icons.check, 19, color = tone.oursDeep) } }
                    }
                }
                val ready = why != null && !busy
                WideButton("신고하기", Modifier.padding(top = 18.dp).alpha(if (ready) 1f else 0.35f), Hue.ink, Hue.canvas, enabled = ready) {
                    val w = why ?: return@WideButton
                    busy = true
                    scope.launch { try { store.flag(w, message); sent = true } catch (_: RelayError) { failed = true } finally { busy = false } }
                }
            }
        }
    }
    if (failed) Ask("지금은 보낼 수 없어요. 잠시 뒤에 다시 해 볼까요?", no = null, close = { failed = false })
    if (leaving) Ask("연결 끊기", farewell(store.partner), "연결 끊기", danger = true, close = { leaving = false }) { done(true) }
}
