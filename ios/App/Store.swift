import ForUSCore
import SwiftData
import SwiftUI
import WidgetKit

@Model final class Message {
    @Attribute(.unique) var id: UUID
    var mine: Bool
    var at: Date
    var text: String?
    @Attribute(.externalStorage) var photo: Data?
    var ratio: Double
    var stageRaw: Int
    var myEmoji: String?
    var yourEmoji: String?
    /// 상대의 말이면 내가 봤는지
    var seen: Bool
    /// 봉투는 왔는데 사진은 아직 받는 중
    var missing: Bool = false
    /// 받기 전에 서버에서 지워진 사진
    var lost: Bool = false
    /// 룰렛이나 사다리. 글(text)에는 무엇을 했는지만 있고 결과는 여기에 있다
    var game: Data?
    /// 놀이가 끝나서 결과를 봤는지
    var played: Bool = false

    var play: Play? { game.flatMap { try? JSONDecoder().decode(Play.self, from: $0) } }
    /// 글이 없는 말이 사진이다
    var isPhoto: Bool { text == nil }
    /// 사진이 이 휴대폰에 있어서 크게 보고 저장할 수 있다
    var hasPhoto: Bool { isPhoto && !missing && !lost }

    enum Stage: Int, Comparable {
        case waiting, sent, got, read
        static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }
    }
    var stage: Stage { get { Stage(rawValue: stageRaw) ?? .waiting } set { stageRaw = newValue.rawValue } }

    init(id: UUID = UUID(), mine: Bool, at: Date = .now, text: String? = nil, photo: Data? = nil, ratio: Double = 1, stage: Stage = .waiting, seen: Bool = false) {
        self.id = id; self.mine = mine; self.at = at; self.text = text; self.photo = photo; self.ratio = ratio; stageRaw = stage.rawValue; self.seen = seen
    }
}

/// 기억함에 있는 것. 날짜가 있으면 두 사람의 약속, 없으면 나만 보는 메모
@Model final class Memory {
    @Attribute(.unique) var id: UUID
    var mine: Bool
    var at: Date
    var from: UUID?
    var title: String
    var list: String?
    var aboutMe: Bool
    var day: Date?
    var hasTime: Bool
    var place: String?
    /// 직접 고쳐 적은 약속 이름
    var label: String?
    /// 메모장에서 놓이는 순서
    var rank: Double = 0
    /// 넣거나 마지막으로 고친 때
    var changed: Date = Date.distantPast

    var name: String { label ?? (day == nil ? title : Remember.brief(title)) }
    var when: When? { day.map { When(at: $0, hasTime: hasTime) } }

    init(id: UUID = UUID(), mine: Bool, at: Date = .now, from: UUID?, title: String, list: String? = nil, aboutMe: Bool = false, when: When? = nil, place: String? = nil) {
        self.id = id; self.mine = mine; self.at = at; self.from = from; self.title = title; self.list = list; self.aboutMe = aboutMe; day = when?.at; hasTime = when?.hasTime ?? false; self.place = place; rank = at.timeIntervalSince1970; changed = at
    }
    /// 지운 것을 되돌릴 때 쓴다. 지운 원본은 다시 읽을 수 없다
    func copy() -> Memory {
        let c = Memory(id: id, mine: mine, at: at, from: from, title: title, list: list, aboutMe: aboutMe, when: when, place: place)
        c.label = label; c.rank = rank; c.changed = changed; return c
    }
}

/// 메모장의 제목 하나와 그 아래 줄들. 화면은 저장된 것 대신 이 값을 들고 고친다
struct Topic: Identifiable, Equatable {
    struct Line: Identifiable, Equatable { var id = UUID(); var text = ""; var from: UUID? }
    var id = UUID()
    var name: String, lines: [Line]
}

/// 대화에 없이 계절 리포트에만 직접 올린 사진. 이 폰에만 있다
@Model final class Print {
    @Attribute(.unique) var id: UUID
    /// 어느 리포트의 것인지 정하는 때
    var at: Date
    /// 올린 때
    var added: Date
    @Attribute(.externalStorage) var photo: Data
    init(at: Date, photo: Data) { id = UUID(); self.at = at; added = .now; self.photo = photo }
}

/// 아직 서버에 넘기지 못한 봉투. 앱이 꺼지거나 연결이 끊겨도 남는다
@Model final class Outgoing {
    @Attribute(.unique) var id: UUID
    var at: Date
    var body: Data
    /// 사진은 올리는 데 오래 걸려서 다른 말을 막지 않게 따로 보낸다
    var photo: Bool = false
    init(id: UUID, body: Data, photo: Bool = false) { self.id = id; at = .now; self.body = body; self.photo = photo }
}

