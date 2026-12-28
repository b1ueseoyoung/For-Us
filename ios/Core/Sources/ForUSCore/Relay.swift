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
        /// 지우거나 고친 때. 둘이 동시에 고치면 나중 것이 남는다
        public var changed: Date?

        public static func text(_ s: String) -> Body { Body(kind: "text", text: s) }
        /// 반응. emoji 가 없으면 지운다
        public static func react(_ id: UUID, _ emoji: String?) -> Body { Body(kind: "react", refs: [id], emoji: emoji) }
        public static func got(_ ids: [UUID]) -> Body { Body(kind: "got", refs: ids) }
        public static func read(_ ids: [UUID]) -> Body { Body(kind: "read", refs: ids) }
        public static func card(_ c: Card) -> Body { Body(kind: "card", card: c) }
        public static func plan(_ p: Plan) -> Body { Body(kind: "plan", plan: p) }
        public static func unplan(_ id: UUID, _ changed: Date) -> Body { Body(kind: "unplan", refs: [id], changed: changed) }
        /// 사귄 날을 고쳤다
        public static func start(_ day: Date, _ changed: Date) -> Body { Body(kind: "start", start: day, changed: changed) }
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
    case signedOut, offline, broken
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
}
