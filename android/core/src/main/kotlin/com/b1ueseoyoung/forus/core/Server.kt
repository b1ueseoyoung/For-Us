package com.b1ueseoyoung.forus.core

import java.io.IOException
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.UUID
import java.util.concurrent.TimeUnit
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.channelFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.builtins.nullable
import kotlinx.serialization.builtins.serializer
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.put
import okhttp3.Call
import okhttp3.Callback
import okhttp3.HttpUrl
import okhttp3.HttpUrl.Companion.toHttpUrl
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener

/** Supabase 에 붙는 우체부. 함수만 부르고 테이블은 직접 건드리지 않는다. keep 은 새로 받은 세션을 안전한 곳에 넣을 때 쓴다 */
class Server(private val url: String, private val key: String, session: Session?, private val keep: (Session?) -> Unit = {}) : Relay {
    @Serializable
    data class Session(val access: String, val refresh: String, @Serializable(AppleTime::class) val until: Instant, val user: ID)

    @Volatile private var session: Session? = session
    private val renewing = Mutex()
    // 새 세션을 받는 일은 부른 쪽이 그만둬도 끝까지 한다. 받다가 끊기면 쓴 표만 사라진다
    private val apart = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    /** 로그인했거나(세션) 로그아웃했다(null) */
    fun enter(s: Session?) { session = s; keep(s) }
    /** 로그아웃. 서버에 닿지 못해도 이 휴대폰에서는 나간다 */
    suspend fun leaveSession() {
        session?.let { s -> try { post(at("auth/v1/logout").newBuilder().addQueryParameter("scope", "local").build(), key, s.access, JsonObject(emptyMap())) } catch (_: RelayError) {} }
        enter(null)
    }

    // MARK: 잇기와 배달

    override suspend fun invite(): String = call("invite", String.serializer().nullable) ?: throw RelayError(RelayError.Why.ALREADY_LINKED)
    override suspend fun accept(code: String) = check(call("accept", String.serializer()) { put("code", code) })
    override suspend fun linked(): Instant? = date(call("linked", Double.serializer().nullable))
    override suspend fun send(id: UUID, body: Envelope.Body) = check(call("send", String.serializer()) { put("id", id.toString()); put("body", Wire.encodeToJsonElement(Envelope.Body.serializer(), body)) })
    /** 읽지 못하는 봉투 하나 때문에 나머지까지 막히지 않게 하나씩 읽는다 */
    override suspend fun pull(): List<Envelope> = call("pull", JsonElement.serializer()).jsonArray.mapNotNull { runCatching { Wire.decodeFromJsonElement(Envelope.serializer(), it) }.getOrNull() }
    override suspend fun ack(ids: List<UUID>) { call("ack", JsonElement.serializer()) { put("ids", Wire.encodeToJsonElement(ListSerializer(Id), ids)) } }
    override suspend fun leave() { call("leave", JsonElement.serializer()) }
    override suspend fun flag(why: Flag, said: Flag.Said?) = check(call("flag", String.serializer()) {
        put("why", why.key)
        if (said != null) { put("kind", if (said.text == null) "photo" else "text"); put("said", said.text); put("said_ms", said.at.toEpochMilli()) }
    })
    override suspend fun device(phone: String, shows: Boolean?) {
        if (shows == null) call("undevice", JsonElement.serializer()) { put("token", phone) }
        else call("device", JsonElement.serializer()) { put("token", phone); put("shows", shows); put("android", true) }
    }
    override suspend fun plus(): Plus = Plus(call("quota", Int.serializer().nullable), date(call("pro", Double.serializer().nullable)))
    private fun check(answer: String) { if (answer != "ok") throw RelayError(RelayError.Why.of(answer) ?: RelayError.Why.BROKEN) }
    private fun date(ms: Double?): Instant? = ms?.let { Instant.ofEpochMilli(it.toLong()) }

    // MARK: 함수

    @Serializable private data class Thinking(val item: Thought, val left: Int? = null)
    @Serializable private data class Routing(val stops: List<Course.Leg>, val left: Int? = null)
    @Serializable private data class Place(val url: String)