@MainActor @Observable final class Store {
    struct Pair: Codable, Equatable {
        var signed = false
        var me = Card(tint: .apricot), you = Card(tint: .lilac)
        /// 사귄 날. 이어진 뒤에 생긴다
        var start: Date?
        /// 상대에게 마지막으로 보낸 내 모습. me 와 다르면 다시 보낸다
        var sent: Card?
        /// 내가 부르는 이름. 나에게만 보인다
        var nick: String?
        /// 사귄 날을 마지막으로 고친 때
        var startChanged: Date?
        /// 지운 약속과 지운 때. 지우기 전에 상대가 고친 것이 늦게 와도 되살아나지 않는다
        var gone: [UUID: Date]?
        /// 배너를 지운 계절
        var shut: String?
        /// 리포트 맨 앞에 쓰기로 고른 사진
        var cover: UUID?
        /// 로그인한 사람. 다른 사람이 로그인하면 이 폰의 대화를 지운다
        var user: UUID?
        /// 상대가 연결을 끊었다. 대화는 남겨 둔다
        var ended: Bool?
        /// AI 로 정리할지. 아직 묻지 않았으면 nil
        var ai: Bool?
        /// 만 18세가 되는 날. AI 를 켤 때 적은 생일로 셈하고 이 휴대폰에만 둔다
        var grown: Date?
        /// 알림을 받는 이 휴대폰의 번호
        var phone: String?
    }

    /// 이 휴대폰에서만 쓰는 설정. 연결을 끊거나 계정을 지워도 남는다
    struct Prefs: Codable, Equatable {
        enum Shade: String, Codable, CaseIterable { case phone, light, dark }
        /// 대화 글자 크기. 아이폰의 글자 크기보다 몇 단계 크거나 작은지
        var size = 0
        var shade = Shade.phone
        /// 새 메시지 알림을 받을지, 알림과 위젯에 내용을 보일지, 앱을 열 때 주인인지 물을지
        var bell = true, shows = true, lock = false
        init() {}
        init(from d: Decoder) throws { // 설정이 늘어도 전에 고른 것을 잃지 않는다
            let c = try d.container(keyedBy: CodingKeys.self), old = Prefs()
            size = try c.decodeIfPresent(Int.self, forKey: .size) ?? old.size
            shade = try c.decodeIfPresent(Shade.self, forKey: .shade) ?? old.shade
            bell = try c.decodeIfPresent(Bool.self, forKey: .bell) ?? old.bell
            shows = try c.decodeIfPresent(Bool.self, forKey: .shows) ?? old.shows
            lock = try c.decodeIfPresent(Bool.self, forKey: .lock) ?? old.lock
        }
    }

    private(set) var pair: Pair
    private(set) var prefs: Prefs
    /// 화면이 잠겨 있다. 그동안 온 말은 읽은 것으로 치지 않는다
    var shut = false
    /// 최근 것이 앞에 온다
    private(set) var messages: [Message] = []
    private(set) var hasOlder = false
    private(set) var memories: [Memory] = []
    private(set) var online = true
    private(set) var plus = Plus(left: nil, until: nil)
    /// 초대 링크로 들어온 코드
    var invited: String?
    /// 알림이나 위젯을 눌러 들어온 횟수. 바뀌면 채팅을 연다
    var knocks = 0

    /// context 는 container 를 붙잡지 않는다. 함께 들고 있지 않으면 저장할 때 앱이 꺼진다
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let relay: any Relay
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored let door: (any Door)?
    @ObservationIgnored let shop: (any Shop)?
    /// 장소의 위치를 찾는 지도
    @ObservationIgnored private let atlas: (any Atlas)?
    /// 진짜 서버에 붙어 있는지. 그럴 때만 알림을 받고 위젯을 채운다
    @ObservationIgnored let live: Bool
    @ObservationIgnored private var glanced: Glance??
    @ObservationIgnored private var checked = false
    @ObservationIgnored private var tied = false
    /// 종이 끊긴 동안 새것 없이 물어본 횟수. 주고받은 것이 있으면 처음부터 센다
    @ObservationIgnored private var quiet = 0
    @ObservationIgnored private var developing = false
    @ObservationIgnored private var room = 90
    @ObservationIgnored private var round: Task<Void, Never>?
    @ObservationIgnored private var again = false
    /// 프로필을 고치는 동안에는 쓰다 만 이름을 보내지 않는다
    @ObservationIgnored var editing = false

    static let models: [any PersistentModel.Type] = [Message.self, Memory.self, Outgoing.self, Print.self]

