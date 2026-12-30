import Foundation

/// 서버를 거쳐 가는 것은 모두 이 봉투 하나로 오간다. 서버는 body 를 읽지 않고 배달만 한다.
public struct Envelope: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var at: Date
    public var body: Body
    public init(id: UUID, at: Date, body: Body) { self.id = id; self.at = at; self.body = body }

    enum CodingKeys: CodingKey { case id, at, body }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        at = Date(timeIntervalSince1970: try c.decode(Double.self, forKey: .at) / 1000) // 안드로이드와 같이 쓰도록 밀리초
        body = try c.decode(Body.self, forKey: .body)
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode((at.timeIntervalSince1970 * 1000).rounded(), forKey: .at)
        try c.encode(body, forKey: .body)
    }

    /// kind 는 문자열로 둔다. 새 버전이 보낸 모르는 봉투는 건너뛴다.
    public struct Body: Codable, Equatable, Sendable {
        public var kind: String
        public var text: String?
        public var refs: [UUID]?
        public var emoji: String?
        public var card: Card?
        public var plan: Plan?
        public var start: Date?
        /// 사진의 가로÷세로. 사진은 봉투 번호와 같은 이름으로 따로 맡긴다
        public var ratio: Double?
        /// 지우거나 고친 때. 둘이 동시에 고치면 나중 것이 남는다
        public var changed: Date?
        /// 글과 함께 가는 놀이. 이것을 모르는 버전에는 글만 보인다
        public var play: Play?
        /// refs 의 말마다 상대 휴대폰에 적힌 때. 두 휴대폰의 대화가 같은 순서로 놓인다
        public var times: [Date]?

        public static func play(_ p: Play) -> Body { Body(kind: "text", text: p.say, play: p) }
        public static func text(_ s: String) -> Body { Body(kind: "text", text: s) }
        public static func photo(_ ratio: Double) -> Body { Body(kind: "photo", ratio: ratio) }
        /// 새 휴대폰에서 다시 들어왔다. 받은 쪽이 이름, 사귄 날, 약속을 다시 보내 준다
        public static let hi = Body(kind: "hi")
        /// 반응. emoji 가 없으면 지운다
        public static func react(_ id: UUID, _ emoji: String?) -> Body { Body(kind: "react", refs: [id], emoji: emoji) }
        public static func got(_ ids: [UUID], _ times: [Date]) -> Body { Body(kind: "got", refs: ids, times: times) }
        public static func read(_ ids: [UUID]) -> Body { Body(kind: "read", refs: ids) }
        public static func card(_ c: Card) -> Body { Body(kind: "card", card: c) }
        public static func plan(_ p: Plan) -> Body { Body(kind: "plan", plan: p) }
        public static func unplan(_ id: UUID, _ changed: Date) -> Body { Body(kind: "unplan", refs: [id], changed: changed) }
        /// 사귄 날을 고쳤다
        public static func start(_ day: Date, _ changed: Date) -> Body { Body(kind: "start", start: day, changed: changed) }
    }
}

/// 얼마 만에 서버에 다시 물어볼지. 종이 끊겨 있을 때 쉬지 않고 물으면 배터리와 데이터를 쓴다
public enum Pace {
    /// 몇 박자 쉬는지. quiet 는 새것 없이 물어본 횟수. 한 박자가 2초면 처음 30초는 2초마다, 그 뒤로는 4초, 8초, 16초로 늘어난다
    public static func turns(tied: Bool, online: Bool, quiet: Int) -> Int {
        if tied { return 12 } // 종이 이어져 있으면 울릴 때 받는다. 놓쳤을 때만 이걸로 받는다
        return online ? 1 << min(max(quiet - 14, 0), 3) : 1 << min(quiet, 2)
    }
}

/// 상대에게 보이는 내 모습
public struct Card: Codable, Equatable, Sendable {
    public var name: String, tint: Tint, line: String
    public var birth: Date?
    public init(name: String = "", tint: Tint, line: String = "", birth: Date? = nil) {
        self.name = name; self.tint = tint; self.line = line; self.birth = birth
    }
}

/// 두 사람이 함께 보는 약속
public struct Plan: Codable, Equatable, Sendable {
    public var id: UUID, title: String, when: When
    public var place: String?
    /// 이 약속이 나온 메시지
    public var from: UUID?
    /// 직접 고쳐 적은 이름. 없으면 title 에서 뽑아 쓴다
    public var label: String?
    /// 받는 사람이 처음 넣은 약속인지. 지웠다가 되돌릴 때 필요하다
    public var yours: Bool?
    /// 넣거나 마지막으로 고친 때
    public var changed: Date?
    public init(id: UUID, title: String, when: When, place: String?, from: UUID?, label: String? = nil, yours: Bool? = nil, changed: Date? = nil) {
        self.id = id; self.title = title; self.when = when; self.place = place; self.from = from; self.label = label; self.yours = yours; self.changed = changed
    }
}

