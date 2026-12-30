package com.b1ueseoyoung.forus

import android.graphics.Bitmap
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import com.b1ueseoyoung.forus.core.Term
import com.b1ueseoyoung.forus.core.cut
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** 리포트를 보내기 전에 모양과 사진, 넣을 것을 고른다 */
@Composable
fun StudioView(term: Term, close: () -> Unit) {
    val store = LocalStore.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var format by remember { mutableStateOf(Format.RECAP) }
    var today by remember { mutableStateOf(false) }
    var show by remember { mutableStateOf(setOf(Part.TOPICS, Part.MOMENTS, Part.STATS)) }
    var line by remember { mutableStateOf("") }
    var report by remember { mutableStateOf<Report?>(null) }
    var image by remember { mutableStateOf<Bitmap?>(null) }
    var large by remember { mutableStateOf(false) }
    var added by remember { mutableStateOf(0) }
    var busy by remember { mutableStateOf(false) }
    var notice by remember { mutableStateOf<String?>(null) }
    val range = remember(today) { if (today) Term.today(now()) else term }
    val white = Color.White
    BackHandler { if (large) large = false else close() }

    LaunchedEffect(today, store.pair.cover, added) { val r = Report.make(range, store, today = today); if (r.pics.isEmpty() && format == Format.POLAROID) format = Format.RECAP; report = r }
    LaunchedEffect(format, show, line, report) {
        val r = report ?: return@LaunchedEffect
        if (image != null) delay(120) // 이어서 적는 동안에는 다시 그리지 않는다
        image = r.picture(context, format, store.pair.you.name, show, line.trim())
    }
    val album = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri != null) scope.launch {
            val small = Shrink.photo(context, uri)
            if (small == null) notice = "이 파일은 사진으로 열 수 없어요" else { store.addPrint(small.data, minOf(range.to.minusSeconds(1), now())); added += 1 }
        }
    }
    @Composable fun Chip(name: String, on: Boolean, enabled: Boolean = true, plain: Boolean = false, run: () -> Unit) = Box(
        Modifier.tap(enabled, sink = false, run = run).semantics { selected = on }.alpha(if (enabled) 1f else 0.35f).heightIn(38.dp).background(if (on) white else if (plain) Color.Transparent else white.copy(alpha = 0.13f), CircleShape).padding(horizontal = if (plain) 14.dp else 11.dp), Alignment.Center,
    ) { Txt(name, type(14, Suite.SEMIBOLD, color = if (on) Hue.on else white), lines = 1) }

    Column(Modifier.fillMaxSize().background(Color(0xFF0B0C0F)).wall().safeDrawingPadding().padding(if (large) 0.dp else 18.dp), Arrangement.spacedBy(14.dp)) {
        if (!large) Box(Modifier.fillMaxWidth().height(44.dp)) {
            Txt("${if (today) "오늘" else term.season.label} 리포트", type(17, Suite.EXTRABOLD, -0.04, color = white), Modifier.align(Alignment.Center), lines = 1)
            Box(Modifier.size(44.dp).tap(run = close).background(white.copy(alpha = 0.14f), CircleShape).semantics { contentDescription = "닫기" }, Alignment.Center) { Icon(Icons.close, 19, color = white) }
        }
        val say = report?.recap?.let { d -> format.label + (if (d.topics.isEmpty()) "" else ". 많이 한 얘기: " + d.topics.joinToString(", ") { "${it.label} ${it.n}번" }) + ". 메시지 ${d.count}개" } ?: "만드는 중"
        Box(Modifier.weight(1f).fillMaxWidth().tap(label = if (large) "작게 보기" else "크게 보기", sink = false) { large = !large }.semantics { contentDescription = say }, Alignment.Center) {
            val b = image
            if (b == null) Busy(color = white) else Image(remember(b) { b.asImageBitmap() }, null, Modifier.aspectRatio(9f / 16, true).clip(RoundedCornerShape(if (large) 0.dp else 24.dp)))
        }
        if (large) return@Column
        Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            Row(Modifier.background(white.copy(alpha = 0.14f), CircleShape).padding(3.dp)) { Format.entries.forEach { f -> Chip(f.label, format == f, f != Format.POLAROID || report?.stage?.photos?.isNotEmpty() == true, true) { format = f } } }
            Chip("오늘만", today) { if (!today && store.count(Term.today(now())) == 0) notice = "오늘 주고받은 메시지가 없어요" else today = !today }
        }
        Row(Modifier.fillMaxWidth().height(56.dp).horizontalScroll(rememberScrollState()).padding(horizontal = 3.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Row(Modifier.tap { album.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }.height(46.dp).background(white.copy(alpha = 0.14f), RoundedCornerShape(13.dp)).padding(horizontal = 14.dp), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
                Icon(Icons.photo, 19, color = white); Txt("사진 올리기", type(14, Suite.SEMIBOLD, color = white), lines = 1)
            }
            report?.pics.orEmpty().take(60).forEachIndexed { i, p ->
                key(p.id) {
                    Box {
                        Box(Modifier.size(50.dp).tap { store.edit { copy(cover = p.id) } }.semantics { contentDescription = "${i + 1}번째 사진을 맨 앞에 쓰기"; selected = i == 0 }.then(if (i == 0) Modifier.border(2.dp, white, RoundedCornerShape(16.dp)) else Modifier).padding(3.dp)) { PhotoView(p.id, Modifier.fillMaxSize().clip(RoundedCornerShape(13.dp)), 160) }
                        if (p.own && i == 0) Box(Modifier.align(Alignment.TopEnd).offset(6.dp, (-3).dp).size(24.dp).tap { store.dropPrint(p.id); added += 1 }.background(white, CircleShape).semantics { contentDescription = "올린 사진 빼기" }, Alignment.Center) { Icon(Icons.close, 13, color = Hue.on) }
                    }
                }
            }
        }
        Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()), Arrangement.spacedBy(6.dp)) {
            Part.entries.forEach { p -> Chip(p.label, p in show) { show = if (p in show) show - p else show + p } }
        }
        BasicTextField(
            line, { line = it.replace('\n', ' ').cut(40) }, Modifier.fillMaxWidth().semantics { contentDescription = "리포트에 넣을 한 줄" }, textStyle = type(16, color = white), singleLine = true, cursorBrush = SolidColor(white), keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
        ) { inner -> Box(Modifier.heightIn(50.dp).background(white.copy(alpha = 0.13f), CircleShape).padding(horizontal = 20.dp), Alignment.CenterStart) { if (line.isEmpty()) Txt("한 줄 남기기 (선택)", type(16, color = white.copy(alpha = 0.6f)), Modifier.clearAndSetSemantics {}, lines = 1); inner() } }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            WideButton("이미지로 공유", Modifier.weight(1f), white, Hue.on, enabled = image != null) { image?.let { scope.launch { send(context, it) } } }
            Box(Modifier.size(56.dp).tap(image != null && !busy) { image?.let { busy = true; scope.launch { notice = Album.save(context, kept(context, it), "image/png"); busy = false } } }.background(white.copy(alpha = 0.14f), RoundedCornerShape(19.dp)).semantics { contentDescription = "사진 앱에 저장" }, Alignment.Center) { Icon(Icons.save, 22, color = white) }
        }
    }
    notice?.let { Ask(it, no = null, close = { notice = null }) }
}
