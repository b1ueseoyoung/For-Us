package com.b1ueseoyoung.forus

import android.content.SharedPreferences
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.edit
import com.b1ueseoyoung.forus.core.AppleTime
import com.b1ueseoyoung.forus.core.Card
import com.b1ueseoyoung.forus.core.Course
import com.b1ueseoyoung.forus.core.Dates
import com.b1ueseoyoung.forus.core.Envelope
import com.b1ueseoyoung.forus.core.Flag
import com.b1ueseoyoung.forus.core.Glance
import com.b1ueseoyoung.forus.core.ID
import com.b1ueseoyoung.forus.core.Mask
import com.b1ueseoyoung.forus.core.Pace
import com.b1ueseoyoung.forus.core.Plan
import com.b1ueseoyoung.forus.core.Play
import com.b1ueseoyoung.forus.core.Plus
import com.b1ueseoyoung.forus.core.Relay
import com.b1ueseoyoung.forus.core.RelayError
import com.b1ueseoyoung.forus.core.Remember
import com.b1ueseoyoung.forus.core.Term
import com.b1ueseoyoung.forus.core.Tint
import com.b1ueseoyoung.forus.core.When
import com.b1ueseoyoung.forus.core.Wire
import com.b1ueseoyoung.forus.core.cut
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.start
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.util.UUID
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Job
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** 메모장의 제목 하나와 그 아래 줄들. 화면은 저장된 것 대신 이 값을 들고 고친다 */
@Immutable
data class Topic(val name: String, val lines: List<Line>, val id: UUID = UUID.randomUUID()) {
    @Immutable
    data class Line(val id: UUID = UUID.randomUUID(), val text: String = "", val from: UUID? = null)
}

