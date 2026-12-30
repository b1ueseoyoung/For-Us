package com.b1ueseoyoung.forus

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import androidx.compose.runtime.Immutable
import com.b1ueseoyoung.forus.core.Envelope
import com.b1ueseoyoung.forus.core.Play
import com.b1ueseoyoung.forus.core.Remember
import com.b1ueseoyoung.forus.core.When
import com.b1ueseoyoung.forus.core.Wire
import java.io.File
import java.time.Instant
import java.util.UUID

/** 지금. 저장하는 단위와 같은 밀리초까지만 쓴다 */
fun now(): Instant = Instant.ofEpochMilli(System.currentTimeMillis())

/** 대화의 말 하나 */
@Immutable
data class Message(
    val id: UUID = UUID.randomUUID(),
    val mine: Boolean,
    val at: Instant = now(),
    /** 글이 없는 말이 사진이다 */
    val text: String? = null,
    val ratio: Double = 1.0,
    val stage: Stage = Stage.WAITING,
    val myEmoji: String? = null,
    val yourEmoji: String? = null,
    /** 상대의 말이면 내가 봤는지 */
    val seen: Boolean = false,
    /** 봉투는 왔는데 사진은 아직 받는 중 */
    val missing: Boolean = false,
    /** 받기 전에 서버에서 지워진 사진 */
    val lost: Boolean = false,
    /** 룰렛이나 사다리. 글(text)에는 무엇을 했는지만 있고 결과는 여기에 있다 */
    val game: String? = null,
    /** 놀이가 끝나서 결과를 봤는지 */
    val played: Boolean = false,
) {
    enum class Stage { WAITING, SENT, GOT, READ }
    val play: Play? by lazy { game?.let { runCatching { Wire.decodeFromString(Play.serializer(), it) }.getOrNull() } }
    val isPhoto: Boolean get() = text == null
    /** 사진이 이 휴대폰에 있어서 크게 보고 저장할 수 있다 */
    val hasPhoto: Boolean get() = isPhoto && !missing && !lost
}

/** 기억함에 있는 것. 날짜가 있으면 두 사람의 약속, 없으면 나만 보는 메모 */
@Immutable
data class Memory(
    val id: UUID = UUID.randomUUID(),
    val mine: Boolean,
    val at: Instant = now(),
    val from: UUID? = null,
    val title: String,
    val list: String? = null,
    val aboutMe: Boolean = false,
    val time: When? = null,
    val place: String? = null,
    /** 직접 고쳐 적은 약속 이름 */
    val label: String? = null,
    /** 메모장에서 놓이는 순서 */
    val rank: Double = at.toEpochMilli() / 1000.0,
    /** 넣거나 마지막으로 고친 때 */
    val changed: Instant = at,
) {
    val name: String get() = label ?: if (time == null) title else Remember.brief(title)
}

/** 대화에 없이 계절 리포트에만 직접 올린 사진. 이 휴대폰에만 있다. at 은 어느 리포트의 것인지 정하는 때 */
data class Print(val id: UUID, val at: Instant, val added: Instant)
/** 아직 서버에 넘기지 못한 봉투. 앱이 꺼지거나 연결이 끊겨도 남는다 */
class Outgoing(val row: Long, val id: UUID, val body: Envelope.Body)

