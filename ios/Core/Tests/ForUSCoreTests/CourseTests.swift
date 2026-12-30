import XCTest
@testable import ForUSCore

final class CourseTests: XCTestCase {
    private let cal = RulesTests.cal
    private var start: Date { cal.date(from: DateComponents(year: 2027, month: 1, day: 2, hour: 14))! }
    private let forest = Course.Point(37.5444, 127.0374), cafe = Course.Point(37.5419, 127.0566), hall = Course.Point(37.5512, 126.9882), busan = Course.Point(35.1587, 129.1604)
    private func clock(_ d: Date) -> String { let c = cal.dateComponents([.hour, .minute], from: d); return String(format: "%02d:%02d", c.hour!, c.minute!) }

    func testTravelIsEstimatedFromDistance() {
        XCTAssertEqual(forest.km(cafe), 1.7, accuracy: 0.1)
        let near = Course.travel(forest, Course.Point(37.5480, 127.0420))!; XCTAssertTrue(near.walk); XCTAssertTrue((7...14).contains(near.minutes), "\(near)")
        let far = Course.travel(forest, hall)!; XCTAssertFalse(far.walk); XCTAssertTrue((25...35).contains(far.minutes), "\(far)"); XCTAssertEqual(far.minutes % 5, 0)
        XCTAssertNil(Course.travel(forest, nil)); XCTAssertEqual(Course.gaps([.init("가", forest), .init("나")]), [[0, -1], [-1, 0]])
    }

    func testPicksTheBranchNearTheOthers() {
        XCTAssertEqual(Course.settle([[forest], [busan, cafe], []]), [forest, cafe, nil], "같은 이름의 가게가 여럿이면 서울숲에서 가까운 곳")
        XCTAssertEqual(Course.settle([[forest], [cafe], [busan]]), [forest, cafe, nil], "너무 먼 곳은 잘못 찾은 것으로 본다"); XCTAssertEqual(Course.settle([[], []]), [nil, nil])
    }

    func testNearestOrderKeepsWrittenTimes() {
        XCTAssertEqual(Course.near([.init("남산", hall), .init("서울숲", forest), .init("성수 카페", cafe)], from: start, calendar: cal), [0, 1, 2])
        XCTAssertEqual(Course.near([.init("서울숲", forest), .init("남산", hall), .init("성수 카페", cafe)], from: start, calendar: cal), [1, 0, 2])
        XCTAssertEqual(Course.near([.init("영화 7시", forest), .init("전시 3시", hall), .init("카페")], from: start, calendar: cal).filter { $0 < 2 }, [1, 0], "적어 둔 시각의 순서를 지킨다")
        XCTAssertEqual(Course.near([.init("하나"), .init("둘"), .init("셋")], from: start, calendar: cal), [0, 1, 2], "모르면 적은 순서 그대로")
        XCTAssertEqual(Course.near([.init("서울숲", forest), .init("남산", hall), .init("성수 카페", cafe), .init("모르는 곳")], from: start, calendar: cal), [1, 0, 2, 3], "모르는 곳은 사이에 끼지 않는다")
    }

    func testTimesAreCountedHere() {
        let s = Course.build([.init("서울숲", forest, stay: 60), .init("성수 카페", cafe, stay: 50), .init("영화 7시", stay: 130), .init("우동집")], from: start, calendar: cal)
        XCTAssertEqual(clock(s[0].at), "14:00"); XCTAssertNil(s[0].move); XCTAssertEqual(s[1].at, start.addingTimeInterval(Double((60 + s[1].move! + 9) / 10 * 600)))
        XCTAssertEqual(clock(s[2].at), "19:00", "적어 둔 시각까지 기다린다"); XCTAssertNil(s[2].move); XCTAssertEqual(clock(s[3].at), "21:30")
    }

    func testAnswersThatLoseAPlaceAreNotUsed() {
        let xs = [Course.Place("가"), .init("나")]
        XCTAssertNil(Course.order(xs, by: [.init(i: 0, stay: 60, tip: nil)])); XCTAssertNil(Course.order(xs, by: [.init(i: 0, stay: 60, tip: nil), .init(i: 0, stay: 60, tip: nil)])); XCTAssertNil(Course.order(xs, by: [.init(i: 0, stay: 60, tip: nil), .init(i: 2, stay: 60, tip: nil)]))
        let ok = Course.order(xs, by: [.init(i: 1, stay: 9999, tip: " 해 질 때\n좋아요 "), .init(i: 0, stay: 1, tip: "")])!
        XCTAssertEqual(ok.map(\.name), ["나", "가"]); XCTAssertEqual(ok.map(\.stay), [300, 20]); XCTAssertEqual(ok[0].tip, "해 질 때 좋아요"); XCTAssertNil(ok[1].tip)
    }

    func testCourseTravelsAsOneMessage() throws {
        let stops = Course.build([.init("서울숲", forest), .init("성수 카페", cafe)], from: start, calendar: cal), p = Play.course(stops); XCTAssertTrue(p.fine); XCTAssertNil(p.again)
        let data = try JSONEncoder().encode(Envelope(id: UUID(), at: start, body: .play(p))), back = try JSONDecoder().decode(Envelope.self, from: data)
        XCTAssertEqual(back.body.play, p); XCTAssertEqual(back.body.text, "데이트 코스를 짰어요"); XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("127.0"), "위치는 보내지 않는다")
        var broken = p; broken.stops?.removeLast(); XCTAssertFalse(broken.fine)
        for s in ["주말에 어디 갈까?", "데이트 어디로 가지", "토요일에 뭐 하고 놀까"] { XCTAssertEqual(Play.asks(s), .course, s) }
        for s in ["어디야?", "어디 갔어", "데이트 좋았다"] { XCTAssertNil(Play.asks(s), s) }
    }

    func testCalendarNameHasNoTime() {
        for (raw, name) in [("서울숲", "서울숲 데이트"), ("영화 7시", "영화 데이트"), ("저녁 7시 30분 우동집", "우동집 데이트"), ("영화 19:30", "영화 데이트"), ("실내 데이트", "실내 데이트"), ("7시", "7시 데이트"), ("24시간 카페", "24시간 카페 데이트")] { XCTAssertEqual(Course.title(raw), name) }
    }
}
