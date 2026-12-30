package com.b1ueseoyoung.forus

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.VectorConverter
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.calculateCentroid
import androidx.compose.foundation.gestures.calculatePan
import androidx.compose.foundation.gestures.calculateZoom
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChanged
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.IntSize
import kotlin.math.max
import kotlin.math.min
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** 사진을 화면 가득 본다. 벌리거나 두 번 누르면 커지고, 아래로 당기면 닫힌다 */
@Composable
fun PhotoPage(m: Message, close: () -> Unit) {
    val store = LocalStore.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val title = "${if (m.mine) "나" else store.partner}, ${Say.stamp(m.at)} ${Say.clock(m.at)}"
    val image by produceState<ImageBitmap?>(null, m.id) { value = withContext(Dispatchers.IO) { Shrink.image(store.photo(m.id), 2400)?.asImageBitmap() } }
    val k = remember { Animatable(1f) }
    val at = remember { Animatable(Offset.Zero, Offset.VectorConverter) }
    var bare by remember { mutableStateOf(false) }
    var saving by remember { mutableStateOf(false) }
    var word by remember { mutableStateOf<String?>(null) }
    BackHandler(onBack = close)
    Bars(false)
    LaunchedEffect(word) { if (word != null) { delay(2600); word = null } }

    /** 커진 사진이 화면 밖으로 달아나지 않는 자리 */
    fun held(to: Offset, zoom: Float, size: IntSize): Offset {
        val b = image ?: return Offset.Zero
        val fit = min(size.width / b.width.toFloat(), size.height / b.height.toFloat()) * zoom
        val x = max(0f, (b.width * fit - size.width) / 2); val y = max(0f, (b.height * fit - size.height) / 2)
        return Offset(to.x.coerceIn(-x, x), to.y.coerceIn(-y, y))
    }
    Box(Modifier.fillMaxSize().background(Color.Black).wall()) {
        val b = image
        if (b == null) Busy(Modifier.align(Alignment.Center), color = Color.White) else Image(b, null, Modifier.fillMaxSize()
            .pointerInput(b) {
                detectTapGestures(onTap = { bare = !bare }, onDoubleTap = { p ->
                    val to = if (k.value > 1f) 1f else 2.5f
                    val spot = if (to == 1f) Offset.Zero else held((Offset(size.width / 2f, size.height / 2f) - p) * (to - 1), to, size)
                    scope.launch { k.animateTo(to, forus()) }; scope.launch { at.animateTo(spot, forus()) }
                })
            }
            .pointerInput(b) {
                awaitEachGesture {
                    awaitFirstDown(requireUnconsumed = false)
                    var moved = false
                    do {
                        val e = awaitPointerEvent()
                        val zoom = e.calculateZoom(); val pan = e.calculatePan()
                        if (zoom != 1f || pan != Offset.Zero) {
                            moved = true
                            val old = k.value; val new = (old * zoom).coerceIn(1f, 4f)
                            val mid = e.calculateCentroid(useCurrent = false).let { if (it == Offset.Unspecified) Offset.Zero else it - Offset(size.width / 2f, size.height / 2f) }
                            val to = mid + pan - (mid - at.value) * (new / old)
                            scope.launch { k.snapTo(new); at.snapTo(if (new > 1f) held(to, new, size) else Offset(0f, at.value.y + pan.y)) }
                            e.changes.forEach { if (it.positionChanged()) it.consume() }
                        }
                    } while (e.changes.any { it.pressed })
                    if (moved && k.value <= 1.01f) { if (at.value.y > 90.dp.toPx()) close() else scope.launch { at.animateTo(Offset.Zero, forus()) } }
                }
            }
            .graphicsLayer { scaleX = k.value; scaleY = k.value; translationX = at.value.x; translationY = at.value.y }.semantics { contentDescription = "사진, $title" }, contentScale = ContentScale.Fit)

        AnimatedVisibility(!bare, enter = fadeIn(ease(200)), exit = fadeOut(ease(200))) {
            val shade = Color.Black.copy(alpha = 0.62f)
            Column(Modifier.fillMaxSize()) {
                Row(Modifier.fillMaxWidth().background(Brush.verticalGradient(listOf(shade, Color.Transparent))).windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Horizontal)).padding(start = 8.dp, end = 8.dp, bottom = 20.dp), verticalAlignment = Alignment.CenterVertically) {
                    Key(Icons.close, "닫기", run = close)
                    Txt(title, type(15, Suite.SEMIBOLD, color = Color.White, align = TextAlign.Center), Modifier.weight(1f), lines = 1, least = 0.7f)
                    Spacer(Modifier.size(48.dp))
                }
                Spacer(Modifier.weight(1f))
                word?.let { Txt(it, type(14.5, Suite.SEMIBOLD, color = Color.White, align = TextAlign.Center), Modifier.align(Alignment.CenterHorizontally).padding(bottom = 12.dp).background(Color(0xFF2B2B2B), RoundedCornerShape(18.dp)).padding(horizontal = 18.dp, vertical = 13.dp).semantics { liveRegion = LiveRegionMode.Polite }) }
                Row(Modifier.fillMaxWidth().background(Brush.verticalGradient(listOf(Color.Transparent, shade))).windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Bottom + WindowInsetsSides.Horizontal)).padding(start = 16.dp, end = 16.dp, top = 20.dp), Arrangement.SpaceBetween) {
                    Key(Icons.save, "저장", !saving) { saving = true; scope.launch { word = Album.save(context, store.photo(m.id)); saving = false } }
                    Key(Icons.share, "공유") { scope.launch { share(context, store.photo(m.id)) } }
                }
            }
        }
    }
}
@Composable
private fun Key(icon: ImageVector, title: String, enabled: Boolean = true, run: () -> Unit) = Box(Modifier.size(48.dp).tap(enabled, run = run).semantics { contentDescription = title }, Alignment.Center) { Icon(icon, 24, color = Color.White) }
