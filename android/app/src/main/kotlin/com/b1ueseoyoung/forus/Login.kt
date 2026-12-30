package com.b1ueseoyoung.forus

import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.core.content.edit
import com.b1ueseoyoung.forus.core.RelayError
import com.b1ueseoyoung.forus.core.Server
import com.b1ueseoyoung.forus.core.Wire
import java.security.KeyStore
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import kotlinx.coroutines.CompletableDeferred

/** 카카오와 Google 로 들어가는 문. 브라우저 창에서 로그인하고 forus://auth 로 돌아온다 */
class Gate(private val url: String, private val key: String, private val server: Server, private val file: SharedPreferences) : Door {
    private var waiting: CompletableDeferred<Uri?>? = null

    override suspend fun enter(way: Way, from: Context): UUID? {
        if (way.key !in Server.ways(url, key)) throw RelayError(RelayError.Why.NOT_FOUND) // 서버에 아직 켜지 않은 로그인
        val secret = random()
        file.edit { putString("secret", secret) } // 로그인하는 동안 앱이 꺼져도 돌아와서 이어 간다
        val to = Uri.parse("$url/auth/v1/authorize").buildUpon().appendQueryParameter("provider", way.key).appendQueryParameter("redirect_to", "forus://auth")
            .appendQueryParameter("code_challenge", base64(MessageDigest.getInstance("SHA-256").digest(secret.toByteArray()))).appendQueryParameter("code_challenge_method", "s256").build()
        waiting?.complete(null)
        val back = CompletableDeferred<Uri?>().also { waiting = it }
        // 크롬이 있으면 앱 위에 창으로 뜨고, 없으면 쓰던 브라우저로 열린다
        try { from.startActivity(Intent(Intent.ACTION_VIEW, to).putExtras(Bundle().apply { putBinder("android.support.customtabs.extra.SESSION", null) })) } catch (_: android.content.ActivityNotFoundException) { waiting = null; throw RelayError(RelayError.Why.BROKEN) }
        return try { back.await()?.let { finish(it) } } finally { if (waiting === back) waiting = null }
    }
    /** 로그인 창에서 돌아왔다. 기다리던 곳이 없으면 앱이 새로 켜진 것이므로 여기서 마친다 */
    suspend fun arrived(uri: Uri): UUID? { val w = waiting ?: return finish(uri); w.complete(uri); return null }
    /** 창을 그냥 닫고 돌아온 것은 오류가 아니다 */
    fun gaveUp() { waiting?.complete(null) }

    private suspend fun finish(back: Uri): UUID? {
        val secret = file.getString("secret", null)
        file.edit { remove("secret") }
        val code = back.getQueryParameter("code")
        if (code == null) { if (back.getQueryParameter("error") == "access_denied") return null; throw RelayError(RelayError.Why.BROKEN) }
        if (secret == null) return null
        val s = Server.token(url, key, "pkce", mapOf("auth_code" to code, "code_verifier" to secret))
        server.enter(s)
        return s.user
    }
    override suspend fun leave() = server.leaveSession()

    private fun random(): String = base64(ByteArray(32).also { SecureRandom().nextBytes(it) })
    private fun base64(b: ByteArray): String = Base64.encodeToString(b, Base64.URL_SAFE or Base64.NO_PADDING or Base64.NO_WRAP)
}

/** 로그인한 표를 이 휴대폰의 열쇠로 잠가 둔다. 열쇠는 휴대폰 밖으로 나가지 않는다 */
class Vault(private val file: SharedPreferences) {
    fun load(): Server.Session? = runCatching {
        val all = Base64.decode(file.getString("session", null) ?: return null, Base64.NO_WRAP)
        val c = Cipher.getInstance(WAY).apply { init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, all, 0, 12)) }
        Wire.decodeFromString(Server.Session.serializer(), c.doFinal(all, 12, all.size - 12).decodeToString())
    }.getOrNull()
    fun save(s: Server.Session?) {
        if (s == null) return file.edit { remove("session") }
        val c = Cipher.getInstance(WAY).apply { init(Cipher.ENCRYPT_MODE, key()) }
        val all = c.iv + c.doFinal(Wire.encodeToString(Server.Session.serializer(), s).toByteArray())
        file.edit { putString("session", Base64.encodeToString(all, Base64.NO_WRAP)) }
    }
    @Synchronized private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey("session", null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder("session", KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT).setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
        }.generateKey()
    }
    private companion object { const val WAY = "AES/GCM/NoPadding" }
}
