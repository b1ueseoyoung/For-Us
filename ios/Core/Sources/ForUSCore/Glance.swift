import Foundation

/// 위젯과 알림이 보는 요약. 앱이 두 프로그램과 함께 쓰는 자리에 적어 둔다
public struct Glance: Codable, Equatable, Sendable {
    public static let group = "group.com.b1ueseoyoung.forus"

    public struct Said: Codable, Equatable, Sendable {
        public var text: String, at: Date
        public init(text: String, at: Date) { self.text = text; self.at = at }
    }
    public struct Coming: Codable, Equatable, Sendable {
        public var name: String, when: When
        public init(name: String, when: When) { self.name = name; self.when = when }
    }

    public var partner: String, me: Tint, you: Tint, start: Date
    /// 상대의 마지막 말
    public var last: Said?
    /// 앞으로의 약속, 가까운 것부터
    public var plans: [Coming]
    public init(partner: String, me: Tint, you: Tint, start: Date, last: Said? = nil, plans: [Coming] = []) {
        self.partner = partner; self.me = me; self.you = you; self.start = start; self.last = last; self.plans = plans
    }

    public func days(_ now: Date, calendar cal: Calendar = .current) -> Int { Dates.count(from: start, to: now, calendar: cal) }
    /// 다음 약속. 시간이 있으면 한 시간이 지날 때까지, 없으면 그날 내내 보인다
    public func next(_ now: Date, calendar cal: Calendar = .current) -> Coming? { plans.first { Self.end($0, cal) > now } }
    private static func end(_ p: Coming, _ cal: Calendar) -> Date {
        p.when.hasTime ? p.when.at.addingTimeInterval(3600) : cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: p.when.at))!
    }
    /// 앱이 켜지지 않아도 위젯이 바뀌어야 하는 때: 지금, 다가오는 자정들, 약속이 끝나는 때
    public func moments(_ now: Date, calendar cal: Calendar = .current) -> [Date] {
        let nights = (1...7).map { cal.date(byAdding: .day, value: $0, to: cal.startOfDay(for: now))! }
        let ends = plans.map { Self.end($0, cal) }.filter { $0 > now && $0 < nights.last! }
        return [now] + Set(nights + ends).sorted()
    }

    /// 알림으로 온 말을 적는다. 약속은 앱이 열릴 때 바뀐다
    public mutating func hear(kind: String, text: String, at: Date) {
        if kind == "text" || kind == "photo" { last = Said(text: kind == "photo" ? "사진을 보냈어요" : text, at: at) }
    }

    // MARK: 읽고 쓰기

    private static var file: URL? {
        #if os(Linux)
        return nil
        #else
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appending(path: "glance.json")
        #endif
    }
    public static func load() -> Glance? { file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Glance.self, from: $0) } }
    /// 휴대폰이 잠겨 있어도 알림과 위젯이 읽을 수 있어야 한다. nil 이면 지운다
    @discardableResult public static func save(_ g: Glance?) -> Bool {
        guard let file else { return false }
        guard let g else { try? FileManager.default.removeItem(at: file); return true }
        do {
            var how: Data.WritingOptions = .atomic
            #if os(iOS)
            how.insert(.completeFileProtectionUntilFirstUserAuthentication)
            #endif
            try JSONEncoder().encode(g).write(to: file, options: how); return true
        } catch { return false }
    }
}