    /// defaults 가 없으면 프로필을 저장하지 않는다(미리보기, 테스트)
    init(relay: any Relay, container: ModelContainer, defaults: UserDefaults? = nil, door: (any Door)? = nil, shop: (any Shop)? = nil, atlas: (any Atlas)? = nil, live: Bool = false) {
        self.atlas = atlas; self.relay = relay; self.defaults = defaults; self.container = container; self.door = door; self.shop = shop; self.live = live
        context = container.mainContext
        context.autosaveEnabled = false
        pair = defaults?.data(forKey: "pair").flatMap { try? JSONDecoder().decode(Pair.self, from: $0) } ?? Pair()
        prefs = defaults?.data(forKey: "prefs").flatMap { try? JSONDecoder().decode(Prefs.self, from: $0) } ?? Prefs()
        shut = prefs.lock
        reload()
    }

    func prefer(_ change: (inout Prefs) -> Void) {
        change(&prefs)
        defaults?.set(try? JSONEncoder().encode(prefs), forKey: "prefs")
        glance()
    }
    /// 알림은 서버가 보내므로 서버에도 적는다. 닿지 못하면 되돌린다
    func notify(bell: Bool, shows: Bool) async throws {
        let old = prefs
        prefer { $0.bell = bell; $0.shows = shows }
        guard let phone = pair.phone else { return }
        do { try await relay.device(phone, shows: heard) } catch { prefer { $0.bell = old.bell; $0.shows = old.shows }; throw error }
    }
    /// 알림에 내용을 보일지. 알림을 껐으면 nil
    private var heard: Bool? { prefs.bell ? prefs.shows : nil }

    func edit(_ change: (inout Pair) -> Void) {
        change(&pair)
        defaults?.set(try? JSONEncoder().encode(pair), forKey: "pair")
        glance()
    }
    /// 이어진 두 사람의 화면을 보여 줄 때인지
    var home: Bool { pair.signed && pair.start != nil && !pair.me.name.isEmpty }

    /// 위젯과 알림이 볼 요약을 바뀌었을 때만 적는다
    private func glance() {
        guard live else { return }
        var g: Glance?
        if home, let start = pair.start {
            let today = Calendar.current.startOfDay(for: .now), last = messages.first { !$0.mine }
            let plans = memories.compactMap { x in x.when.map { (x.name, $0) } }.filter { $0.1.at >= today }.sorted { $0.1.at < $1.1.at }.prefix(5)
            g = Glance(partner: partner, me: pair.me.tint, you: pair.you.tint, start: start, last: last.map { .init(text: line($0), at: $0.at) }, plans: plans.map { .init(name: $0.0, when: $0.1) })
        }
        guard glanced != .some(g) else { return }
        glanced = .some(g); Glance.save(g); WidgetCenter.shared.reloadAllTimelines()
    }

    /// 위젯에 보일 상대의 마지막 말
    private func line(_ m: Message) -> String {
        if !prefs.shows { return "메시지를 보냈어요" }
        guard let text = m.text else { return "사진을 보냈어요" }
        return String(text.prefix(200))
    }

    // MARK: 가입과 연결

    func introduce(name: String, tint: Tint) {
        edit { $0.me.name = name; $0.me.tint = tint; if $0.you.name.isEmpty && $0.you.tint == tint { $0.you.tint = tint == .lilac ? .apricot : .lilac } }
    }
    func invite() async throws -> String { try await relay.invite() }
    func accept(_ code: String) async throws { try await relay.accept(code); await sync() }
    func link(_ code: String) -> URL? { relay.link(code) }

    /// 초대 링크, 위젯, 알림이 여는 주소
    func visit(_ url: URL) {
        switch url.host() {
        case "join": if pair.start == nil, url.lastPathComponent.count == 6 { invited = url.lastPathComponent }
        case "chat": knocks += 1
        default: break
        }
    }

