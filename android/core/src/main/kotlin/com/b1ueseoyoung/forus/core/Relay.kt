package com.b1ueseoyoung.forus.core

import java.time.Instant
import java.util.UUID
import kotlin.math.floor
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.emptyFlow
import kotlinx.serialization.KSerializer
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.Json

/** 두 앱이 함께 읽는 JSON. 없는 값은 적지 않고, 모르는 값은 지나친다 */
val Wire = Json { ignoreUnknownKeys = true; explicitNulls = false; encodeDefaults = true }

/** 봉투 안의 때는 아이폰이 적는 대로 2001년 1월 1일부터 센 초다 */
object AppleTime : KSerializer<Instant> {
    private const val START = 978_307_200L
    override val descriptor = PrimitiveSerialDescriptor("AppleTime", PrimitiveKind.DOUBLE)
    override fun serialize(encoder: Encoder, value: Instant) = encoder.encodeDouble(value.epochSecond - START + value.nano / 1e9)
    override fun deserialize(decoder: Decoder): Instant {
        val v = decoder.decodeDouble()
        return Instant.ofEpochSecond(floor(v).toLong() + START, Math.round((v - floor(v)) * 1e6) * 1000)
    }
}
/** 봉투 겉의 때는 1970년부터 센 밀리초다 */
object Millis : KSerializer<Instant> {
    override val descriptor = PrimitiveSerialDescriptor("Millis", PrimitiveKind.DOUBLE)
    override fun serialize(encoder: Encoder, value: Instant) = encoder.encodeLong(value.toEpochMilli())
    override fun deserialize(decoder: Decoder): Instant = Instant.ofEpochMilli(Math.round(decoder.decodeDouble()))
}
object Id : KSerializer<UUID> {
    override val descriptor = PrimitiveSerialDescriptor("Id", PrimitiveKind.STRING)
    override fun serialize(encoder: Encoder, value: UUID) = encoder.encodeString(value.toString())
    override fun deserialize(decoder: Decoder): UUID = UUID.fromString(decoder.decodeString())
}
typealias ID = @Serializable(Id::class) UUID

/** 서버를 거쳐 가는 것은 모두 이 봉투 하나로 오간다. 서버는 body 를 읽지 않고 배달만 한다 */
@Serializable
data class Envelope(val id: ID, @Serializable(Millis::class) val at: Instant, val body: Body) {
    /** kind 는 문자열로 둔다. 새 버전이 보낸 모르는 봉투는 건너뛴다 */
    @Serializable
    data class Body(
        val kind: String,
        val text: String? = null,
        val refs: List<ID>? = null,
        val emoji: String? = null,
        val card: Card? = null,
        val plan: Plan? = null,
        @Serializable(AppleTime::class) val start: Instant? = null,
        /** 사진의 가로÷세로. 사진은 봉투 번호와 같은 이름으로 따로 맡긴다 */
        val ratio: Double? = null,
        /** 지우거나 고친 때. 둘이 동시에 고치면 나중 것이 남는다 */
        @Serializable(AppleTime::class) val changed: Instant? = null,
        /** 글과 함께 가는 놀이. 이것을 모르는 버전에는 글만 보인다 */
        val play: Play? = null,
        /** refs 의 말마다 상대 휴대폰에 적힌 때. 두 휴대폰의 대화가 같은 순서로 놓인다 */
        val times: List<@Serializable(AppleTime::class) Instant>? = null,
    ) {
        companion object {
            fun play(p: Play) = Body("text", text = p.say, play = p)
            fun text(s: String) = Body("text", text = s)
            fun photo(ratio: Double) = Body("photo", ratio = ratio)
            /** 새 휴대폰에서 다시 들어왔다. 받은 쪽이 이름, 사귄 날, 약속을 다시 보내 준다 */
            val hi = Body("hi")
            /** 반응. emoji 가 없으면 지운다 */
            fun react(id: UUID, emoji: String?) = Body("react", refs = listOf(id), emoji = emoji)
            fun got(ids: List<UUID>, times: List<Instant>) = Body("got", refs = ids, times = times)
            fun read(ids: List<UUID>) = Body("read", refs = ids)
            fun card(c: Card) = Body("card", card = c)
            fun plan(p: Plan) = Body("plan", plan = p)
            fun unplan(id: UUID, changed: Instant) = Body("unplan", refs = listOf(id), changed = changed)
            /** 사귄 날을 고쳤다 */
            fun start(day: Instant, changed: Instant) = Body("start", start = day, changed = changed)
        }
    }
}

/** 얼마 만에 서버에 다시 물어볼지. 종이 끊겨 있을 때 쉬지 않고 물으면 배터리와 데이터를 쓴다 */
object Pace {
    /** 몇 박자 쉬는지. quiet 는 새것 없이 물어본 횟수. 한 박자가 2초면 처음 30초는 2초마다, 그 뒤로는 4초, 8초, 16초로 늘어난다 */
    fun turns(tied: Boolean, online: Boolean, quiet: Int): Int = when {
        tied -> 12 // 종이 이어져 있으면 울릴 때 받는다. 놓쳤을 때만 이걸로 받는다
        online -> 1 shl (quiet - 14).coerceIn(0, 3)
        else -> 1 shl quiet.coerceAtMost(2)
    }
}

