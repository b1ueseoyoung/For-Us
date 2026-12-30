import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import ForUSCore

/// 진짜 Supabase(로컬)에 붙어서 검사한다. FORUS_URL 과 FORUS_KEY 가 없으면 건너뛴다.
final class ServerTests: XCTestCase {
    private var url: URL!, key = ""

    override func setUpWithError() throws {
        let env = ProcessInfo.processInfo.environment
        guard let u = env["FORUS_URL"].flatMap(URL.init), let k = env["FORUS_KEY"], !k.isEmpty else { throw XCTSkip("서버 주소가 없다") }
        url = u; key = k
    }
    private func someone() async throws -> Server {
        struct Answer: Decodable { struct User: Decodable { var id: UUID }; var access_token: String, refresh_token: String, user: User }
        let a: Answer = try await Server.post(url.appending(path: "auth/v1/signup"), key: key, bearer: nil, ["email": "\(UUID().uuidString)@example.com", "password": UUID().uuidString])
        // 이미 지난 세션으로 시작해서, 첫 요청이 갱신도 함께 검사하게 한다
        return Server(url: url, key: key, session: .init(access: a.access_token, refresh: a.refresh_token, until: .distantPast, user: a.user.id))
    }
    private func fails(_ want: RelayError, _ line: UInt = #line, _ work: () async throws -> Void) async {
        do { try await work(); XCTFail("실패해야 한다", line: line) } catch { XCTAssertEqual(error as? RelayError, want, line: line) }
    }

    func testKnowsWhichWaysAreOpen() async throws { let w = try await Server.ways(url: url, key: key); XCTAssertTrue(w.contains("email")); XCTAssertFalse(w.contains("kakao")) }

    func testTwoPeople() async throws {
        let a = try await someone(), b = try await someone(), c = try await someone()
        let before = try await a.linked(); XCTAssertNil(before)
        await fails(.notLinked) { try await a.send(UUID(), .text("아직")) }

        let code = try await a.invite(), again = try await a.invite()
        XCTAssertEqual(code.count, 6); XCTAssertEqual(code, again)
        await fails(.own) { try await a.accept(code) }
        try await b.accept(code)
        let day = try await a.linked(); XCTAssertEqual(day!.timeIntervalSinceNow, 0, accuracy: 60)
        await fails(.notFound) { try await c.accept(code) } // 한 번 쓴 코드는 사라진다
        await fails(.alreadyLinked) { try await a.accept("000000") }

        let id = UUID()
        try await a.send(id, .text("안녕 👋")); try await a.send(id, .text("안녕 👋")) // 다시 보내도 하나
        try await a.send(UUID(), .card(Card(name: "지우", tint: .apricot, birth: Date(timeIntervalSince1970: 891_000_000))))
        let got = try await b.pull()
        XCTAssertEqual(got.map(\.body.kind), ["text", "card"]); XCTAssertEqual(got[0].id, id); XCTAssertEqual(got[0].body.text, "안녕 👋"); XCTAssertEqual(got[1].body.card?.tint, .apricot)
        let own = try await a.pull(); XCTAssertEqual(own, []) // 보낸 사람에게는 보이지 않는다
        try await a.ack([id]); try await c.ack([id])
        let still = try await b.pull(); XCTAssertEqual(still.count, 2) // 남의 봉투는 지울 수 없다
        try await b.ack(got.map(\.id))
        let empty = try await b.pull(); XCTAssertEqual(empty, [])
    }

    private func pair() async throws -> (Server, Server) {
        let a = try await someone(), b = try await someone(); try await b.accept(a.invite()); return (a, b)
    }

    func testPhotoGoesThroughStorage() async throws {
        let (a, b) = try await pair(), c = try await someone(), id = UUID(), photo = Data((0..<50_000).map { UInt8($0 % 251) })
        try await a.put(id, photo); try await a.send(id, .photo(1.25))
        let mail = try await b.pull(); XCTAssertEqual(mail.map(\.body), [.photo(1.25)]); XCTAssertEqual(mail[0].id, id)
        await fails(.notLinked) { _ = try await c.fetch(id) }
        let got = try await b.fetch(id); XCTAssertEqual(got, photo)
        try await b.drop(id); await fails(.notFound) { _ = try await b.fetch(id) }
        await fails(.broken) { try await a.put(UUID(), Data(count: 3_000_001)) }
    }

    func testThinkingIsCounted() async throws {
        let (a, b) = try await pair()
        let before = try await a.plus(); XCTAssertEqual(before, Plus(left: 30, until: nil))
        await fails(.age) { _ = try await a.think("나 복숭아 알레르기 있잖아", at: .now) }; await fails(.age) { _ = try await a.route(["서울숲", "우동집"], [[0, 12], [12, 0]], at: .now) }; try await a.grown()
        let (t, left) = try await a.think("나 복숭아 알레르기 있잖아", at: .now); XCTAssertEqual(t.title, "복숭아 (알레르기)"); XCTAssertEqual(left, 29)
        let (legs, rest) = try await a.route(["서울숲", "우동집"], [[0, 12], [12, 0]], at: .now); XCTAssertEqual(legs.map(\.i), [1, 0]); XCTAssertEqual(legs[0].tip, "배부터 채우기 좋아요"); XCTAssertEqual(rest, 28)
        let other = try await b.plus(); XCTAssertEqual(other.left, 30)
    }

    func testLeaving() async throws {
        let (a, b) = try await pair(); try await a.device(String(repeating: "ab", count: 32), shows: false); try await a.device(String(repeating: "ab", count: 32), shows: nil)
        try await a.flag(.scam, Flag.Said(text: "먼저 돈부터 보내 줘", at: .now)); try await a.flag(.sexual, Flag.Said(text: nil, at: .now)); try await a.flag(.other, nil)
        try await b.leave(); let day = try await a.linked(); XCTAssertNil(day); await fails(.notLinked) { try await a.flag(.other, nil) }
        try await a.erase(apple: nil); await fails(.signedOut) { _ = try await a.pull() }
    }

    /// 상대가 보내면 종이 울린다
    func testBell() async throws {
        let (a, b) = try await pair()
        let rings = Task { var n = 0; for await up in b.bell() { if !up { return -1 }; n += 1; if n == 2 { break } }; return n }
        let send = Task { try await Task.sleep(for: .seconds(4)); try await a.send(UUID(), .text("딩동")) }
        let limit = Task { try await Task.sleep(for: .seconds(20)); rings.cancel() }
        let n = await rings.value; limit.cancel(); send.cancel()
        #if os(Linux)
        if n == -1 { throw XCTSkip("이 리눅스의 Foundation 은 웹소켓을 쓰지 못한다. 서버 쪽은 server/test/live.test.mjs 가 본다") }
        #endif
        XCTAssertEqual(n, 2)
    }

    func testGuessingIsLimited() async throws {
        let a = try await someone()
        for _ in 0..<5 { await fails(.notFound) { try await a.accept("000000") } }
        await fails(.tooMany) { try await a.accept("000000") }
    }

    func testTablesAreClosed() async throws {
        let a = try await someone(); _ = try await a.invite()
        for table in ["couples", "members", "invites", "mail", "tries"] {
            var r = URLRequest(url: url.appending(path: "rest/v1/\(table)")); r.setValue(key, forHTTPHeaderField: "apikey")
            let (_, response) = try await URLSession.shared.data(for: r)
            XCTAssertGreaterThanOrEqual((response as! HTTPURLResponse).statusCode, 400, table)
        }
    }
}