    /// 로그인했다. 같은 사람이면 이 폰의 대화가 그대로 이어진다
    func entered(_ user: UUID) async {
        let phone = pair.phone
        if let old = pair.user, old != user { await wipe(all: true) }
        edit { $0.user = user; $0.phone = phone; $0.signed = true }
        shop?.enter(user); if let phone { try? await relay.device(phone, shows: heard) }
        checked = false; await sync()
    }
    /// 대화는 이 폰에 남는다
    func logout() async {
        if let p = pair.phone { try? await relay.device(p, shows: nil) }
        await door?.leave(); shop?.leave(); edit { $0.signed = false }
    }
    /// 연결을 끊는다. 상대가 먼저 끊었으면 이 폰만 비운다
    func unlink() async throws {
        if pair.ended != true { try await relay.leave() }
        await wipe(all: false)
    }
    func flag(_ why: Flag, _ m: Message?) async throws {
        if live { try await relay.flag(why, m.map { Flag.Said(text: $0.text, at: $0.at) }) }
    }
    /// 연결을 끊기 전에 알려 줄 말
    var farewell: String { "이 휴대폰의 대화와 사진, 기억함이 모두 지워지고 되돌릴 수 없어요. \(partner) 휴대폰에 있는 대화는 지워지지 않아요." }
    func erase() async throws {
        try await relay.erase(apple: door?.confirm())
        await door?.leave(); shop?.leave(); await wipe(all: true)
    }
    /// all 이 아니면 로그인과 내 모습은 남긴다
    private func wipe(all: Bool) async {
        edit { p in let old = p; p = Pair(); if !all { p.signed = old.signed; p.me = old.me; p.user = old.user; p.ai = old.ai; p.grown = old.grown; p.phone = old.phone } }
        messages = []; memories = []; hasOlder = false
        try? await Task.sleep(for: .milliseconds(500)) // 대화를 보여 주던 화면이 다 사라진 뒤에 지운다
        func clear<T: PersistentModel>(_: T.Type) { (try? context.fetch(FetchDescriptor<T>()))?.forEach { context.delete($0) } }
        clear(Message.self); clear(Memory.self); clear(Outgoing.self); clear(Print.self)
        try? context.save(); checked = false; reload()
    }
    func phone(_ token: String) {
        edit { $0.phone = token }
        Task { try? await relay.device(token, shows: heard) }
    }

    // MARK: 대화

    var partner: String { pair.nick ?? (pair.you.name.isEmpty ? "상대" : pair.you.name) }
    var dayNumber: Int { pair.start.map { Dates.count(from: $0, to: .now) } ?? 1 }

    @discardableResult func send(text: String) -> Message { add(Message(mine: true, text: text), .text(text)) }
    @discardableResult func send(photo: Data, ratio: Double) -> Message { add(Message(mine: true, photo: photo, ratio: ratio), .photo(ratio)) }

    @discardableResult func send(play: Play) -> Message {
        let m = Message(mine: true, text: play.say); m.game = try? JSONEncoder().encode(play)
        return add(m, .play(play))
    }
    func finish(_ m: Message) { m.played = true; try? context.save() }
    /// 놀이의 결과를 글로
    func result(_ m: Message) -> String? {
        guard let p = m.play else { return nil }
        if p.way == .wheel { return p.items[p.pick] }
        if let stops = p.stops, let first = stops.first {
            let lines = stops.map { "\(Say.clock($0.at)) \($0.name)" }
            return Say.day(first.at) + "\n" + lines.joined(separator: "\n")
        }
        return [(pair.me.name, m.mine), (partner, !m.mine)].map { "\($0): \(p.share(starter: $1).joined(separator: ", "))" }.joined(separator: "\n")
    }

    private func add(_ m: Message, _ body: Envelope.Body) -> Message {
        context.insert(m); room = 90 // 보내면 맨 아래로 내려가니 거슬러 불러온 말은 접는다. 몇만 개를 들고 있으면 느려진다
        queue(m.id, body); commit()
        return m
    }

    func react(_ m: Message, _ emoji: String) {
        m.myEmoji = m.myEmoji == emoji ? nil : emoji
        queue(UUID(), .react(m.id, m.myEmoji)); commit()
    }

    /// 채팅이 보이는 동안 부른다. 새로 본 말이 있으면 읽었다고 알린다
    func see() {
        if shut { return }
        let fresh = messages.filter { !$0.mine && !$0.seen }
        guard !fresh.isEmpty else { return }
        fresh.forEach { $0.seen = true }
        for i in stride(from: 0, to: fresh.count, by: 200) { queue(UUID(), .read(fresh[i..<min(i + 200, fresh.count)].map(\.id))) } // 봉투 하나에 담기는 만큼
        commit()
    }

