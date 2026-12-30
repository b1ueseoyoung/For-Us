package com.b1ueseoyoung.forus

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.compose.ui.graphics.toArgb
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

/** 알림을 받을 준비를 하고, 온 것을 띄운다 */
object Notify {
    private const val CHAT = "chat"
    private var ready = false

    /** 받을 준비만 한다. 휴대폰의 번호는 join 을 불러야 생긴다 */
    fun start(context: Context) {
        val (project, app, key) = BuildConfig.FIREBASE.split("|").takeIf { it.size == 3 } ?: return
        FirebaseApp.initializeApp(context, FirebaseOptions.Builder().setProjectId(project).setApplicationId(app).setApiKey(key).setGcmSenderId(app.split(":")[1]).build())
        ready = true
    }
    /** 알림을 띄워도 되는지 물어야 하는지. 안드로이드 12 까지는 묻지 않아도 된다 */
    fun asks(context: Context): Boolean = Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
    /** 이 휴대폰의 번호를 받아 서버에 적는다 */
    fun join(store: Store) { if (ready && store.live) FirebaseMessaging.getInstance().token.addOnSuccessListener { store.phone(it) } }

    fun show(context: Context, store: Store, id: String, text: String) {
        val m = manager(context)
        m.createNotificationChannel(NotificationChannel(CHAT, "새 메시지", NotificationManager.IMPORTANCE_HIGH))
        val open = PendingIntent.getActivity(context, 0, Intent(Intent.ACTION_VIEW, Uri.parse("forus://chat"), context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        val n = Notification.Builder(context, CHAT).setSmallIcon(R.drawable.bell).setColor(Tone(store.pair.me.tint, store.pair.you.tint, false).oursDeep.toArgb())
            .setContentTitle(store.partner).setContentText(text).setStyle(Notification.BigTextStyle().bigText(text)).setCategory(Notification.CATEGORY_MESSAGE)
            .setContentIntent(open).setAutoCancel(true)
        m.notify(id, 0, n.build())
    }
    fun clear(context: Context) = manager(context).cancelAll()

    /** 휴대폰 설정에서 이 앱의 알림을 막아 두었는지 */
    fun blocked(context: Context): Boolean = !manager(context).areNotificationsEnabled()
    fun settings(context: Context) = context.startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName))
    private fun manager(context: Context) = context.getSystemService(NotificationManager::class.java)
}

/** 서버는 이름을 모르고 내용만 보낸다. 여기서 상대의 이름으로 알림을 띄우고, 온 말을 미리 받아 둔다 */
class Listener : FirebaseMessagingService() {
    private val app get() = application as ForUS

    override fun onNewToken(token: String) { app.scope.launch { val s = app.store(null); if (s.pair.phone != null) s.phone(token) } }
    override fun onMessageReceived(m: RemoteMessage) {
        val text = m.data["body"] ?: return
        runBlocking(Dispatchers.Main) {
            val store = app.store(null)
            if (!store.live || !store.home) return@runBlocking
            if (!app.seen) Notify.show(app, store, m.data["id"].orEmpty(), text) // 앱을 보고 있을 때는 말이 바로 화면에 뜬다
            withTimeoutOrNull(15_000) { store.once() }
        }
    }
}

/** 다 보내지 못하고 앱을 떠났을 때, 연결되면 마저 보낸다 */
class Deliver(context: Context, how: WorkerParameters) : CoroutineWorker(context, how) {
    override suspend fun doWork(): Result = withContext(Dispatchers.Main) {
        val store = (applicationContext as ForUS).store(null)
        store.once()
        if (store.pending && runAttemptCount < 8) Result.retry() else Result.success()
    }
    companion object {
        fun plan(context: Context) {
            val work = OneTimeWorkRequestBuilder<Deliver>().setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build()).build()
            WorkManager.getInstance(context).enqueueUniqueWork("deliver", ExistingWorkPolicy.REPLACE, work)
        }
    }
}