    override val thinks: Boolean get() = true
    override suspend fun grown() { call("grown", JsonElement.serializer()) }
    override suspend fun think(text: String, at: Instant): Answer<Thought> =
        function("remember", Thinking.serializer()) { put("text", text); put("at", spoken(at)) }.let { Answer(it.item, it.left) }
    override suspend fun route(places: List<String>, gaps: List<List<Int>>, at: Instant): Answer<List<Course.Leg>> =
        function("course", Routing.serializer()) {
            put("places", Wire.encodeToJsonElement(ListSerializer(String.serializer()), places))
            put("gaps", Wire.encodeToJsonElement(ListSerializer(ListSerializer(Int.serializer())), gaps)); put("at", spoken(at))
        }.let { Answer(it.stops, it.left) }
    private fun spoken(d: Instant): String = DateTimeFormatter.ofPattern("yyyy-MM-dd EEEE HH:mm", Locale.KOREAN).format(d.atZone(ZoneId.systemDefault()))
    override suspend fun erase() { function("erase", JsonElement.serializer()) {}; enter(null) }
    override fun link(code: String): String = at("functions/v1/join").newBuilder().addQueryParameter("c", code).build().toString()

    override suspend fun put(id: UUID, photo: ByteArray) { load(Request.Builder().url(place("put", id, photo.size)).put(photo.toRequestBody(null)).build(), slow) }
    override suspend fun fetch(id: UUID): ByteArray = load(Request.Builder().url(place("get", id)).build(), slow)
    override suspend fun drop(id: UUID) { load(Request.Builder().url(place("drop", id)).delete().build(), quick) }
    private suspend fun place(what: String, id: UUID, size: Int? = null): String =
        function("photo", Place.serializer()) { put("do", what); put("id", id.toString()); size?.let { put("size", it) } }.url

    // MARK: 종

