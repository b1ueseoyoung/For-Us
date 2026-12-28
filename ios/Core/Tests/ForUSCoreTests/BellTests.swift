import XCTest
@testable import ForUSCore

/// 실시간 연결을 검사한다. 맥에서 server/test/bell.mjs 를 켜고 FORUS_BELL 에 주소를 넣었을 때만 돈다
final class BellTests: XCTestCase {
    func testRingsAndCallsAgainWhenTheLineDrops() async throws {
        guard let s = ProcessInfo.processInfo.environment["FORUS_BELL"], let url = URL(string: s) else { throw XCTSkip("실시간 서버 흉내가 없다") }
        let me = Server.Session(access: "token", refresh: "", until: .distantFuture, user: UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!)
        let server = Server(url: url, key: "key", session: me)
        let hearing = Task { var heard: [Bool] = []; for await up in server.bell() { heard.append(up); if heard.count == 5 { break } }; return heard }
        let limit = Task { try await Task.sleep(for: .seconds(20)); hearing.cancel() }
        let heard = await hearing.value; limit.cancel()
        XCTAssertEqual(heard, [true, true, false, true, true], "들어가고, 울리고, 끊기고, 다시 들어가고, 울린다")
    }
}
