package com.b1ueseoyoung.forus

import android.app.Activity
import android.app.Application
import android.app.KeyguardManager
import android.content.Intent
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.provider.Settings
import android.view.View
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.Crossfade
import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.testTagsAsResourceId
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.view.WindowCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import com.b1ueseoyoung.forus.core.Envelope
import com.b1ueseoyoung.forus.core.ID
import com.b1ueseoyoung.forus.core.Relay
import com.b1ueseoyoung.forus.core.RelayError
import com.b1ueseoyoung.forus.core.Season
import com.b1ueseoyoung.forus.core.Server
import java.io.File
import java.time.Instant
import java.util.UUID
import kotlin.coroutines.resume
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine

val LocalStore = staticCompositionLocalOf<Store> { error("저장소가 없다") }

/** 개발 빌드에서 앱을 어떤 상태로 켤지 */
object Launch {
    /** 배너로 볼 계절. 계절이 바뀐 직후가 아니어도 확인할 수 있게 한다 */
    var season: Season? = null
}

class ForUS : Application() {
    val scope = MainScope()
    private var made: Store? = null
    var gate: Gate? = null
        private set
    /** 앱이 화면에 보이는지 */
    var seen = false

    override fun onCreate() { super.onCreate(); Notify.start(this) }

    /** 서버 주소가 없는 개발 빌드는 가짜 상대가 답하는 미리보기로 켜진다 */
    fun store(intent: Intent?): Store {
        if (BuildConfig.HOST.isEmpty() || intent?.hasExtra("demo") == true) {
            if (made == null || intent?.hasExtra("demo") == true) demo(this, intent)?.let { made = it }
        }
        return made ?: real().also { made = it }
    }
    private fun real(): Store {
        val file = getSharedPreferences("forus", MODE_PRIVATE)
        val shelf = Shelf(this, "forus.db", File(filesDir, "photos"))
        val url = "https://${BuildConfig.HOST}"
        val key = BuildConfig.KEY
        if (BuildConfig.HOST.isEmpty() || key.isEmpty()) return Store(Closed, shelf, file, scope) // 가입 화면에서 멈춘다
        check(!key.startsWith("sb_secret_")) { "앱에는 publishable key 만 넣는다" }
        val vault = Vault(file)
        val session = vault.load()
        val server = Server(url, key, session, vault::save)
        val door = Gate(url, key, server, file).also { gate = it }
        val shop = if (BuildConfig.SHOP.isEmpty()) null else CatShop(this, BuildConfig.SHOP, session?.user, scope)
        return Store(server, shelf, file, scope, door, shop, PhoneAtlas(this), live = true) { Widget.keep(this, it) }
    }
}

private object Closed : Relay {
    private fun no(): Nothing = throw RelayError(RelayError.Why.SIGNED_OUT)
    override suspend fun invite(): String = no()
    override suspend fun accept(code: String) = no()
    override suspend fun linked(): Instant? = no()
    override suspend fun send(id: UUID, body: Envelope.Body) = no()
    override suspend fun pull(): List<Envelope> = emptyList()
    override suspend fun ack(ids: List<ID>) {}
}

class MainActivity : ComponentActivity() {
    private lateinit var store: Store
    private val lock by lazy { Lock(this, store) }

    override fun onCreate(saved: Bundle?) {
        super.onCreate(saved)
        enableEdgeToEdge()
        store = (application as ForUS).store(intent)
        if (saved == null) arrived(intent)
        setContent { CompositionLocalProvider(LocalStore provides store) { Room { Root(lock) } } }
        lifecycleScope.launch { repeatOnLifecycle(Lifecycle.State.STARTED) { store.run(2000) } }
    }
    override fun onNewIntent(intent: Intent) { super.onNewIntent(intent); setIntent(intent); arrived(intent) }
    override fun onResume() { super.onResume(); lock.front(); lifecycleScope.launch { delay(600); (application as ForUS).gate?.gaveUp() } }
    override fun onStart() { super.onStart(); (application as ForUS).seen = true; if (store.live) Notify.clear(this) }
    override fun onStop() {
        super.onStop(); lock.back()
        val app = application as ForUS
        app.seen = false
        if (store.live && store.pending) Deliver.plan(app) // 연결이 끊겼거나 보내는 중에 앱이 꺼져도 마저 보낸다
        app.scope.launch { store.once() }
    }

    private fun arrived(intent: Intent?) {
        val uri = intent?.data ?: return
        if (uri.scheme != "forus") return
        if (uri.host != "auth") return store.visit(uri.host, uri.lastPathSegment)
        val gate = (application as ForUS).gate ?: return
        lifecycleScope.launch { try { gate.arrived(uri)?.let { store.entered(it) } } catch (_: RelayError) {} }
    }
}