public enum RelayError: String, Error, Equatable, Sendable {
    /// 없는 코드이거나 기한이 지났다
    case notFound = "not_found"
    case own, tooMany = "too_many", alreadyLinked = "already_linked", notLinked = "not_linked"
    /// 이번 달 AI 를 다 썼다
    case usedUp = "used_up"
    /// 만 18세 이상이라고 확인하지 않은 계정이다
    case age
    case signedOut, offline, broken
}

/// 신고하는 이유. 서버에는 이 이름으로 적힌다
public enum Flag: String, CaseIterable, Sendable {
    case threat, sexual, scam, other
    /// 신고할 때 고른 말. 사진이면 글이 없다
    public struct Said: Equatable, Sendable {
        public var text: String?, at: Date
        public init(text: String?, at: Date) { self.text = text; self.at = at }
    }
}

/// AI 가 정리한 것
public struct Thought: Codable, Equatable, Sendable {
    public var kind: String, list: String, title: String, about: String
    public var date: String?, time: String?, place: String?
    public init(kind: String, list: String, title: String, about: String, date: String? = nil, time: String? = nil, place: String? = nil) {
        self.kind = kind; self.list = list; self.title = title; self.about = about; self.date = date; self.time = time; self.place = place
    }
}
/// 이번 달에 남은 AI 횟수(구독 중이면 nil)와 구독이 끝나는 때
public struct Plus: Codable, Equatable, Sendable {
    public var left: Int?, until: Date?
    public init(left: Int?, until: Date?) { self.left = left; self.until = until }
}

/// 두 기기 사이의 우체부. 진짜 서버, 미리보기용 가짜, 테스트용이 이 모양을 따른다.
public protocol Relay: Sendable {
    func invite() async throws -> String
    func accept(_ code: String) async throws
    /// 연결된 날. 아직이면 nil
    func linked() async throws -> Date?
    func send(_ id: UUID, _ body: Envelope.Body) async throws
    func pull() async throws -> [Envelope]
    /// 받은 것을 기기에 저장했다고 알린다. 서버는 그 봉투를 바로 지운다.
    func ack(_ ids: [UUID]) async throws

    /// 새것이 왔다는 종. true 면 이어져 있거나 방금 울렸고, false 면 끊겨서 다시 거는 중이다
    func bell() -> AsyncStream<Bool>
    /// 사진을 맡기고, 찾고, 치운다. 이미 치웠으면 notFound
    func put(_ id: UUID, _ photo: Data) async throws
    func fetch(_ id: UUID) async throws -> Data
    func drop(_ id: UUID) async throws
    /// AI 를 쓸 수 있는 우체부인지
    var thinks: Bool { get }
    /// 만 18세 이상이라고 휴대폰에서 확인했다. 생일은 보내지 않는다
    func grown() async throws
    func think(_ text: String, at: Date) async throws -> (Thought, left: Int?)
    /// 데이트 코스의 순서를 묻는다. gaps 는 장소 사이의 이동 시간이고 위치는 보내지 않는다
    func route(_ places: [String], _ gaps: [[Int]], at: Date) async throws -> ([Course.Leg], left: Int?)
    func plus() async throws -> Plus
    /// 알림을 받을 휴대폰. shows 는 알림에 내용을 보일지이고, nil 이면 더 받지 않는다
    func device(_ token: String, shows: Bool?) async throws
    /// 누르면 코드가 채워진 채로 앱이 열리는 주소
    func link(_ code: String) -> URL?
    /// 연결 끊기, 계정 지우기. apple 은 Apple 로 가입한 사람이 지우기 직전에 다시 확인하며 받은 코드
    func leave() async throws
    /// 상대를 신고한다. 고른 말이 없으면 이유만 보낸다
    func flag(_ why: Flag, _ said: Flag.Said?) async throws
    func erase(apple: String?) async throws
}
public extension Relay {
    func bell() -> AsyncStream<Bool> { AsyncStream { $0.finish() } }
    func put(_ id: UUID, _ photo: Data) async throws {}
    func fetch(_ id: UUID) async throws -> Data { throw RelayError.notFound }
    func drop(_ id: UUID) async throws {}
    var thinks: Bool { false }
    func grown() async throws {}
    func think(_ text: String, at: Date) async throws -> (Thought, left: Int?) { throw RelayError.offline }
    func route(_ places: [String], _ gaps: [[Int]], at: Date) async throws -> ([Course.Leg], left: Int?) { throw RelayError.offline }
    func plus() async throws -> Plus { Plus(left: nil, until: nil) }
    func device(_ token: String, shows: Bool?) async throws {}
    func link(_ code: String) -> URL? { nil }
    func leave() async throws {}
    func flag(_ why: Flag, _ said: Flag.Said?) async throws {}
    func erase(apple: String?) async throws {}
}