@Stable
class Store(
    private val relay: Relay,
    private val box: Shelf,
    /** 없으면 프로필을 저장하지 않는다(미리보기, 검사) */
    private val file: SharedPreferences?,
    private val scope: CoroutineScope,
    val door: Door? = null,
    val shop: Shop? = null,
    /** 장소의 위치를 찾는 지도 */
    private val atlas: Atlas? = null,
    /** 진짜 서버에 붙어 있는지. 그럴 때만 알림을 받고 위젯을 채운다 */
    val live: Boolean = false,
    private val glanced: (Glance?) -> Unit = {},
) {
    @Immutable
    @Serializable
    data class Pair(
        val signed: Boolean = false,
        val me: Card = Card(tint = Tint.APRICOT),
        val you: Card = Card(tint = Tint.LILAC),
        /** 사귄 날. 이어진 뒤에 생긴다 */
        @Serializable(AppleTime::class) val start: Instant? = null,
        /** 상대에게 마지막으로 보낸 내 모습. me 와 다르면 다시 보낸다 */
        val sent: Card? = null,
        /** 내가 부르는 이름. 나에게만 보인다 */
        val nick: String? = null,
        /** 사귄 날을 마지막으로 고친 때 */
        @Serializable(AppleTime::class) val startChanged: Instant? = null,
        /** 지운 약속과 지운 때. 지우기 전에 상대가 고친 것이 늦게 와도 되살아나지 않는다 */
        val gone: Map<ID, @Serializable(AppleTime::class) Instant> = emptyMap(),
        /** 배너를 지운 계절 */
        val shut: String? = null,
        /** 리포트 맨 앞에 쓰기로 고른 사진 */
        val cover: ID? = null,
        /** 로그인한 사람. 다른 사람이 로그인하면 이 휴대폰의 대화를 지운다 */
        val user: ID? = null,
        /** 상대가 연결을 끊었다. 대화는 남겨 둔다 */
        val ended: Boolean = false,
        /** AI 로 정리할지. 아직 묻지 않았으면 null */
        val ai: Boolean? = null,
        /** 만 18세가 되는 날. AI 를 켤 때 적은 생일로 셈하고 이 휴대폰에만 둔다 */
        @Serializable(AppleTime::class) val grown: Instant? = null,
        /** 알림을 받는 이 휴대폰의 번호 */
        val phone: String? = null,
    )

    /** 이 휴대폰에서만 쓰는 설정. 연결을 끊거나 계정을 지워도 남는다 */
    @Immutable
    @Serializable
    data class Prefs(
        /** 대화 글자 크기. 휴대폰의 글자 크기보다 몇 단계 크거나 작은지 */
        val size: Int = 0,
        val shade: Shade = Shade.PHONE,
        /** 새 메시지 알림을 받을지, 알림과 위젯에 내용을 보일지, 앱을 열 때 주인인지 물을지 */
        val bell: Boolean = true,
        val shows: Boolean = true,
        val lock: Boolean = false,
    ) {
        enum class Shade { @SerialName("phone") PHONE, @SerialName("light") LIGHT, @SerialName("dark") DARK }
    }

    var pair by mutableStateOf(read("pair", Pair.serializer()) ?: Pair())
        private set
    var prefs by mutableStateOf(read("prefs", Prefs.serializer()) ?: Prefs())
        private set
    /** 화면이 잠겨 있다. 그동안 온 말은 읽은 것으로 치지 않는다 */
    var shut by mutableStateOf(prefs.lock)
    /** 최근 것이 앞에 온다 */
    var messages by mutableStateOf<List<Message>>(emptyList())
        private set
    var hasOlder by mutableStateOf(false)
        private set
    var memories by mutableStateOf<List<Memory>>(emptyList())
        private set
    var online by mutableStateOf(true)
        private set
    var plus by mutableStateOf(Plus(null, null))
        private set
    /** 초대 링크로 들어온 코드 */
    var invited by mutableStateOf<String?>(null)
    /** 알림이나 위젯을 눌러 들어온 횟수. 바뀌면 채팅을 연다 */
    var knocks by mutableIntStateOf(0)

    private var glance: Glance? = null
    private var glancedOnce = false
    private var checked = false
    private var tied = false
    /** 종이 끊긴 동안 새것 없이 물어본 횟수. 주고받은 것이 있으면 처음부터 센다 */
    private var quiet = 0
    private var developing = false
    private var room = 90
    private var round: Job? = null
    private var again = false
    /** 프로필을 고치는 동안에는 쓰다 만 이름을 보내지 않는다 */
    var editing = false

    init { reload() }

    private fun <T> read(name: String, kind: kotlinx.serialization.KSerializer<T>): T? = file?.getString(name, null)?.let { runCatching { Wire.decodeFromString(kind, it) }.getOrNull() }

    fun prefer(change: Prefs.() -> Prefs) {
        prefs = prefs.change()
        file?.edit { putString("prefs", Wire.encodeToString(Prefs.serializer(), prefs)) }
        glance()
    }
    fun edit(change: Pair.() -> Pair) {
        pair = pair.change()
        file?.edit { putString("pair", Wire.encodeToString(Pair.serializer(), pair)) }
        glance()
    }
    /** 알림은 서버가 보내므로 서버에도 적는다. 닿지 못하면 되돌린다 */
    suspend fun notify(bell: Boolean, shows: Boolean) {
        val old = prefs
        prefer { copy(bell = bell, shows = shows) }
        val phone = pair.phone ?: return
        try { relay.device(phone, heard) } catch (e: RelayError) { prefer { copy(bell = old.bell, shows = old.shows) }; throw e }
    }
    /** 알림에 내용을 보일지. 알림을 껐으면 null */
    private val heard: Boolean? get() = if (prefs.bell) prefs.shows else null

    /** 이어진 두 사람의 화면을 보여 줄 때인지 */
    val home: Boolean get() = pair.signed && pair.start != null && pair.me.name.isNotEmpty()

    /** 위젯과 알림이 볼 요약을 바뀌었을 때만 적는다 */
    private fun glance() {
        if (!live) return
        val start = pair.start
        val g = if (!home || start == null) null else {
            val today = LocalDate.now().start()
            val last = messages.firstOrNull { !it.mine }
            val plans = memories.mapNotNull { x -> x.time?.takeIf { it.at >= today }?.let { Glance.Coming(x.name, it) } }.sortedBy { it.time.at }.take(5)
            Glance(partner, pair.me.tint, pair.you.tint, start, last?.let { Glance.Said(line(it), it.at) }, plans)
        }
        if (glancedOnce && glance == g) return
        glancedOnce = true; glance = g; glanced(g)
    }
    /** 위젯에 보일 상대의 마지막 말 */
    private fun line(m: Message): String = if (!prefs.shows) "메시지를 보냈어요" else m.text?.cut(200) ?: "사진을 보냈어요"

    // MARK: 가입과 연결

    fun introduce(name: String, tint: Tint) = edit {
        copy(me = me.copy(name = name, tint = tint), you = if (you.name.isEmpty() && you.tint == tint) you.copy(tint = if (tint == Tint.LILAC) Tint.APRICOT else Tint.LILAC) else you)
    }
    suspend fun invite(): String = relay.invite()
    suspend fun accept(code: String) { relay.accept(code); sync() }
    fun link(code: String): String? = relay.link(code)

    /** 초대 링크, 위젯, 알림이 여는 주소. forus://join/123456, forus://chat */
    fun visit(host: String?, last: String?) {
        when (host) {
            "join" -> if (pair.start == null && last?.length == 6) invited = last
            "chat" -> knocks += 1
        }
    }

    /** 로그인했다. 같은 사람이면 이 휴대폰의 대화가 그대로 이어진다 */
    suspend fun entered(user: UUID) {
        val phone = pair.phone
        if (pair.user != null && pair.user != user) wipe(all = true)
        edit { copy(user = user, phone = phone, signed = true) }
        shop?.enter(user)
        if (phone != null) quietly { relay.device(phone, heard) }
        checked = false; sync()
    }
    /** 대화는 이 휴대폰에 남는다 */
    suspend fun logout() {
        pair.phone?.let { quietly { relay.device(it, null) } }
        door?.leave(); shop?.leave(); edit { copy(signed = false) }
    }
    /** 연결을 끊는다. 상대가 먼저 끊었으면 이 휴대폰만 비운다 */
    suspend fun unlink() {
        if (!pair.ended) relay.leave()
        wipe(all = false)
    }
    suspend fun flag(why: Flag, m: Message?) { if (live) relay.flag(why, m?.let { Flag.Said(it.text, it.at) }) }
    suspend fun erase() {
        relay.erase()
        door?.leave(); shop?.leave(); wipe(all = true)
    }
    /** all 이 아니면 로그인과 내 모습은 남긴다 */
    private fun wipe(all: Boolean) {
        edit { if (all) Pair() else Pair(signed = signed, me = me, user = user, ai = ai, grown = grown, phone = phone) }
        box.clear(); checked = false; reload()
    }
    fun phone(token: String) {
        edit { copy(phone = token) }
        scope.launch { quietly { relay.device(token, heard) } }
    }
    private suspend fun quietly(work: suspend () -> Unit) { try { work() } catch (_: RelayError) {} }

    // MARK: 대화

    val partner: String get() = pair.nick ?: pair.you.name.ifEmpty { "상대" }
    val dayNumber: Int get() = pair.start?.let { Dates.count(it, now()) } ?: 1
    val births: List<Dates.Birthday> get() = listOfNotNull(pair.me.birth?.let { Dates.Birthday("내 생일", it.day()) }, pair.you.birth?.let { Dates.Birthday("$partner 생일", it.day()) })

    fun send(text: String): Message = add(Message(mine = true, text = text), Envelope.Body.text(text))
    fun send(photo: ByteArray, ratio: Double): Message {
        val m = Message(mine = true, ratio = ratio)
        box.save(m.id, photo)
        return add(m, Envelope.Body.photo(ratio))
    }
    fun send(play: Play): Message = add(Message(mine = true, text = play.say, game = Wire.encodeToString(Play.serializer(), play)), Envelope.Body.play(play))
    private fun add(m: Message, body: Envelope.Body): Message { box.all { box.put(m); box.queue(m.id, body) }; room = 90; commit(); return m } // 보내면 맨 아래로 내려가니 거슬러 불러온 말은 접는다

    fun finish(m: Message) = change(m.id) { copy(played = true) }
    private fun change(id: UUID?, change: Message.() -> Message) { val m = message(id) ?: return; box.put(m.change()); reload() }

    /** 놀이의 결과를 글로 */
    fun result(m: Message): String? {
        val p = m.play ?: return null
        if (p.way == Play.Way.WHEEL) return p.items[p.pick]
        p.stops?.takeIf { it.isNotEmpty() }?.let { stops -> return Say.day(stops.first().at) + "\n" + stops.joinToString("\n") { "${Say.clock(it.at)} ${it.name}" } }
        return listOf(pair.me.name to m.mine, partner to !m.mine).joinToString("\n") { (name, starter) -> "$name: ${p.share(starter).joinToString(", ")}" }
    }

    fun react(m: Message, emoji: String) {
        val now = message(m.id) ?: return
        val mine = if (now.myEmoji == emoji) null else emoji
        box.all { box.put(now.copy(myEmoji = mine)); box.queue(UUID.randomUUID(), Envelope.Body.react(m.id, mine)) }; commit()
    }

    /** 채팅이 보이는 동안 부른다. 새로 본 말이 있으면 읽었다고 알린다 */
    fun see() {
        if (shut) return
        val fresh = messages.filter { !it.mine && !it.seen }
        if (fresh.isEmpty()) return
        box.all {
            fresh.forEach { box.put(it.copy(seen = true)) }
            fresh.map { it.id }.chunked(200).forEach { box.queue(UUID.randomUUID(), Envelope.Body.read(it)) } // 봉투 하나에 담기는 만큼
        }
        commit()
    }

    fun older() { room += 90; reload() }
    /** 오래된 말까지 거슬러 불러온다. 이 휴대폰에 없는 말이면 false */
    fun reveal(id: UUID): Boolean {
        val at = message(id)?.at ?: return false
        val newer = box.count(at)
        if (newer + 20 > room) { room = newer + 40; reload() }
        return true
    }
    fun message(id: UUID?): Message? = id?.let { box.message(it) }
    /** 사진이 든 파일 */
    fun photo(id: UUID): File = box.photo(id)
    /** 그 기간에 오간 사진 */
    fun photos(from: Instant, to: Instant): List<Message> = box.photos(from, to)

    // MARK: 계절 리포트가 읽는 것

    fun messages(term: Term): List<Message> = box.messages(term.from, term.to)
    fun count(term: Term): Int = box.count(term.from, term.to)
    /** 직접 올린 사진, 나중에 올린 것부터 */
    fun prints(term: Term): List<Print> = box.prints(term.from, term.to)
    /** 올린 사진을 맨 앞에 쓴다 */
    fun addPrint(photo: ByteArray, at: Instant) {
        val p = Print(UUID.randomUUID(), at, now())
        box.save(p.id, photo); box.put(p); edit { copy(cover = p.id) }
    }
    fun dropPrint(id: UUID) { box.drop(id); edit { copy(cover = null) } }
    /** 처음 이야기한 때 */
    val began: Instant? get() = box.first()

    // MARK: 기억하기

    fun memory(of: Message): Memory? = memories.firstOrNull { it.from == of.id }
    fun memory(id: UUID?): Memory? = memories.firstOrNull { it.id == id }

    val thinks: Boolean get() = relay.thinks
    /** AI 를 쓸 수 있는데 아직 써도 되는지 묻지 않았다 */
    val shouldAsk: Boolean get() = relay.thinks && pair.ai == null
    /** 만 18세가 되었는지. 아직 묻지 않았으면 null */
    val adult: Boolean? get() = pair.grown?.let { it <= now() }
    /** AI 로 보내도 되는지. 동의했고 만 18세 이상이어야 한다 */
    val sends: Boolean get() = relay.thinks && pair.ai == true && adult == true
    /** 서버도 나이를 확인한 계정만 받는다. 이 계정이 처음이면 확인했다고 알리고 다시 묻는다 */
    private suspend fun <T> asAdult(ask: suspend () -> T): T = try { ask() } catch (e: RelayError) { if (e.why != RelayError.Why.AGE) throw e; relay.grown(); ask() }

    /** 고른 말 하나를 AI 로 정리한다. 꺼 두었거나, 다 썼거나, 연결이 안 되면 null 이고 그때는 휴대폰 안의 규칙으로 정리한다 */
    suspend fun think(m: Message): Remember.Item? {
        val text = m.text
        if (!sends || text == null) return null
        val safe = Mask.apply(text).text
        return try {
            val a = asAdult { relay.think(safe.cut(1000), m.at) }
            plus = plus.copy(left = a.left)
            Remember.item(safe, m.at, a.value)
        } catch (e: RelayError) { if (e.why == RelayError.Why.USED_UP) plus = plus.copy(left = 0); null }
    }
    /** 데이트 코스를 누가 정했는지. 휴대폰이 정했으면 그 까닭 */
    enum class By { AI, OFF, USED, BROKEN }
    /** 순서를 정한다. AI 를 쓸 수 없으면 가까운 순서로 정한다 */
    suspend fun route(names: List<String>, start: Instant): kotlin.Pair<List<Course.Place>, By> {
        val points = Course.settle(atlas?.find(names.map { n -> if (Mask.apply(n).found.all { it == "상세 주소" }) n else "" }).orEmpty())
        val xs = names.mapIndexed { i, n -> Course.Place(n, points.getOrNull(i)) }
        var by = By.OFF
        if (sends) by = try {
            val a = asAdult { relay.route(names.map { Mask.apply(it).text }, Course.gaps(xs), start) }
            plus = plus.copy(left = a.left)
            Course.order(xs, a.value)?.let { return it to By.AI }
            By.BROKEN
        } catch (e: RelayError) { if (e.why == RelayError.Why.USED_UP) { plus = plus.copy(left = 0); By.USED } else By.BROKEN }
        return Course.near(xs, start).map { xs[it] } to by
    }
    /** 대화에 있는 코스를 두 사람 달력에 넣는다 */
    fun book(m: Message): Memory? {
        val stops = m.play?.stops
        val first = stops?.firstOrNull() ?: return null
        if (memory(m) != null) return null
        val name = Course.title(first.name)
        return keep(Memory(mine = true, from = m.id, title = name, time = When(first.at, true), place = stops.joinToString(", ") { it.name }, label = name))
    }
    suspend fun count() {
        val p = try { relay.plus() } catch (_: RelayError) { return }
        val until = plus.until
        plus = if (p.until == null && until != null && until > now()) plus else p // 막 샀으면 결제 소식이 서버에 닿기 전일 수 있다
    }
    fun bought(until: Instant) { plus = Plus(null, until) }

    /** 메시지 하나를 기억함에 넣는다. 약속이면 상대의 달력에도 들어간다 */
    fun remember(m: Message, thought: Remember.Item? = null): Memory? {
        val text = m.text ?: return null
        if (memory(m) != null) return null
        // 약속은 리포트와 공유 그림에도 이름이 나오므로 가려서 넣는다. 메모는 이 휴대폰을 떠나지 않으므로 적힌 그대로 둔다
        val plain = Remember.item(text, m.at)
        val safe = Mask.apply(text)
        var item = thought ?: if (plain.kind == Remember.Kind.PLAN) Remember.item(safe.text, m.at) else plain
        if (item.kind != Remember.Kind.PLAN && safe.found.isNotEmpty()) item = item.copy(title = plain.title) // AI 는 가린 글을 받아서, 메모 제목에 정작 적어 둘 번호가 빠져 있다
        return keep(Memory(mine = true, from = m.id, title = item.title, list = item.list, aboutMe = item.aboutListener != m.mine, time = item.time, place = item.place, label = item.label))
    }
    /** 대화 없이 달력에 바로 적는다 */
    fun plan(name: String, time: When, place: String?): Memory = keep(Memory(mine = true, title = name, time = time, place = place, label = name))
    private fun keep(x: Memory): Memory { box.all { box.put(x); share(x) }; commit(); return x }
    /** 지우고, 되돌리는 방법을 돌려준다 */
    fun forget(x: Memory): () -> Unit {
        val at = later(x.changed)
        box.all { if (x.time != null) box.queue(UUID.randomUUID(), Envelope.Body.unplan(x.id, at)); box.forget(x.id) }
        if (x.time != null) bury(x.id, at)
        commit()
        return { if (memory(x.id) == null) keep(x.copy(changed = later(at))) }
    }
    /** 약속을 고친다. 상대의 달력도 바뀐다 */
    fun change(id: UUID, name: String, time: When, place: String?) {
        val x = memory(id) ?: return
        if (x.time != null) keep(x.copy(label = if (name != x.name) name else x.label, time = time, place = place, changed = later(x.changed)))
    }
    private fun share(x: Memory) {
        val time = x.time ?: return
        box.queue(UUID.randomUUID(), Envelope.Body.plan(Plan(x.id, x.title, time, x.place, x.from, x.label, if (x.mine) null else true, x.changed)))
    }
    /** 두 휴대폰의 시계가 달라도, 상대가 고친 것을 보고 다시 고치면 언제나 그보다 나중이 된다 */
    private fun later(than: Instant): Instant = maxOf(now(), than.plusMillis(1))
    /** 서버는 7일이 지난 봉투를 버리므로 지운 기록도 한 달이면 충분하다 */
    private fun bury(id: UUID, at: Instant) { val old = now().minusSeconds(30 * 86400); edit { copy(gone = gone.filterValues { it > old } + (id to at)) } }

    // MARK: 메모장

    fun pad(aboutMe: Boolean): List<Topic> {
        val xs = memories.filter { it.time == null && it.aboutMe == aboutMe }.sortedBy { it.rank }
        return (Remember.lists + xs.mapNotNull { it.list }).distinct().map { n -> Topic(n, xs.filter { (it.list ?: Remember.OTHER) == n }.map { Topic.Line(it.id, it.title, it.from) }) }.filter { it.lines.isNotEmpty() }
    }
    /** 메모지에 보이는 그대로 저장한다. 빈 줄은 버린다 */
    fun write(pad: List<Topic>, aboutMe: Boolean) {
        val old = memories.filter { it.time == null && it.aboutMe == aboutMe }.associateByTo(HashMap()) { it.id }
        var n = 0.0
        box.all {
            for (t in pad) for (l in t.lines) {
                val text = l.text.trim()
                if (text.isEmpty()) continue
                val x = old.remove(l.id) ?: Memory(l.id, mine = true, from = l.from, title = text, aboutMe = aboutMe)
                val new = x.copy(title = text, list = t.name.trim().ifEmpty { Remember.OTHER }, rank = n)
                if (new != memory(l.id)) box.put(new)
                n += 1
            }
            old.keys.forEach(box::forget)
        }
        remind()
    }

    // MARK: 우리

    fun since(day: LocalDate) {
        val at = later(pair.startChanged ?: Instant.EPOCH)
        edit { copy(start = day.start(), startChanged = at) }
        box.queue(UUID.randomUUID(), Envelope.Body.start(day.start(), at)); commit()
    }

    // MARK: 배달

    private fun commit() { quiet = 0; reload(); settle() }
    /** 화면을 떠나도 끝까지 주고받는다 */
    fun settle() { scope.launch { sync(); develop() } }
    private fun reload() {
        val found = box.recent(room + 1)
        hasOlder = found.size > room
        messages = found.take(room)
        remind()
    }
    private fun remind() { memories = box.memories(); glance() }

    /** 앱이 보이는 동안 계속 돈다. 종이 이어져 있으면 울릴 때 받고, 끊겨 있으면 물어본다. 조용하면 뜸하게 묻는다([Pace]) */
    suspend fun run(every: Long) {
        checked = false; quiet = 0
        try {
            coroutineScope {
                launch { relay.bell().collect { if (tied != it) quiet = 0; tied = it; sync(); scope.launch { develop() } } }
                while (true) {
                    val was = online
                    sync(); this@Store.scope.launch { develop() }
                    if (online && !was) quiet = 0
                    var turns = 0
                    do { delay(every); turns += 1 } while (turns < Pace.turns(tied, online, quiet))
                    quiet += 1
                }
            }
        } finally { tied = false }
    }
    /** 앱이 뒤로 가거나 알림이 왔을 때 한 번 주고받는다 */
    suspend fun once() { sync(); develop() }
    val pending: Boolean get() = home && !pair.ended && box.pending

    /** 밀린 것을 보내고, 온 것을 받는다. 이미 돌고 있으면 한 번 더 돌게 하고 끝날 때까지 기다린다 */
    suspend fun sync() {
        round?.let { again = true; it.join(); return }
        val t = scope.launch(start = CoroutineStart.LAZY) { try { do { again = false; pass() } while (again) } finally { round = null } }
        round = t; t.join()
    }
    /** 저장한 뒤에만 서버에서 지우므로 중간에 끊겨도 잃어버리지 않는다 */
    private suspend fun pass() {
        if (!pair.signed || pair.ended) return
        try {
            if (!checked || pair.start == null) {
                val day = relay.linked(); checked = true; online = true
                if (day == null) { if (pair.start != null) edit { copy(ended = true) }; return }
                if (pair.start == null) { edit { copy(start = day) }; box.queue(UUID.randomUUID(), Envelope.Body.hi) }
            }
            if (!editing && pair.me.name.isNotEmpty() && pair.sent != pair.me) { box.queue(UUID.randomUUID(), Envelope.Body.card(pair.me)); edit { copy(sent = me) } }
            var moved = false
            while (true) {
                val next = box.next(photo = false) ?: break
                relay.send(next.id, next.body)
                box.all { message(next.id)?.let { if (it.stage < Message.Stage.SENT) { box.put(it.copy(stage = Message.Stage.SENT)); moved = true } }; box.sent(next) }
            }
            if (moved) reload()
            val mail = relay.pull()
            online = true
            if (mail.isEmpty()) return
            quiet = 0
            // 이미 받은 사진이 또 왔다. 보낸 쪽이 답을 못 들어 다시 올린 것이니 서버에서 다시 치운다
            val twice = mail.filter { it.body.kind == "photo" && message(it.id)?.missing == false }.map { it.id }
            box.all { mail.forEach(::open) }
            reload()
            val said = mail.filter { it.body.kind == "text" || it.body.kind == "photo" }.mapNotNull { message(it.id) }
            if (said.isNotEmpty()) relay.send(UUID.randomUUID(), Envelope.Body.got(said.map { it.id }, said.map { it.at }))
            relay.ack(mail.map { it.id })
            for (id in twice) quietly { relay.drop(id) }
            again = true // 남은 봉투와, 받고 나서 답할 것이 있을 수 있다
        } catch (e: CancellationException) { throw e } catch (e: RelayError) {
            when (e.why) {
                RelayError.Why.SIGNED_OUT -> edit { copy(signed = false) } // 다시 로그인하면 이어진다
                RelayError.Why.NOT_LINKED -> edit { copy(ended = true) }
                else -> online = false
            }
        }
    }

    /** 밀린 사진을 올리고, 온 사진을 받는다. 받으면 서버에서 바로 치운다 */
    suspend fun develop() {
        if (developing || !home || pair.ended) return
        developing = true
        try {
            while (true) {
                val next = box.next(photo = true) ?: break
                val data = photo(next.id)
                if (data.exists()) { relay.put(next.id, data.readBytes()); relay.send(next.id, next.body) }
                box.all { message(next.id)?.let { if (it.stage < Message.Stage.SENT) box.put(it.copy(stage = Message.Stage.SENT)) }; box.sent(next) }
                reload()
            }
            for (m in box.missing()) {
                val photo = try { relay.fetch(m.id) } catch (e: RelayError) { if (e.why != RelayError.Why.NOT_FOUND) throw e; null } // 7일이 지나 치워졌다
                if (photo != null) box.save(m.id, photo)
                change(m.id) { copy(lost = photo == null, missing = false) }
                if (photo != null) quietly { relay.drop(m.id) }
            }
        } catch (_: RelayError) {} finally { developing = false } // 연결되면 다시 한다
    }

    private fun open(e: Envelope) {
        val b = e.body
        when (b.kind) {
            "text" -> if (message(e.id) == null) box.put(Message(e.id, false, e.at, b.text ?: "", stage = Message.Stage.GOT, game = b.play?.takeIf { it.fine }?.let { Wire.encodeToString(Play.serializer(), it) }))
            "photo" -> if (message(e.id) == null) box.put(Message(e.id, false, e.at, null, (b.ratio ?: 1.0).coerceIn(0.3, 4.0), Message.Stage.GOT, missing = true))
            "hi" -> {
                edit { copy(sent = null) }
                val day = pair.start
                val at = pair.startChanged
                if (day != null && at != null) box.queue(UUID.randomUUID(), Envelope.Body.start(day, at))
                val today = LocalDate.now().start()
                box.memories().filter { x -> x.time?.let { it.at >= today } == true }.forEach(::share)
            }
            "react" -> message(b.refs?.firstOrNull())?.let { box.put(it.copy(yourEmoji = b.emoji)) }
            "got", "read" -> {
                val stage = if (b.kind == "got") Message.Stage.GOT else Message.Stage.READ
                b.refs.orEmpty().forEachIndexed { i, id ->
                    val m = message(id)?.takeIf { it.mine } ?: return@forEachIndexed
                    box.put(m.copy(stage = maxOf(m.stage, stage), at = b.times?.getOrNull(i) ?: m.at)) // 내 시계 대신 상대 휴대폰에 적힌 때로 맞춘다
                }
            }
            "card" -> b.card?.let { c -> edit { copy(you = c) } }
            "plan" -> {
                val p = b.plan ?: return
                val old = box.memories().firstOrNull { it.id == p.id }
                val at = p.changed ?: e.at
                if (at <= maxOf(old?.changed ?: Instant.EPOCH, pair.gone[p.id] ?: Instant.EPOCH)) return
                box.put((old ?: Memory(p.id, p.yours ?: false, e.at, p.from, p.title)).copy(time = p.time, place = p.place, label = p.label, changed = at))
            }
            "unplan" -> {
                val id = b.refs?.firstOrNull() ?: return
                val at = b.changed ?: e.at
                val x = box.memories().firstOrNull { it.id == id }
                if (x != null) { if (x.time == null || at <= x.changed) return; box.forget(id) }
                bury(id, at)
            }
            "start" -> {
                val day = b.start
                val at = b.changed
                if (day != null && at != null && at > (pair.startChanged ?: Instant.EPOCH)) edit { copy(start = day, startChanged = at) }
            }
        } // 나머지는 새 버전이 보낸 모르는 봉투
    }
}
