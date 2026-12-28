import ForUSCore
import SwiftData
import SwiftUI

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
    init(id: UUID, body: Data) { self.id = id; at = .now; self.body = body }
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
    }

    private(set) var pair: Pair
    /// 최근 것이 앞에 온다
    private(set) var messages: [Message] = []
    private(set) var hasOlder = false
    private(set) var memories: [Memory] = []
    private(set) var online = true

    /// context 는 container 를 붙잡지 않는다. 함께 들고 있지 않으면 저장할 때 앱이 꺼진다
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let relay: any Relay
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var room = 90
    @ObservationIgnored private var round: Task<Void, Never>?
    @ObservationIgnored private var again = false
    /// 프로필을 고치는 동안에는 쓰다 만 이름을 보내지 않는다
    @ObservationIgnored var editing = false

    static let models: [any PersistentModel.Type] = [Message.self, Memory.self, Outgoing.self, Print.self]

    /// defaults 가 없으면 프로필을 저장하지 않는다(미리보기, 테스트)
    init(relay: any Relay, container: ModelContainer, defaults: UserDefaults? = nil) {
        self.relay = relay; self.defaults = defaults; self.container = container
        context = container.mainContext
        context.autosaveEnabled = false
        pair = defaults?.data(forKey: "pair").flatMap { try? JSONDecoder().decode(Pair.self, from: $0) } ?? Pair()
        reload()
    }

    func edit(_ change: (inout Pair) -> Void) {
        change(&pair)
        defaults?.set(try? JSONEncoder().encode(pair), forKey: "pair")
    }

    // MARK: 가입과 연결

    func introduce(name: String, tint: Tint) {
        edit { $0.me.name = name; $0.me.tint = tint; if $0.you.name.isEmpty && $0.you.tint == tint { $0.you.tint = tint == .lilac ? .apricot : .lilac } }
    }
    func invite() async throws -> String { try await relay.invite() }
    func accept(_ code: String) async throws { try await relay.accept(code); await sync() }

    // MARK: 대화

    var partner: String { pair.nick ?? (pair.you.name.isEmpty ? "상대" : pair.you.name) }
    var dayNumber: Int { pair.start.map { Dates.count(from: $0, to: .now) } ?? 1 }

    @discardableResult func send(text: String) -> Message { add(Message(mine: true, text: text), .text(text)) }
    /// 사진은 아직 기기 안에만 남는다. 사진 서버가 생기면 봉투에 주소를 넣어 보낸다
    @discardableResult func send(photo: Data, ratio: Double) -> Message { add(Message(mine: true, photo: photo, ratio: ratio, stage: .sent), nil) }

    private func add(_ m: Message, _ body: Envelope.Body?) -> Message {
        context.insert(m)
        if let body { queue(m.id, body) }
        commit()
        return m
    }

    func react(_ m: Message, _ emoji: String) {
        m.myEmoji = m.myEmoji == emoji ? nil : emoji
        queue(UUID(), .react(m.id, m.myEmoji)); commit()
    }

    /// 채팅이 보이는 동안 부른다. 새로 본 말이 있으면 읽었다고 알린다
    func see() {
        let fresh = messages.filter { !$0.mine && !$0.seen }
        guard !fresh.isEmpty else { return }
        fresh.forEach { $0.seen = true }
        queue(UUID(), .read(fresh.map(\.id))); commit()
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
        (try? context.fetch(FetchDescriptor<Message>(predicate: #Predicate { $0.text == nil && $0.at >= from && $0.at < to }, sortBy: [SortDescriptor(\.at)]))) ?? []
    }

    // MARK: 계절 리포트가 읽는 것

    func messages(in term: Term) -> [Message] {
        let from = term.from, to = term.to
        return (try? context.fetch(FetchDescriptor<Message>(predicate: #Predicate { $0.at >= from && $0.at < to }, sortBy: [SortDescriptor(\.at)]))) ?? []
    }
    func count(in term: Term) -> (all: Int, photos: Int) {
        let from = term.from, to = term.to
        let all = try? context.fetchCount(FetchDescriptor<Message>(predicate: #Predicate { $0.at >= from && $0.at < to }))
        let photos = try? context.fetchCount(FetchDescriptor<Message>(predicate: #Predicate { $0.text == nil && $0.at >= from && $0.at < to }))
        return (all ?? 0, photos ?? 0)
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

    /// 메시지 하나를 기억함에 넣는다. 약속이면 상대의 달력에도 들어간다
    @discardableResult func remember(_ m: Message) -> Memory? {
        guard let text = m.text, memory(of: m) == nil else { return nil }
        let item = Remember.item(Mask.apply(text).text, at: m.at)
        let x = Memory(mine: true, from: m.id, title: item.title, list: item.list, aboutMe: item.aboutListener != m.mine, when: item.when, place: item.place)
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
        context.insert(Outgoing(id: id, body: try! JSONEncoder().encode(body)))
    }
    private func commit() {
        try? context.save(); reload()
        Task { await sync() }
    }
    private func reload() {
        var recent = FetchDescriptor<Message>(sortBy: [SortDescriptor(\.at, order: .reverse)])
        recent.fetchLimit = room + 1
        let found = (try? context.fetch(recent)) ?? []
        hasOlder = found.count > room
        messages = Array(found.prefix(room))
        remind()
    }
    private func remind() { memories = (try? context.fetch(FetchDescriptor<Memory>(sortBy: [SortDescriptor(\.at)]))) ?? [] }
    func message(_ id: UUID?) -> Message? {
        guard let id else { return nil }
        return try? context.fetch(FetchDescriptor<Message>(predicate: #Predicate { $0.id == id })).first
    }

    /// 앱이 보이는 동안 계속 돈다
    func run(every seconds: Double) async {
        while !Task.isCancelled { await sync(); try? await Task.sleep(for: .seconds(seconds)) }
    }

    /// 밀린 것을 보내고, 온 것을 받는다. 저장한 뒤에만 서버에서 지우므로 중간에 끊겨도 잃어버리지 않는다
    /// 이미 돌고 있으면 한 번 더 돌게 하고 끝날 때까지 기다린다
    func sync() async {
        if let round { again = true; await round.value; return }
        let t = Task { repeat { again = false; await pass() } while again; round = nil }
        round = t; await t.value
    }
    private func pass() async {
        guard pair.signed else { return }
        do {
            if pair.start == nil {
                guard let day = try await relay.linked() else { online = true; return }
                edit { $0.start = day }
            }
            if !editing && pair.sent != pair.me { queue(UUID(), .card(pair.me)); try context.save(); edit { $0.sent = $0.me } }
            while let next = try context.fetch(oldestOutgoing).first {
                try await relay.send(next.id, JSONDecoder().decode(Envelope.Body.self, from: next.body))
                if let m = message(next.id), m.stage < .sent { m.stage = .sent }
                context.delete(next); try context.save()
            }
            let mail = try await relay.pull()
            online = true
            guard !mail.isEmpty else { return }
            withAnimation(.forus) { mail.forEach(open); reload() }
            try context.save()
            let said = mail.filter { $0.body.kind == "text" }.map(\.id)
            if !said.isEmpty { try await relay.send(UUID(), .got(said)) }
            try await relay.ack(mail.map(\.id))
        } catch { online = false }
    }
    private var oldestOutgoing: FetchDescriptor<Outgoing> {
        var d = FetchDescriptor<Outgoing>(sortBy: [SortDescriptor(\.at)]); d.fetchLimit = 1; return d
    }

    private func open(_ e: Envelope) {
        let b = e.body
        switch b.kind {
        case "text" where message(e.id) == nil: context.insert(Message(id: e.id, mine: false, at: e.at, text: b.text ?? "", stage: .got))
        case "react": message(b.refs?.first)?.yourEmoji = b.emoji
        case "got", "read":
            let stage: Message.Stage = b.kind == "got" ? .got : .read
            for id in b.refs ?? [] { if let m = message(id), m.mine, m.stage < stage { m.stage = stage } }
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