    func older() { room += 90; reload() }
    /// 오래된 말까지 거슬러 불러온다. 이 기기에 없는 말이면 false
    func reveal(_ id: UUID) -> Bool {
        guard let at = message(id)?.at else { return false }
        let newer = (try? context.fetchCount(FetchDescriptor<Message>(predicate: #Predicate { $0.at >= at }))) ?? 0
        if newer + 20 > room { room = newer + 40; reload() }
        return true
    }

    /// 그 기간에 오간 사진. 글이 없는 말이 사진이다
    func photos(from: Date, to: Date) -> [Message] {
        let all = try? context.fetch(FetchDescriptor<Message>(predicate: #Predicate { $0.text == nil && $0.at >= from && $0.at < to }, sortBy: [SortDescriptor(\.at)]))
        return (all ?? []).filter { !$0.missing && !$0.lost }
    }

    // MARK: 계절 리포트가 읽는 것

    func messages(in term: Term) -> [Message] {
        let from = term.from, to = term.to
        return (try? context.fetch(FetchDescriptor<Message>(predicate: #Predicate { $0.at >= from && $0.at < to }, sortBy: [SortDescriptor(\.at)]))) ?? []
    }
    func count(in term: Term) -> (all: Int, photos: Int) {
        let from = term.from, to = term.to
        let all = try? context.fetchCount(FetchDescriptor<Message>(predicate: #Predicate { $0.at >= from && $0.at < to }))
        return (all ?? 0, photos(from: from, to: to).count)
    }
    /// 직접 올린 사진, 나중에 올린 것부터
    func prints(in term: Term) -> [Print] {
        let from = term.from, to = term.to
        return (try? context.fetch(FetchDescriptor<Print>(predicate: #Predicate { $0.at >= from && $0.at < to }, sortBy: [SortDescriptor(\.added, order: .reverse)]))) ?? []
    }
    func picture(_ id: UUID) -> Data? {
        message(id)?.photo ?? (try? context.fetch(FetchDescriptor<Print>(predicate: #Predicate { $0.id == id })))?.first?.photo
    }
    /// 올린 사진을 맨 앞에 쓴다
    func add(print photo: Data, at: Date) {
        let p = Print(at: at, photo: photo); context.insert(p); try? context.save()
        edit { $0.cover = p.id }
    }
    func drop(print id: UUID) {
        (try? context.fetch(FetchDescriptor<Print>(predicate: #Predicate { $0.id == id })))?.forEach { context.delete($0) }
        try? context.save(); edit { $0.cover = nil }
    }
    /// 처음 이야기한 때
    var began: Date? {
        var first = FetchDescriptor<Message>(sortBy: [SortDescriptor(\.at)]); first.fetchLimit = 1
        return (try? context.fetch(first))?.first?.at
    }

    // MARK: 기억하기

    func memory(of m: Message) -> Memory? { memories.first { $0.from == m.id } }

    /// AI 를 쓸 수 있는데 아직 써도 되는지 묻지 않았다
    var shouldAsk: Bool { relay.thinks && pair.ai == nil }
    var thinks: Bool { relay.thinks }
    /// 만 18세가 되었는지. 아직 묻지 않았으면 nil
    var adult: Bool? { pair.grown.map { $0 <= .now } }
    /// AI 로 보내도 되는지. 동의했고 만 18세 이상이어야 한다
    var sends: Bool { relay.thinks && pair.ai == true && adult == true }
    /// 서버도 나이를 확인한 계정만 받는다. 이 계정이 처음이면 확인했다고 알리고 다시 묻는다
    private func asAdult<T>(_ ask: () async throws -> T) async throws -> T {
        do { return try await ask() } catch RelayError.age { try await relay.grown(); return try await ask() }
    }
    /// 고른 말 하나를 AI 로 정리한다. 꺼 두었거나, 다 썼거나, 연결이 안 되면 nil 이고 그때는 기기 안의 규칙으로 정리한다
    func think(_ m: Message) async -> Remember.Item? {
        guard sends, let text = m.text else { return nil }
        let safe = Mask.apply(text).text, at = m.at
        do {
            let (t, left) = try await asAdult { try await relay.think(String(safe.prefix(1000)), at: at) }
            plus.left = left
            return Remember.item(safe, at: at, thought: t)
        } catch RelayError.usedUp { plus.left = 0 } catch {}
        return nil
    }
    /// 데이트 코스를 누가 정했는지. 휴대폰이 정했으면 그 까닭
    enum By { case ai, off, used, broken }
    /// 순서를 정한다. AI 를 쓸 수 없으면 가까운 순서로 정한다
    func route(_ names: [String], from start: Date) async -> ([Course.Place], By) {
        let points = Course.settle(await atlas?.find(names.map { Mask.apply($0).found.allSatisfy { $0 == "상세 주소" } ? $0 : "" }) ?? [])
        let xs = names.enumerated().map { Course.Place($1, points.indices.contains($0) ? points[$0] : nil) }
        var by = By.off
        if sends {
            do {
                let (legs, left) = try await asAdult { try await relay.route(names.map { Mask.apply($0).text }, Course.gaps(xs), at: start) }
                plus.left = left; by = .broken
                if let done = Course.order(xs, by: legs) { return (done, .ai) }
            } catch RelayError.usedUp { plus.left = 0; by = .used } catch { by = .broken }
        }
        return (Course.near(xs, from: start).map { xs[$0] }, by)
    }
    /// 대화에 있는 코스를 두 사람 달력에 넣는다
    @discardableResult func book(_ m: Message) -> Memory? {
        guard let stops = m.play?.stops, let first = stops.first, memory(of: m) == nil else { return nil }
        let name = Course.title(first.name)
        let x = insert(Memory(mine: true, from: m.id, title: name, when: When(at: first.at, hasTime: true), place: stops.map(\.name).joined(separator: ", "))); x.label = name
        share(x); commit()
        return x
    }
    func count() async {
        guard var p = try? await relay.plus() else { return }
        if p.until == nil, let until = plus.until, until > .now { p = plus } // 막 샀으면 결제 소식이 서버에 닿기 전일 수 있다
        plus = p
    }
    func bought(until: Date) { plus = Plus(left: nil, until: until) }

    /// 메시지 하나를 기억함에 넣는다. 약속이면 상대의 달력에도 들어간다
    @discardableResult func remember(_ m: Message, as thought: Remember.Item? = nil) -> Memory? {
        guard let text = m.text, memory(of: m) == nil else { return nil }
        // 약속은 리포트와 공유 그림에도 이름이 나오므로 가려서 넣는다. 메모는 이 휴대폰을 떠나지 않으므로 적힌 그대로 둔다
        let plain = Remember.item(text, at: m.at), safe = Mask.apply(text)
        var item = thought ?? (plain.kind == .plan ? Remember.item(safe.text, at: m.at) : plain)
        if item.kind != .plan && !safe.found.isEmpty { item.title = plain.title } // AI 는 가린 글을 받아서, 메모 제목에 정작 적어 둘 번호가 빠져 있다
        let x = Memory(mine: true, from: m.id, title: item.title, list: item.list, aboutMe: item.aboutListener != m.mine, when: item.when, place: item.place)
        x.label = item.label
        context.insert(x)
        share(x)
        commit()
        return x
    }
    /// 대화 없이 달력에 바로 적는다
    @discardableResult func plan(_ name: String, when: When, place: String?) -> Memory {
        let x = insert(Memory(mine: true, from: nil, title: name, when: when, place: place)); x.label = name
        share(x); commit()
        return x
    }
    /// 지우고, 되돌리는 방법을 돌려준다
    @discardableResult func forget(_ x: Memory) -> () -> Void {
        let copy = x.copy(), at = later(than: x.changed)
        if x.day != nil { queue(UUID(), .unplan(x.id, at)); bury(x.id, at) }
        context.delete(x); commit()
        return { [self] in
            guard memory(copy.id) == nil else { return }
            copy.changed = later(than: at); context.insert(copy); share(copy); commit()
        }
    }
    /// 약속을 고친다. 상대의 달력도 바뀐다
    func change(_ id: UUID, name: String, when: When, place: String?) {
        guard let x = memory(id), x.day != nil else { return }
        if name != x.name { x.label = name }
        x.day = when.at; x.hasTime = when.hasTime; x.place = place; x.changed = later(than: x.changed)
        share(x); commit()
    }
    private func share(_ x: Memory) {
        guard let when = x.when else { return }
        queue(UUID(), .plan(Plan(id: x.id, title: x.title, when: when, place: x.place, from: x.from, label: x.label, yours: x.mine ? nil : true, changed: x.changed)))
    }
    /// 두 폰의 시계가 달라도, 상대가 고친 것을 보고 다시 고치면 언제나 그보다 나중이 된다
    private func later(than d: Date) -> Date { max(.now, d.addingTimeInterval(0.001)) }
    /// 서버는 7일이 지난 봉투를 버리므로 지운 기록도 한 달이면 충분하다
    private func bury(_ id: UUID, _ at: Date) { edit { $0.gone = ($0.gone ?? [:]).filter { $0.value > .now.addingTimeInterval(-30 * 86400) }; $0.gone?[id] = at } }
    private func insert(_ x: Memory) -> Memory { context.insert(x); return x }

    // MARK: 메모장

    func pad(aboutMe: Bool) -> [Topic] {
        let xs = memories.filter { $0.day == nil && $0.aboutMe == aboutMe }.sorted { $0.rank < $1.rank }
        var names = Remember.lists
        for x in xs { if let l = x.list, !names.contains(l) { names.append(l) } }
        return names.map { n in Topic(name: n, lines: xs.filter { ($0.list ?? Remember.Note.other) == n }.map { .init(id: $0.id, text: $0.title, from: $0.from) }) }.filter { !$0.lines.isEmpty }
    }
    /// 메모지에 보이는 그대로 저장한다. 빈 줄은 버린다
    func write(_ pad: [Topic], aboutMe: Bool) {
        var old = Dictionary(uniqueKeysWithValues: memories.filter { $0.day == nil && $0.aboutMe == aboutMe }.map { ($0.id, $0) }), n = 0.0
        for t in pad {
            let name = t.name.trimmingCharacters(in: .whitespacesAndNewlines)
            for l in t.lines {
                let text = l.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty { continue }
                let x = old.removeValue(forKey: l.id) ?? insert(Memory(id: l.id, mine: true, from: l.from, title: text, aboutMe: aboutMe))
                x.title = text; x.list = name.isEmpty ? Remember.Note.other : name; x.rank = n; n += 1
            }
        }
        old.values.forEach { context.delete($0) }
        try? context.save(); remind()
    }

    // MARK: 우리

    func since(_ day: Date) {
        let at = later(than: pair.startChanged ?? .distantPast)
        edit { $0.start = day; $0.startChanged = at }
        queue(UUID(), .start(day, at)); commit()
    }

    // MARK: 배달

    private func queue(_ id: UUID, _ body: Envelope.Body) {
        context.insert(Outgoing(id: id, body: try! JSONEncoder().encode(body), photo: body.kind == "photo"))
    }
    private func commit() {
        try? context.save(); reload(); quiet = 0
        Task { await sync(); await develop() }
    }
    private func reload() {
        var recent = FetchDescriptor<Message>(sortBy: [SortDescriptor(\.at, order: .reverse)])
        recent.fetchLimit = room + 1
        let found = (try? context.fetch(recent)) ?? []
        hasOlder = found.count > room
        messages = Array(found.prefix(room))
        remind()
    }
    private func remind() { memories = (try? context.fetch(FetchDescriptor<Memory>(sortBy: [SortDescriptor(\.at)]))) ?? []; glance() }
    func message(_ id: UUID?) -> Message? {
        guard let id else { return nil }
        return try? context.fetch(FetchDescriptor<Message>(predicate: #Predicate { $0.id == id })).first
    }

    /// 앱이 보이는 동안 계속 돈다. 종이 이어져 있으면 울릴 때 받고, 끊겨 있으면 물어본다. 조용하면 뜸하게 묻는다(Pace)
    func run(every seconds: Double) async {
        checked = false; quiet = 0
        await withTaskGroup(of: Void.self) { g in
            g.addTask { @MainActor in for await up in self.relay.bell() { if self.tied != up { self.quiet = 0 }; self.tied = up; await self.sync(); Task { await self.develop() } } }
            g.addTask { @MainActor in
                while !Task.isCancelled {
                    let was = self.online
                    await self.sync(); Task { await self.develop() }
                    if self.online && !was { self.quiet = 0 }
                    var turns = 0
                    repeat { try? await Task.sleep(for: .seconds(seconds)); turns += 1 } while !Task.isCancelled && turns < Pace.turns(tied: self.tied, online: self.online, quiet: self.quiet)
                    self.quiet += 1
                }
            }
        }
        tied = false
    }

    /// 밀린 것을 보내고, 온 것을 받는다. 저장한 뒤에만 서버에서 지우므로 중간에 끊겨도 잃어버리지 않는다
    /// 이미 돌고 있으면 한 번 더 돌게 하고 끝날 때까지 기다린다
    func sync() async {
        if let round { again = true; await round.value; return }
        let t = Task { repeat { again = false; await pass() } while again; round = nil }
        round = t; await t.value
    }
    private func pass() async {
        guard pair.signed, pair.ended != true else { return }
        do {
            if !checked || pair.start == nil {
                let day = try await relay.linked(); checked = true; online = true
                guard let day else { if pair.start != nil { edit { $0.ended = true } }; return }
                if pair.start == nil { edit { $0.start = day }; queue(UUID(), .hi) }
            }
            if !editing && !pair.me.name.isEmpty && pair.sent != pair.me { queue(UUID(), .card(pair.me)); try context.save(); edit { $0.sent = $0.me } }
            while let next = try context.fetch(oldest(photo: false)).first {
                try await relay.send(next.id, JSONDecoder().decode(Envelope.Body.self, from: next.body))
                if let m = message(next.id), m.stage < .sent { m.stage = .sent }
                context.delete(next); try context.save()
            }
            let mail = try await relay.pull()
            online = true
            guard !mail.isEmpty else { return }
            quiet = 0
            // 이미 받은 사진이 또 왔다. 보낸 쪽이 답을 못 들어 다시 올린 것이니 서버에서 다시 치운다
            let twice = mail.filter { $0.body.kind == "photo" && message($0.id).map { !$0.missing } == true }.map(\.id)
            try withAnimation(.forus) { mail.forEach(open); try context.save(); reload() }
            let said = mail.filter { ["text", "photo"].contains($0.body.kind) }.compactMap { message($0.id) }
            if !said.isEmpty { try await relay.send(UUID(), .got(said.map(\.id), said.map(\.at))) }
            try await relay.ack(mail.map(\.id))
            for id in twice { try? await relay.drop(id) }
            again = true // 남은 봉투와, 받고 나서 답할 것이 있을 수 있다
        } catch RelayError.signedOut { edit { $0.signed = false } // 다시 로그인하면 이어진다
        } catch RelayError.notLinked { edit { $0.ended = true }
        } catch { online = false }
    }
    private func oldest(photo: Bool) -> FetchDescriptor<Outgoing> {
        var d = FetchDescriptor<Outgoing>(predicate: #Predicate { $0.photo == photo }, sortBy: [SortDescriptor(\.at)]); d.fetchLimit = 1; return d
    }

    /// 밀린 사진을 올리고, 온 사진을 받는다. 받으면 서버에서 바로 치운다
    func develop() async {
        guard !developing, home, pair.ended != true else { return }
        developing = true; defer { developing = false }
        do {
            while let next = try context.fetch(oldest(photo: true)).first {
                let id = next.id
                if let data = message(id)?.photo {
                    let body = try JSONDecoder().decode(Envelope.Body.self, from: next.body)
                    try await relay.put(id, data); try await relay.send(id, body)
                }
                if let m = message(id), m.stage < .sent { m.stage = .sent }
                if let done = try context.fetch(FetchDescriptor<Outgoing>(predicate: #Predicate { $0.id == id })).first { context.delete(done) }
                try context.save()
            }
            for id in try context.fetch(FetchDescriptor<Message>(predicate: #Predicate { $0.missing }, sortBy: [SortDescriptor(\.at)])).map(\.id) {
                var photo: Data?
                do { photo = try await relay.fetch(id) } catch RelayError.notFound {} // 7일이 지나 치워졌다
                guard let m = message(id) else { continue }
                m.photo = photo; m.lost = photo == nil; m.missing = false; try context.save()
                if photo != nil { try? await relay.drop(id) }
            }
        } catch {} // 연결되면 다시 한다
    }

    /// 앱이 뒤로 가도 보내던 것은 마저 보낸다
    func finish() {
        let ticket = Ticket()
        ticket.id = UIApplication.shared.beginBackgroundTask { ticket.end() }
        Task { await sync(); await develop(); ticket.end() }
    }
    @MainActor private final class Ticket {
        var id = UIBackgroundTaskIdentifier.invalid
        func end() { UIApplication.shared.endBackgroundTask(id); id = .invalid }
    }

    private func open(_ e: Envelope) {
        let b = e.body
        switch b.kind {
        case "text" where message(e.id) == nil:
            let m = Message(id: e.id, mine: false, at: e.at, text: b.text ?? "", stage: .got)
            if let p = b.play, p.fine { m.game = try? JSONEncoder().encode(p) }
            context.insert(m)
        case "photo" where message(e.id) == nil:
            let m = Message(id: e.id, mine: false, at: e.at, ratio: min(max(b.ratio ?? 1, 0.3), 4), stage: .got); m.missing = true; context.insert(m)
        case "hi":
            edit { $0.sent = nil }
            if let day = pair.start, let at = pair.startChanged { queue(UUID(), .start(day, at)) }
            memories.filter { ($0.day ?? .distantPast) >= Calendar.current.startOfDay(for: .now) }.forEach(share)
        case "react": message(b.refs?.first)?.yourEmoji = b.emoji
        case "got", "read":
            let stage: Message.Stage = b.kind == "got" ? .got : .read
            for (i, id) in (b.refs ?? []).enumerated() {
                guard let m = message(id), m.mine else { continue }
                if m.stage < stage { m.stage = stage }
                if let t = b.times, t.indices.contains(i) { m.at = t[i] } // 내 시계 대신 상대 휴대폰에 적힌 때로 맞춘다
            }
        case "card": if let c = b.card { edit { $0.you = c } }
        case "plan":
            guard let p = b.plan else { return }
            let old = memory(p.id), at = p.changed ?? e.at
            let known: Date = max(old?.changed ?? .distantPast, pair.gone?[p.id] ?? .distantPast)
            guard at > known else { return }
            let x = old ?? insert(Memory(id: p.id, mine: p.yours ?? false, at: e.at, from: p.from, title: p.title))
            x.day = p.when.at; x.hasTime = p.when.hasTime; x.place = p.place; x.label = p.label; x.changed = at
        case "unplan":
            guard let id = b.refs?.first else { return }
            let at = b.changed ?? e.at
            if let x = memory(id) {
                guard x.day != nil, at > x.changed else { return }
                context.delete(x); try? context.save() // 되돌린 약속이 바로 뒤에 같은 번호로 올 수 있다
            }
            bury(id, at)
        case "start": if let day = b.start, let at = b.changed, at > pair.startChanged ?? .distantPast { edit { $0.start = day; $0.startChanged = at } }
        default: break // 새 버전이 보낸 모르는 봉투
        }
    }
    func memory(_ id: UUID?) -> Memory? {
        guard let id else { return nil }
        return try? context.fetch(FetchDescriptor<Memory>(predicate: #Predicate { $0.id == id })).first
    }
}
