import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Supabase 에 붙는 우체부. 함수(RPC)만 부르고 테이블은 직접 건드리지 않는다.
public actor Server: Relay {
    public struct Session: Codable, Equatable, Sendable {
        public var access: String, refresh: String, until: Date
        public init(access: String, refresh: String, until: Date) { self.access = access; self.refresh = refresh; self.until = until }
    }

    private let url: URL, key: String
    private var session: Session
    private let keep: @Sendable (Session) -> Void

    /// keep 은 새로 받은 세션을 키체인에 넣을 때 쓴다
    public init(url: URL, key: String, session: Session, keep: @escaping @Sendable (Session) -> Void = { _ in }) {
        self.url = url; self.key = key; self.session = session; self.keep = keep
    }

    public func invite() async throws -> String {
        let code: String? = try await call("invite")
        guard let code else { throw RelayError.alreadyLinked }
        return code
    }
    public func accept(_ code: String) async throws {
        let answer: String = try await call("accept", ["code": code])
        if answer != "ok" { throw RelayError(rawValue: answer) ?? .broken }
    }
    public func linked() async throws -> Date? {
        let ms: Double? = try await call("linked")
        return ms.map { Date(timeIntervalSince1970: $0 / 1000) }
    }
    public func send(_ id: UUID, _ body: Envelope.Body) async throws {
        struct Args: Encodable { var id: UUID, body: Envelope.Body }
        let answer: String = try await call("send", Args(id: id, body: body))
        if answer != "ok" { throw RelayError(rawValue: answer) ?? .broken }
    }
    public func pull() async throws -> [Envelope] { try await call("pull") }
    public func ack(_ ids: [UUID]) async throws {
        let _: Int = try await call("ack", ["ids": ids])
    }

    private func call<T: Decodable>(_ name: String) async throws -> T { try await call(name, [String: String]()) }
    private func call<T: Decodable>(_ name: String, _ args: some Encodable) async throws -> T {
        if session.until.timeIntervalSinceNow < 60 { try await renew() }
        return try await Self.post(url.appending(path: "rest/v1/rpc/\(name)"), key: key, bearer: session.access, args)
    }
    private func renew() async throws {
        session = try await Self.token(url: url, key: key, grant: "refresh_token", ["refresh_token": session.refresh])
        keep(session)
    }

    /// 로그인 토큰을 세션으로 바꾼다. grant 는 "id_token"(Apple), "pkce"(카카오, Google), "refresh_token"
    public static func token(url: URL, key: String, grant: String, _ args: [String: String]) async throws -> Session {
        struct Answer: Decodable { var access_token: String, refresh_token: String, expires_in: Double }
        let to = url.appending(path: "auth/v1/token").appending(queryItems: [URLQueryItem(name: "grant_type", value: grant)])
        let a: Answer = try await post(to, key: key, bearer: nil, args)
        return Session(access: a.access_token, refresh: a.refresh_token, until: Date(timeIntervalSinceNow: a.expires_in))
    }

    static func post<T: Decodable>(_ url: URL, key: String, bearer: String?, _ args: some Encodable) async throws -> T {
        var r = URLRequest(url: url, timeoutInterval: 15)
        r.httpMethod = "POST"
        r.httpBody = try JSONEncoder().encode(args)
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue(key, forHTTPHeaderField: "apikey")
        if let bearer { r.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization") }
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: r) } catch { throw RelayError.offline }
        switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200..<300: return try JSONDecoder().decode(T.self, from: data)
        case 401: throw RelayError.signedOut
        case 500...: throw RelayError.offline // 잠시 뒤 다시 보낸다
        default: throw RelayError.broken
        }
    }
}
