import XCTest
@testable import ForUSCore

final class GlanceTests: XCTestCase {
    private var cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Seoul")!; return c }()
    private func at(_ d: Int, _ h: Int = 0, _ m: Int = 0) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h, minute: m))! }

    func testPlanStaysUntilItIsOver() {
        let g = Glance(partner: "민호", me: .apricot, you: .lilac, start: at(1), plans: [.init(name: "성수역", when: When(at: at(5, 19), hasTime: true)), .init(name: "영화", when: When(at: at(6), hasTime: false))])
        XCTAssertEqual(g.days(at(5, 23), calendar: cal), 5)
        XCTAssertEqual(g.next(at(5, 19, 59), calendar: cal)?.name, "성수역"); XCTAssertEqual(g.next(at(5, 20), calendar: cal)?.name, "영화")
        XCTAssertEqual(g.next(at(6, 23), calendar: cal)?.name, "영화"); XCTAssertNil(g.next(at(7), calendar: cal))
        XCTAssertEqual(g.moments(at(5, 12), calendar: cal), [at(5, 12), at(5, 20)] + (6...12).map { at($0) }) // 영화는 자정과 겹쳐서 한 번만
    }
    func testNotificationChangesOnlyTheLastLine() {
        var g = Glance(partner: "민호", me: .apricot, you: .lilac, start: at(1))
        g.hear(kind: "text", text: "보고 싶어", at: at(2)); XCTAssertEqual(g.last, .init(text: "보고 싶어", at: at(2)))
        g.hear(kind: "photo", text: "", at: at(3)); XCTAssertEqual(g.last?.text, "사진을 보냈어요")
        g.hear(kind: "plan", text: "약속", at: at(4)); XCTAssertEqual(g.last?.at, at(3))
    }

    func testBellFrames() throws {
        let topic = "realtime:mail:x", join = Bell.join(topic, "t"), m = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(join.utf8)) as? [String: Any]), p = m["payload"] as? [String: Any]
        XCTAssertEqual(p?["access_token"] as? String, "t"); XCTAssertEqual((p?["config"] as? [String: Any])?["private"] as? Bool, true)
        XCTAssertEqual(Bell.read(#"{"topic":"realtime:mail:x","event":"phx_reply","payload":{"status":"ok","response":{}},"ref":"1"}"#, topic), .rang)
        XCTAssertEqual(Bell.read(#"{"topic":"realtime:mail:x","event":"phx_reply","payload":{"status":"error","response":{}},"ref":"1"}"#, topic), .shut)
        XCTAssertEqual(Bell.read(#"{"topic":"realtime:mail:x","event":"broadcast","payload":{"event":"mail","type":"broadcast","payload":{}},"ref":null}"#, topic), .rang)
        XCTAssertEqual(Bell.read(#"{"topic":"phoenix","event":"phx_reply","payload":{"status":"ok","response":{}},"ref":"0"}"#, topic), .other); XCTAssertEqual(Bell.read("??", topic), .other)
    }

    func testThoughtIsCheckedBeforeUse() {
        let base = at(3, 14) // 목요일
        func item(_ text: String, _ t: Thought) -> Remember.Item { Remember.item(text, at: base, thought: t, calendar: cal) }
        let plan = item("이번 주 토요일에 성수에서 그 전시 어때", Thought(kind: "plan", list: "기억할 것", title: "전시 보기", about: "speaker", date: "2026-12-05", time: "15:30", place: "성수"))
        XCTAssertEqual(plan.kind, .plan); XCTAssertEqual(plan.label, "전시 보기"); XCTAssertEqual(plan.when, When(at: at(5, 15, 30), hasTime: true)); XCTAssertEqual(plan.place, "성수")
        let bad = item("토요일 7시에 볼까?", Thought(kind: "plan", list: "", title: "만나기", about: "speaker", date: "언젠가", time: "99:99"))
        XCTAssertEqual(bad.when, When(at: at(5, 19), hasTime: true), "날짜를 읽지 못하면 기기의 규칙으로")
        let lost = item("언제 한번 보자", Thought(kind: "plan", list: "", title: "만나기", about: "speaker")); XCTAssertNotEqual(lost.kind, .plan)
        let note = item("너 고수 못 먹지", Thought(kind: "note", list: "없는 제목", title: " 고수 ", about: "listener", place: ""))
        XCTAssertEqual(note.list, "기억할 것"); XCTAssertEqual(note.title, "고수"); XCTAssertTrue(note.aboutListener); XCTAssertNil(note.when); XCTAssertNil(note.place)
        XCTAssertEqual(item("나 고수 못 먹어", Thought(kind: "note", list: "못 먹는 거", title: "  ", about: "speaker")).title, "고수", "제목이 비면 기기의 규칙으로")
    }
}