/** 상대에게 보이는 내 모습 */
@Serializable
data class Card(val name: String = "", val tint: Tint, val line: String = "", @Serializable(AppleTime::class) val birth: Instant? = null)

/** 두 사람이 함께 보는 약속 */
@Serializable
data class Plan(
    val id: ID,
    val title: String,
    @SerialName("when") val time: When,
    val place: String? = null,
    /** 이 약속이 나온 메시지 */
    val from: ID? = null,
    /** 직접 고쳐 적은 이름. 없으면 title 에서 뽑아 쓴다 */
    val label: String? = null,
    /** 받는 사람이 처음 넣은 약속인지. 지웠다가 되돌릴 때 필요하다 */
    val yours: Boolean? = null,
    /** 넣거나 마지막으로 고친 때 */
    @Serializable(AppleTime::class) val changed: Instant? = null,
)

class RelayError(val why: Why) : Exception(why.key) {
    enum class Why(val key: String) {
        /** 없는 코드이거나 기한이 지났다 */
        NOT_FOUND("not_found"), OWN("own"), TOO_MANY("too_many"), ALREADY_LINKED("already_linked"), NOT_LINKED("not_linked"),
        /** 이번 달 AI 를 다 썼다 */
        USED_UP("used_up"),
        /** 만 18세 이상이라고 확인하지 않은 계정이다 */
        AGE("age"),
        SIGNED_OUT("signedOut"), OFFLINE("offline"), BROKEN("broken");
        companion object { fun of(key: String?): Why? = entries.find { it.key == key } }
    }
}

/** 신고하는 이유. 서버에는 이 이름으로 적힌다 */
enum class Flag(val key: String) {
    THREAT("threat"), SEXUAL("sexual"), SCAM("scam"), OTHER("other");
    /** 신고할 때 고른 말. 사진이면 글이 없다 */
    data class Said(val text: String?, val at: Instant)
}

/** AI 가 정리한 것 */
@Serializable
data class Thought(val kind: String, val list: String, val title: String, val about: String, val date: String? = null, val time: String? = null, val place: String? = null)
/** 이번 달에 남은 AI 횟수(구독 중이면 null)와 구독이 끝나는 때 */
data class Plus(val left: Int?, val until: Instant?)
/** AI 의 답과 남은 횟수 */
data class Answer<T>(val value: T, val left: Int?)

/** 두 휴대폰 사이의 우체부. 진짜 서버, 미리보기용 가짜, 검사용이 이 모양을 따른다 */
interface Relay {
    suspend fun invite(): String
    suspend fun accept(code: String)
    /** 연결된 날. 아직이면 null */
    suspend fun linked(): Instant?
    suspend fun send(id: UUID, body: Envelope.Body)
    suspend fun pull(): List<Envelope>
    /** 받은 것을 휴대폰에 저장했다고 알린다. 서버는 그 봉투를 바로 지운다 */
    suspend fun ack(ids: List<UUID>)

    /** 새것이 왔다는 종. true 면 이어져 있거나 방금 울렸고, false 면 끊겨서 다시 거는 중이다 */
    fun bell(): Flow<Boolean> = emptyFlow()
    /** 사진을 맡기고, 찾고, 치운다. 이미 치웠으면 NOT_FOUND */
    suspend fun put(id: UUID, photo: ByteArray) {}
    suspend fun fetch(id: UUID): ByteArray = throw RelayError(RelayError.Why.NOT_FOUND)
    suspend fun drop(id: UUID) {}
    /** AI 를 쓸 수 있는 우체부인지 */
    val thinks: Boolean get() = false
    /** 만 18세 이상이라고 휴대폰에서 확인했다. 생일은 보내지 않는다 */
    suspend fun grown() {}
    suspend fun think(text: String, at: Instant): Answer<Thought> = throw RelayError(RelayError.Why.OFFLINE)
    /** 데이트 코스의 순서를 묻는다. gaps 는 장소 사이의 이동 시간이고 위치는 보내지 않는다 */
    suspend fun route(places: List<String>, gaps: List<List<Int>>, at: Instant): Answer<List<Course.Leg>> = throw RelayError(RelayError.Why.OFFLINE)
    suspend fun plus(): Plus = Plus(null, null)
    /** 누르면 코드가 채워진 채로 앱이 열리는 주소 */
    fun link(code: String): String? = null
    /** 알림을 받을 이 휴대폰. shows 는 알림에 내용을 보일지이고, 알림을 껐으면 null 이다 */
    suspend fun device(phone: String, shows: Boolean?) {}
    /** 연결 끊기, 계정 지우기 */
    suspend fun leave() {}
    /** 상대를 신고한다. 고른 말이 없으면 이유만 보낸다 */
    suspend fun flag(why: Flag, said: Flag.Said?) {}
    suspend fun erase() {}
}