/** 앱 안의 모든 화면이 함께 쓰는 색과 글자 */
@Composable
fun Room(content: @Composable () -> Unit) {
    val store = LocalStore.current
    val phone = isSystemInDarkTheme()
    val dark = when (store.prefs.shade) { Store.Prefs.Shade.PHONE -> phone; Store.Prefs.Shade.LIGHT -> false; Store.Prefs.Shade.DARK -> true }
    val context = LocalContext.current
    val calm = remember { Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f }
    val view = LocalView.current
    SideEffect { (context as? Activity)?.window?.let { WindowCompat.getInsetsController(it, view).apply { isAppearanceLightStatusBars = !dark; isAppearanceLightNavigationBars = !dark } } }
    CompositionLocalProvider(
        LocalPalette provides remember(dark) { Palette(dark) },
        LocalTone provides remember(store.pair.me.tint, store.pair.you.tint, dark) { Tone(store.pair.me.tint, store.pair.you.tint, dark) },
        LocalCalm provides calm, content = content,
    )
}

@Composable
private fun Root(lock: Lock) {
    val store = LocalStore.current
    LaunchedEffect(store.prefs.lock) { lock.veil() }
    Box(Modifier.fillMaxSize().background(Hue.canvas).semantics { testTagsAsResourceId = true }) {
        // 잠근 채로 켜면 열기 전까지 대화를 그리지 않는다
        if (lock.opened) Crossfade(store.home, animationSpec = ease(250), label = "home") { if (it) HomeView() else JoinView() }
    }
    if (lock.covered) Dialog({}, DialogProperties(dismissOnBackPress = false, dismissOnClickOutside = false, usePlatformDefaultWidth = false, decorFitsSystemWindows = false)) {
        val view = LocalView.current; val light = Hue.canvas.luminance() > 0.5f
        SideEffect { (view.parent as? DialogWindowProvider)?.window?.let { WindowCompat.getInsetsController(it, view).apply { isAppearanceLightStatusBars = light; isAppearanceLightNavigationBars = light } } } // 덮개는 따로 뜨는 창이라 시계의 색도 따로 정한다
        Box(Modifier.fillMaxSize().background(Hue.canvas).safeDrawingPadding(), Alignment.Center) {
            Rings(Modifier.width(132.dp))
            WideButton("잠금 풀기", Modifier.align(Alignment.BottomCenter).padding(horizontal = 24.dp).padding(bottom = 16.dp)) { lock.ask() }
        }
    }
}

/** 화면 잠금. 시트 위까지 덮어야 해서 창을 따로 띄운다 */
class Lock(private val activity: Activity, private val store: Store) {
    var covered by mutableStateOf(store.shut)
        private set
    var opened by mutableStateOf(!store.shut)
        private set
    /** 앱을 새로 열었으면 바로 묻는다. 한 번 그만두면 단추를 누를 때 다시 묻는다 */
    private var fresh = true
    private var asking = false
    private val board: View get() = activity.findViewById(android.R.id.content)

    fun back() {
        if (!store.prefs.lock || asking) return // 암호를 묻는 화면도 앱 위에 뜬다
        store.shut = true; covered = true; fresh = true
        board.visibility = View.INVISIBLE // 다시 켤 때 덮개보다 대화가 먼저 비치지 않게 한다
    }
    fun front() { if (store.shut && fresh) ask() }
    fun ask() {
        if (asking) return
        asking = true; fresh = false
        check(activity) { yes ->
            asking = false
            if (yes != false) { store.shut = false; covered = false; opened = true; board.visibility = View.VISIBLE }
        }
    }
    /** 앱을 고르는 화면에도 대화가 비치지 않는다 */
    fun veil() {
        val on = store.prefs.lock
        if (Build.VERSION.SDK_INT >= 33) activity.setRecentsScreenshotEnabled(!on)
        else if (on) activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE) else activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }

    companion object {
        /** 이 휴대폰의 주인인지. 휴대폰에 잠금이 없어서 물을 수 없으면 null */
        var check: (Activity, (Boolean?) -> Unit) -> Unit = ::own
        suspend fun owner(activity: Activity): Boolean? = suspendCancellableCoroutine { c -> check(activity) { if (c.isActive) c.resume(it) } }

        private fun own(activity: Activity, done: (Boolean?) -> Unit) {
            if (!activity.getSystemService(KeyguardManager::class.java).isDeviceSecure) return done(null)
            val b = BiometricPrompt.Builder(activity).setTitle("둘만의 대화를 열어요")
            if (Build.VERSION.SDK_INT >= 30) b.setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_WEAK or BiometricManager.Authenticators.DEVICE_CREDENTIAL)
            else @Suppress("DEPRECATION") b.setDeviceCredentialAllowed(true)
            b.build().authenticate(CancellationSignal(), activity.mainExecutor, object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult?) = done(true)
                override fun onAuthenticationError(code: Int, message: CharSequence?) = done(false)
            })
        }
    }
}
