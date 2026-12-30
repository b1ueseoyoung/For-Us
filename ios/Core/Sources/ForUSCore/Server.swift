import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Supabase 에 붙는 우체부. 함수만 부르고 테이블은 직접 건드리지 않는다.
public actor Server: Relay {
    public struct Session: Codable, Equatable, Sendable {
        public var access: String, refresh: String, until: Date, user: UUID
        public init(access: String, refresh: String, until: Date, user: UUID) { self.access = access; self.refresh = refresh; self.until = until; self.user = user }
    }

    private let url: URL, key: String, sandbox: Bool
    private var session: Session?
    private let keep: @Sendable (Session?) -> Void
    private var renewing: Task<Session, Error>?

    /// keep 은 새로 받은 세션을 키체인에 넣을 때 쓴다. sandbox 는 개발용 빌드의 알림인지
    public init(url: URL, key: String, session: Session?, sandbox: Bool = false, keep: @escaping @Sendable (Session?) -> Void = { _ in }) {
        self.url = url; self.key = key; self.session = session; self.sandbox = sandbox; self.keep = keep
    }
    /// 로그인했거나(세션) 로그아웃했다(nil)
    public func enter(_ s: Session?) { session = s; renewing = nil; keep(s) }
    /// 로그아웃. 서버에 닿지 못해도 이 폰에서는 나간다
    public func leaveSession() async {
        if let s = session { let _: Nothing? = try? await Self.post(url.appending(path: "auth/v1/logout").appending(queryItems: [URLQueryItem(name: "scope", value: "local")]), key: key, bearer: s.access, [String: String]()) }
        enter(nil)
    }

    // MARK: 잇기와 배달

    public func invite() async throws -> String {
        let code: String? = try await call("invite")
        guard let code else { throw RelayError.alreadyLinked }
        return code
    }
    public func accept(_ code: String) async throws {
        let answer: String = try await call("accept", ["code": code])
        if answer != "ok" { throw RelayError(rawValue: answer) ?? .broken }
    }
    public func linked() async throws -> Date? { Self.date(try await call("linked")) }
    public func send(_ id: UUID, _ body: Envelope.Body) async throws {
        struct Args: Encodable { var id: UUID, body: Envelope.Body }
        let answer: String = try await call("send", Args(id: id, body: body))
        if answer != "ok" { throw RelayError(rawValue: answer) ?? .broken }
    }
    public func pull() async throws -> [Envelope] { try await call("pull") }
    public func ack(_ ids: [UUID]) async throws { let _: Int = try await call("ack", ["ids": ids]) }
    public func leave() async throws { let _: Nothing = try await call("leave") }
    public func flag(_ why: Flag, _ said: Flag.Said?) async throws {
        struct Args: Encodable { var why: String, kind: String?, said: String?, said_ms: Int64? }
        let answer: String = try await call("flag", Args(why: why.rawValue, kind: said.map { $0.text == nil ? "photo" : "text" }, said: said?.text, said_ms: said.map { Int64($0.at.timeIntervalSince1970 * 1000) }))
        if answer != "ok" { throw RelayError(rawValue: answer) ?? .broken }
    }
    public func device(_ token: String, shows: Bool?) async throws {
        struct Args: Encodable { var token: String, sandbox: Bool?, shows: Bool? }
        let _: Nothing = try await call(shows == nil ? "undevice" : "device", Args(token: token, sandbox: shows == nil ? nil : sandbox, shows: shows))
    }
    public func plus() async throws -> Plus {
        let left: Int? = try await call("quota"), until: Double? = try await call("pro")
        return Plus(left: left, until: Self.date(until))
    }
    private static func date(_ ms: Double?) -> Date? { ms.map { Date(timeIntervalSince1970: $0 / 1000) } }

    // MARK: 함수

    public nonisolated var thinks: Bool { true }
    public func grown() async throws { let _: Nothing = try await call("grown") }
    public func think(_ text: String, at: Date) async throws -> (Thought, left: Int?) {
        struct Answer: Decodable { var item: Thought, left: Int? }
        let a: Answer = try await function("remember", ["text": text, "at": Self.spoken(at)])
        return (a.item, a.left)
    }
    public func route(_ places: [String], _ gaps: [[Int]], at: Date) async throws -> ([Course.Leg], left: Int?) {
        struct Ask: Encodable { var places: [String], gaps: [[Int]], at: String }
        struct Answer: Decodable { var stops: [Course.Leg], left: Int? }
        let a: Answer = try await function("course", Ask(places: places, gaps: gaps, at: Self.spoken(at)))
        return (a.stops, a.left)
    }
    private static func spoken(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "ko_KR"); f.dateFormat = "yyyy-MM-dd EEEE HH:mm"; return f.string(from: d)
    }
    public func erase(apple: String?) async throws {
        let _: Nothing = try await function("erase", ["apple": apple])
        enter(nil)
    }
    public nonisolated func link(_ code: String) -> URL? { url.appending(path: "functions/v1/join").appending(queryItems: [URLQueryItem(name: "c", value: code)]) }

    public func put(_ id: UUID, _ photo: Data) async throws {
        var r = URLRequest(url: try await place("put", id, photo.count), timeoutInterval: 60); r.httpMethod = "PUT"
        _ = try await Self.load(r, photo)
    }
    public func fetch(_ id: UUID) async throws -> Data { try await Self.load(URLRequest(url: try await place("get", id), timeoutInterval: 60)) }
    public func drop(_ id: UUID) async throws {
        var r = URLRequest(url: try await place("drop", id), timeoutInterval: 15); r.httpMethod = "DELETE"
        _ = try await Self.load(r)
    }
    private func place(_ what: String, _ id: UUID, _ size: Int? = nil) async throws -> URL {
        struct Args: Encodable { var `do`: String, id: UUID, size: Int? }
        let a: [String: URL] = try await function("photo", Args(do: what, id: id, size: size))
        guard let url = a["url"] else { throw RelayError.broken }
        return url
    }

    // MARK: 종

    public nonisolated func bell() -> AsyncStream<Bool> {
        AsyncStream { out in
            let t = Task {
                var wait = 1.0
                while !Task.isCancelled {
                    let from = Date.now
                    try? await listen { out.yield(true) }
                    if Task.isCancelled { break }
                    out.yield(false)
                    wait = Date.now.timeIntervalSince(from) > 30 ? 1 : min(wait * 2, 30) // 오래 이어져 있었으면 바로 다시 건다
                    try? await Task.sleep(for: .seconds(wait))
                }
                out.finish()
            }
            out.onTermination = { _ in t.cancel() }
        }
    }
    /// 끊길 때까지 듣는다
    private func listen(_ ring: @Sendable () -> Void) async throws {
        let me = try await current(), topic = "realtime:mail:\(me.user.uuidString.lowercased())"
        var to = URLComponents(url: url.appending(path: "realtime/v1/websocket"), resolvingAgainstBaseURL: false)!
        to.scheme = to.scheme == "http" ? "ws" : "wss"
        to.queryItems = [URLQueryItem(name: "apikey", value: key), URLQueryItem(name: "vsn", value: "1.0.0")]
        let socket = URLSession.shared.webSocketTask(with: to.url!)
        socket.resume()
        let beat = Task { while true { try await Task.sleep(for: .seconds(25)); try await socket.send(.string(Bell.beat)) } }
        defer { beat.cancel(); socket.cancel(with: .goingAway, reason: nil) }
        try await withTaskCancellationHandler {
            try await socket.send(.string(Bell.join(topic, me.access)))
            while true {
                guard case .string(let s) = try await socket.receive() else { continue }
                switch Bell.read(s, topic) {
                case .rang: ring()
                case .shut: throw RelayError.offline
                case .other: break
                }
            }
        } onCancel: { socket.cancel(with: .goingAway, reason: nil) }
    }

    // MARK: 부르기

    private struct Nothing: Decodable { init(from d: Decoder) throws {} }

    private func call<T: Decodable>(_ name: String) async throws -> T { try await call(name, [String: String]()) }
    private func call<T: Decodable>(_ name: String, _ args: some Encodable) async throws -> T { try await ask("rest/v1/rpc/\(name)", args) }
    private func function<T: Decodable>(_ name: String, _ args: some Encodable) async throws -> T { try await ask("functions/v1/\(name)", args) }
    private func ask<T: Decodable>(_ path: String, _ args: some Encodable) async throws -> T {
        try await Self.post(url.appending(path: path), key: key, bearer: try await current().access, args)
    }
    /// 쓸 수 있는 세션. 곧 끝나면 새로 받는다. 여럿이 함께 물어도 한 번만 받는다
    private func current() async throws -> Session {
        guard let s = session else { throw RelayError.signedOut }
        if s.until.timeIntervalSinceNow > 60 { return s }
        if let renewing { return try await renewing.value }
        let t = Task { [url, key] in try await Self.token(url: url, key: key, grant: "refresh_token", ["refresh_token": s.refresh]) }
        renewing = t
        do {
            let new = try await t.value
            if session == s { session = new; renewing = nil; keep(new) }
            return new
        } catch {
            if renewing == t { renewing = nil }
            throw error
        }
    }

    /// 로그인 토큰을 세션으로 바꾼다. grant 는 "id_token"(Apple), "pkce"(카카오, Google), "refresh_token"
    public static func token(url: URL, key: String, grant: String, _ args: [String: String]) async throws -> Session {
        struct Answer: Decodable { struct User: Decodable { var id: UUID }; var access_token: String, refresh_token: String, expires_in: Double, user: User }
        let to = url.appending(path: "auth/v1/token").appending(queryItems: [URLQueryItem(name: "grant_type", value: grant)])
        do {
            let a: Answer = try await post(to, key: key, bearer: nil, args)
            return Session(access: a.access_token, refresh: a.refresh_token, until: Date(timeIntervalSinceNow: a.expires_in), user: a.user.id)
        } catch RelayError.broken { throw RelayError.signedOut } // 표가 틀렸거나 이미 쓴 것이다. 다시 로그인해야 한다
    }

    /// 서버에 켜 둔 로그인. "kakao", "google" 처럼 적혀 있다
    public static func ways(url: URL, key: String) async throws -> Set<String> {
        struct Answer: Decodable { var external: [String: Bool] }
        var r = URLRequest(url: url.appending(path: "auth/v1/settings"), timeoutInterval: 15)
        r.setValue(key, forHTTPHeaderField: "apikey")
        guard let a = try? JSONDecoder().decode(Answer.self, from: await load(r)) else { throw RelayError.offline }
        return Set(a.external.filter(\.value).keys)
    }

    static func post<T: Decodable>(_ url: URL, key: String, bearer: String?, _ args: some Encodable) async throws -> T {
        var r = URLRequest(url: url, timeoutInterval: 15)
        r.httpMethod = "POST"
        r.httpBody = try JSONEncoder().encode(args)
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue(key, forHTTPHeaderField: "apikey")
        if let bearer { r.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization") }
        let data = try await load(r)
        return try JSONDecoder().decode(T.self, from: data.isEmpty ? Data("null".utf8) : data)
    }
    /// 함수가 돌려주는 {"error": "…"} 가 아는 이름이면 그대로 던진다
    private static func load(_ r: URLRequest, _ body: Data? = nil) async throws -> Data {
        struct Fault: Decodable { var error: String }
        let data: Data, response: URLResponse
        do {
            if let body { (data, response) = try await URLSession.shared.upload(for: r, from: body) } else { (data, response) = try await URLSession.shared.data(for: r) }
        } catch { throw RelayError.offline }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if 200..<300 ~= code { return data }
        if let f = try? JSONDecoder().decode(Fault.self, from: data), let known = RelayError(rawValue: f.error) { throw known }
        switch code {
        case 401: throw RelayError.signedOut
        case 404: throw RelayError.notFound
        case 408, 429, 500...: throw RelayError.offline // 잠시 뒤 다시 보낸다
        default: throw RelayError.broken
        }
    }
}

/// Supabase Realtime(Phoenix 1.0.0)의 말
enum Bell {
    enum Heard { case rang, shut, other }
    static let beat = #"{"topic":"phoenix","event":"heartbeat","payload":{},"ref":"0"}"#

    static func join(_ topic: String, _ token: String) -> String {
        let m: [String: Any] = ["topic": topic, "event": "phx_join", "ref": "1", "join_ref": "1",
                                "payload": ["config": ["private": true, "broadcast": ["ack": false, "self": false], "presence": ["enabled": false]], "access_token": token]]
        return String(decoding: try! JSONSerialization.data(withJSONObject: m), as: UTF8.self)
    }
    static func read(_ s: String, _ topic: String) -> Heard {
        guard let m = try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any], m["topic"] as? String == topic else { return .other }
        switch m["event"] as? String {
        case "broadcast": return .rang
        // 들어갔다는 답. 그사이에 온 것이 있을 수 있으니 한 번 울린 것으로 친다
        case "phx_reply": return (m["payload"] as? [String: Any])?["status"] as? String == "ok" ? .rang : .shut
        case "phx_close", "phx_error": return .shut
        default: return .other
        }
    }
}