/** 이 휴대폰의 저장소. name 이 없으면 앱이 꺼질 때 사라진다(미리보기, 검사). 사진은 파일로 둔다 */
class Shelf(context: Context, name: String?, private val photos: File) : SQLiteOpenHelper(context, name, null, 1) {
    init { photos.mkdirs(); if (name != null) setWriteAheadLoggingEnabled(true) }

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL("create table message(id text primary key, mine integer not null, at integer not null, text text, ratio real not null, stage integer not null, my text, your text, seen integer not null, missing integer not null, lost integer not null, game text, played integer not null)")
        db.execSQL("create index message_at on message(at)")
        db.execSQL("create table memory(id text primary key, mine integer not null, at integer not null, source text, title text not null, list text, about integer not null, day integer, timed integer not null, place text, label text, rank real not null, changed integer not null)")
        db.execSQL("create table outgoing(n integer primary key autoincrement, id text not null, body text not null, photo integer not null)")
        db.execSQL("create table print(id text primary key, at integer not null, added integer not null)")
    }
    override fun onUpgrade(db: SQLiteDatabase, old: Int, new: Int) {}

    /** 함께 저장하거나 모두 그만둔다 */
    fun <T> all(work: () -> T): T {
        val db = writableDatabase
        db.beginTransaction()
        try { return work().also { db.setTransactionSuccessful() } } finally { db.endTransaction() }
    }
    fun clear() = all { listOf("message", "memory", "outgoing", "print").forEach { writableDatabase.delete(it, null, null) } }.also { photos.listFiles()?.forEach { it.delete() } }

    // MARK: 말

    fun put(m: Message) {
        writableDatabase.replaceOrThrow("message", null, ContentValues().apply {
            put("id", m.id.toString()); put("mine", m.mine); put("at", m.at.toEpochMilli()); put("text", m.text); put("ratio", m.ratio); put("stage", m.stage.ordinal)
            put("my", m.myEmoji); put("your", m.yourEmoji); put("seen", m.seen); put("missing", m.missing); put("lost", m.lost); put("game", m.game); put("played", m.played)
        })
    }
    fun message(id: UUID): Message? = messages("id = ?", id.toString(), limit = 1).firstOrNull()
    fun recent(limit: Int): List<Message> = messages("1", order = "at desc, rowid desc", limit = limit)
    fun messages(from: Instant, to: Instant): List<Message> = messages("at >= ? and at < ?", from.ms, to.ms)
    fun photos(from: Instant, to: Instant): List<Message> = messages("text is null and missing = 0 and lost = 0 and at >= ? and at < ?", from.ms, to.ms)
    fun missing(): List<Message> = messages("missing = 1")
    fun count(from: Instant, to: Instant? = null): Int = readableDatabase.rawQuery("select count(*) from message where at >= ?" + if (to == null) "" else " and at < ?", listOfNotNull(from.ms, to?.ms).toTypedArray()).use { it.moveToFirst(); it.getInt(0) }
    fun first(): Instant? = messages("1", limit = 1).firstOrNull()?.at
    private fun messages(where: String, vararg args: String, order: String = "at, rowid", limit: Int? = null): List<Message> =
        readableDatabase.query("message", null, where, args, null, null, order, limit?.toString()).use { c ->
            List(c.count) {
                c.moveToNext()
                Message(c.id("id")!!, c.flag("mine"), c.time("at")!!, c.word("text"), c.getDouble(c.getColumnIndexOrThrow("ratio")), Message.Stage.entries[c.getInt(c.getColumnIndexOrThrow("stage"))],
                    c.word("my"), c.word("your"), c.flag("seen"), c.flag("missing"), c.flag("lost"), c.word("game"), c.flag("played"))
            }
        }

    // MARK: 기억

    fun put(x: Memory) {
        writableDatabase.replaceOrThrow("memory", null, ContentValues().apply {
            put("id", x.id.toString()); put("mine", x.mine); put("at", x.at.toEpochMilli()); put("source", x.from?.toString()); put("title", x.title); put("list", x.list); put("about", x.aboutMe)
            put("day", x.time?.at?.toEpochMilli()); put("timed", x.time?.hasTime ?: false); put("place", x.place); put("label", x.label); put("rank", x.rank); put("changed", x.changed.toEpochMilli())
        })
    }
    fun memories(): List<Memory> = readableDatabase.query("memory", null, null, null, null, null, "at, rowid").use { c ->
        List(c.count) {
            c.moveToNext()
            Memory(c.id("id")!!, c.flag("mine"), c.time("at")!!, c.id("source"), c.word("title")!!, c.word("list"), c.flag("about"), c.time("day")?.let { When(it, c.flag("timed")) },
                c.word("place"), c.word("label"), c.getDouble(c.getColumnIndexOrThrow("rank")), c.time("changed")!!)
        }
    }
    fun forget(id: UUID) { writableDatabase.delete("memory", "id = ?", arrayOf(id.toString())) }

    // MARK: 보낼 것

    fun queue(id: UUID, body: Envelope.Body) {
        writableDatabase.insertOrThrow("outgoing", null, ContentValues().apply { put("id", id.toString()); put("body", Wire.encodeToString(Envelope.Body.serializer(), body)); put("photo", body.kind == "photo") })
    }
    /** 가장 먼저 넣은 것. 사진은 올리는 데 오래 걸려서 다른 말을 막지 않게 따로 보낸다 */
    fun next(photo: Boolean): Outgoing? = readableDatabase.query("outgoing", null, "photo = ?", arrayOf(if (photo) "1" else "0"), null, null, "n", "1").use { c ->
        if (!c.moveToNext()) null else Outgoing(c.getLong(c.getColumnIndexOrThrow("n")), c.id("id")!!, Wire.decodeFromString(Envelope.Body.serializer(), c.word("body")!!))
    }
    fun sent(o: Outgoing) { writableDatabase.delete("outgoing", "n = ?", arrayOf(o.row.toString())) }
    val pending: Boolean get() = readableDatabase.rawQuery("select 1 from outgoing limit 1", null).use { it.count > 0 }

    // MARK: 사진

    fun photo(id: UUID): File = File(photos, "$id.jpg")
    /** 쓰다가 꺼져도 반쪽짜리 사진이 남지 않는다 */
    fun save(id: UUID, photo: ByteArray) {
        val half = File(photos, "$id.part")
        half.writeBytes(photo); half.renameTo(photo(id))
    }
    fun put(p: Print) { writableDatabase.replaceOrThrow("print", null, ContentValues().apply { put("id", p.id.toString()); put("at", p.at.toEpochMilli()); put("added", p.added.toEpochMilli()) }) }
    fun prints(from: Instant, to: Instant): List<Print> = readableDatabase.query("print", null, "at >= ? and at < ?", arrayOf(from.ms, to.ms), null, null, "added desc").use { c ->
        List(c.count) { c.moveToNext(); Print(c.id("id")!!, c.time("at")!!, c.time("added")!!) }
    }
    fun drop(print: UUID) { writableDatabase.delete("print", "id = ?", arrayOf(print.toString())); photo(print).delete() }

    private val Instant.ms: String get() = toEpochMilli().toString()
    private fun Cursor.word(name: String): String? = getString(getColumnIndexOrThrow(name))
    private fun Cursor.id(name: String): UUID? = word(name)?.let(UUID::fromString)
    private fun Cursor.flag(name: String): Boolean = getInt(getColumnIndexOrThrow(name)) != 0
    private fun Cursor.time(name: String): Instant? = getColumnIndexOrThrow(name).let { if (isNull(it)) null else Instant.ofEpochMilli(getLong(it)) }
}