    override fun bell(): Flow<Boolean> = channelFlow {
        var wait = 1L
        while (isActive) {
            val from = System.nanoTime()
            try { listen { trySend(true) } } catch (e: CancellationException) { throw e } catch (_: Exception) {}
            send(false)
            wait = if (System.nanoTime() - from > 30_000_000_000) 1 else minOf(wait * 2, 30) // 오래 이어져 있었으면 바로 다시 건다
            delay(wait * 1000)
        }
    }
    /** 끊길 때까지 듣는다 */
    private suspend fun listen(ring: () -> Unit) = coroutineScope {
        val me = current()
        val topic = "realtime:mail:${me.user}"
        val to = at("realtime/v1/websocket").newBuilder().addQueryParameter("apikey", key).addQueryParameter("vsn", "1.0.0").build()
        var beat: kotlinx.coroutines.Job? = null
        try {
            suspendCancellableCoroutine<Unit> { c ->
                fun end() { if (c.isActive) c.resumeWithException(RelayError(RelayError.Why.OFFLINE)) }
                val socket = quick.newWebSocket(Request.Builder().url(to).build(), object : WebSocketListener() {
                    override fun onOpen(webSocket: WebSocket, response: Response) { webSocket.send(Bell.join(topic, me.access)) }
                    override fun onMessage(webSocket: WebSocket, text: String) { when (Bell.read(text, topic)) { Bell.Heard.RANG -> ring(); Bell.Heard.SHUT -> { webSocket.cancel(); end() }; Bell.Heard.OTHER -> {} } }
                    override fun onClosing(webSocket: WebSocket, code: Int, reason: String) { webSocket.cancel(); end() }
                    override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) = end()
                })
                beat = launch { while (true) { delay(25_000); socket.send(Bell.BEAT) } }
                c.invokeOnCancellation { socket.cancel() }
            }
        } finally { beat?.cancel() }
    }

    // MARK: 부르기

    private fun at(path: String): HttpUrl = "${url.trimEnd('/')}/$path".toHttpUrl()
    private suspend fun <T> call(name: String, kind: KSerializer<T>, args: kotlinx.serialization.json.JsonObjectBuilder.() -> Unit = {}): T = ask("rest/v1/rpc/$name", kind, args)
    private suspend fun <T> function(name: String, kind: KSerializer<T>, args: kotlinx.serialization.json.JsonObjectBuilder.() -> Unit): T = ask("functions/v1/$name", kind, args)
    private suspend fun <T> ask(path: String, kind: KSerializer<T>, args: kotlinx.serialization.json.JsonObjectBuilder.() -> Unit): T = read(post(at(path), key, current().access, buildJsonObject(args)), kind)

    /** 쓸 수 있는 세션. 곧 끝나면 새로 받는다. 여럿이 함께 물어도 한 번만 받는다 */
    private suspend fun current(): Session {
        val s = session ?: throw RelayError(RelayError.Why.SIGNED_OUT)
        if (fresh(s)) return s
        return apart.async {
            renewing.withLock {
                val now = session ?: throw RelayError(RelayError.Why.SIGNED_OUT)
                if (fresh(now)) return@withLock now
                val new = token(url, key, "refresh_token", mapOf("refresh_token" to now.refresh))
                if (session == now) enter(new)
                new
            }
        }.await()
    }
    private fun fresh(s: Session) = s.until.isAfter(Instant.now().plusSeconds(60))

    companion object {
        private val quick = OkHttpClient.Builder().connectTimeout(15, TimeUnit.SECONDS).readTimeout(15, TimeUnit.SECONDS).writeTimeout(15, TimeUnit.SECONDS).build()
        private val slow = quick.newBuilder().readTimeout(60, TimeUnit.SECONDS).writeTimeout(60, TimeUnit.SECONDS).build()
        private val json = "application/json".toMediaType()

        @Serializable private data class User(val id: ID)
        @Serializable private data class Token(val access_token: String, val refresh_token: String, val expires_in: Double, val user: User)

        /** 로그인 토큰을 세션으로 바꾼다. grant 는 "id_token"(Google), "pkce"(카카오), "refresh_token" */
        suspend fun token(url: String, key: String, grant: String, args: Map<String, String>): Session {
            val to = "${url.trimEnd('/')}/auth/v1/token".toHttpUrl().newBuilder().addQueryParameter("grant_type", grant).build()
            return enterWith(to, key, args)
        }
        /** 서버에 켜 둔 로그인. "kakao", "google" 처럼 적혀 있다 */
        suspend fun ways(url: String, key: String): Set<String> {
            val a = read(load(Request.Builder().url("${url.trimEnd('/')}/auth/v1/settings").header("apikey", key).build(), quick), JsonObject.serializer())
            return (a["external"] as? JsonObject).orEmpty().filterValues { (it as? JsonPrimitive)?.content == "true" }.keys
        }
        internal suspend fun enterWith(to: HttpUrl, key: String, args: Map<String, String>): Session = try {
            val a = read(post(to, key, null, JsonObject(args.mapValues { JsonPrimitive(it.value) })), Token.serializer())
            Session(a.access_token, a.refresh_token, Instant.now().plusSeconds(a.expires_in.toLong()), a.user.id)
        } catch (e: RelayError) { throw if (e.why == RelayError.Why.BROKEN) RelayError(RelayError.Why.SIGNED_OUT) else e } // 표가 틀렸거나 이미 쓴 것이다. 다시 로그인해야 한다

        private fun <T> read(data: ByteArray, kind: KSerializer<T>): T = try {
            if (data.isEmpty()) Wire.decodeFromJsonElement(kind, JsonNull) else Wire.decodeFromString(kind, data.decodeToString())
        } catch (_: IllegalArgumentException) { throw RelayError(RelayError.Why.BROKEN) }

        private suspend fun post(url: HttpUrl, key: String, bearer: String?, args: JsonObject): ByteArray {
            val r = Request.Builder().url(url).post(args.toString().toByteArray().toRequestBody(json)).header("apikey", key)
            if (bearer != null) r.header("Authorization", "Bearer $bearer")
            return load(r.build(), quick)
        }

        /** 함수가 돌려주는 {"error": "…"} 가 아는 이름이면 그대로 던진다 */
        private suspend fun load(r: Request, by: OkHttpClient): ByteArray {
            val (code, data) = try {
                by.newCall(r).answer()
            } catch (_: IOException) { throw RelayError(RelayError.Why.OFFLINE) }
            if (code in 200..299) return data
            val told = runCatching { ((Wire.parseToJsonElement(data.decodeToString()) as JsonObject)["error"] as JsonPrimitive).content }.getOrNull()
            throw RelayError(RelayError.Why.of(told) ?: when (code) {
                401 -> RelayError.Why.SIGNED_OUT
                404 -> RelayError.Why.NOT_FOUND
                408, 429, in 500..599 -> RelayError.Why.OFFLINE // 잠시 뒤 다시 보낸다
                else -> RelayError.Why.BROKEN
            })
        }
        private suspend fun Call.answer(): Pair<Int, ByteArray> = withContext(Dispatchers.IO) {
            suspendCancellableCoroutine { c ->
                c.invokeOnCancellation { cancel() }
                enqueue(object : Callback {
                    override fun onFailure(call: Call, e: IOException) { if (c.isActive) c.resumeWithException(e) }
                    override fun onResponse(call: Call, response: Response) {
                        try { val a = response.use { it.code to it.body.bytes() }; if (c.isActive) c.resume(a) } catch (e: IOException) { if (c.isActive) c.resumeWithException(e) }
                    }
                })
            }
        }
    }
}
