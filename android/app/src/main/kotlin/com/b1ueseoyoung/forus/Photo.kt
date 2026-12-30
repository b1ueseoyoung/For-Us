package com.b1ueseoyoung.forus

import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.net.Uri
import android.os.Environment
import android.provider.MediaStore
import android.util.LruCache
import android.view.HapticFeedbackConstants
import android.view.View
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.core.content.FileProvider
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.UUID
import kotlin.math.max
import kotlin.math.roundToInt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** 긴 쪽 1280px 로 줄인다. 아이폰 앱과 같은 크기의 JPEG 를 쓴다 */
object Shrink {
    class Small(val data: ByteArray, val ratio: Double)
    suspend fun photo(context: Context, uri: Uri): Small? = withContext(Dispatchers.IO) {
        val b = image(ImageDecoder.createSource(context.contentResolver, uri), 1280) ?: return@withContext null
        Small(jpeg(b), b.width.toDouble() / b.height) // 다시 그린 그림이라 찍은 장소 같은 정보는 남지 않는다
    }
    fun jpeg(b: Bitmap, quality: Int = 75): ByteArray = ByteArrayOutputStream().also { b.compress(Bitmap.CompressFormat.JPEG, quality, it) }.toByteArray()
    fun image(file: File, side: Int): Bitmap? = if (file.exists()) image(ImageDecoder.createSource(file), side) else null
    private fun image(source: ImageDecoder.Source, side: Int): Bitmap? = try {
        ImageDecoder.decodeBitmap(source) { d, info, _ ->
            d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            val k = side.toDouble() / max(info.size.width, info.size.height)
            if (k < 1) d.setTargetSize((info.size.width * k).roundToInt().coerceAtLeast(1), (info.size.height * k).roundToInt().coerceAtLeast(1))
        }
    } catch (_: IOException) { null } catch (_: SecurityException) { null }
}

/** 이 휴대폰에 있는 사진 한 장 */
@Composable
fun PhotoView(id: UUID, modifier: Modifier = Modifier, side: Int = 1280, scale: ContentScale = ContentScale.Crop) {
    val file = LocalStore.current.photo(id)
    val key = "$id $side"
    val image by produceState(seen.get(key), key) { if (value == null) value = withContext(Dispatchers.IO) { Shrink.image(file, side)?.asImageBitmap() }?.also { seen.put(key, it) } }
    Box(modifier.background(Hue.field)) { image?.let { Image(it, null, Modifier.fillMaxSize(), contentScale = scale) } }
}
private val seen = object : LruCache<String, ImageBitmap>((Runtime.getRuntime().maxMemory() / 6).toInt()) { override fun sizeOf(key: String, value: ImageBitmap) = value.width * value.height * 4 }

object Album {
    /** 사진 앱에 더하고, 화면에 띄울 말을 돌려준다 */
    suspend fun save(context: Context, photo: File, kind: String = "image/jpeg"): String = withContext(Dispatchers.IO) {
        val album = context.contentResolver
        val spot = album.insert(MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY), ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "ForUS-${System.currentTimeMillis()}"); put(MediaStore.Images.Media.MIME_TYPE, kind)
            put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/ForUS"); put(MediaStore.Images.Media.IS_PENDING, 1)
        }) ?: return@withContext "사진을 저장하지 못했어요"
        try {
            album.openOutputStream(spot)!!.use { out -> photo.inputStream().use { it.copyTo(out) } }
            album.update(spot, ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }, null, null)
            "사진 앱에 저장했어요"
        } catch (_: IOException) { album.delete(spot, null, null); "사진을 저장하지 못했어요" }
    }
}
/** 다른 앱으로 보낸다. 받는 앱은 이 그림 한 장만 볼 수 있다 */
suspend fun share(context: Context, photo: File, kind: String = "image/jpeg") {
    val out = withContext(Dispatchers.IO) { File(context.cacheDir, "share").run { deleteRecursively(); mkdirs(); photo.copyTo(File(this, "ForUS." + kind.substringAfter('/').replace("jpeg", "jpg"))) } }
    val uri = FileProvider.getUriForFile(context, context.packageName + ".share", out)
    context.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType(kind).putExtra(Intent.EXTRA_STREAM, uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION).apply { clipData = ClipData.newRawUri(null, uri) }, null))
}
fun copy(context: Context, text: String) = context.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("ForUS", text))

object Haptic {
    fun send(v: View) { v.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY) }
    fun lift(v: View) { v.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS) }
    fun tick(v: View) { v.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK) }
}
