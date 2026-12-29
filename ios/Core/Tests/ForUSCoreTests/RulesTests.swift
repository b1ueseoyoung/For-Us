import XCTest
@testable import ForUSCore

/// 웹 시제품의 logic.test.js 와 같은 경우를 검사한다.
final class RulesTests: XCTestCase {
    static let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Seoul")!; return c }()
    let cal = RulesTests.cal
    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))! }
    var base: Date { date(2026, 12, 24, 13) } // 목요일

    func testMasksPersonalInfo() {
        for (s, kind) in [("내 번호 010-1234-5678", "전화번호"), ("01012345678 로 해", "전화번호"), ("국민 123456-78-901234", "계좌번호"), ("1234-5678-9012-3456", "카드번호"),
                          ("900101-1234567", "주민등록번호"), ("성수이로 88 302호로 와", "상세 주소"), ("101동 1203호", "상세 주소")] {
            let r = Mask.apply(s)
            XCTAssertEqual(r.found, [kind], s)
            XCTAssertNil(r.text.range(of: #"\d{4}"#, options: .regularExpression), r.text)
        }
        for s in ["2026-12-25에 보자", "토요일 7시에 만나", "버스로 30분 걸려", "12월 31일 저녁 8시", "제주로 3일 가자"] { XCTAssertEqual(Mask.apply(s).text, s) }
    }

    func testReadsDates() {
        func read(_ s: String) -> When? { Dates.read(s, from: base, calendar: cal) }
        for (s, at, time) in [("내일 7시", date(2026, 12, 25, 19), true), ("토요일 오전 11시 반", date(2026, 12, 26, 11, 30), true), ("다음 주 화요일", date(2026, 12, 29), false),
                              ("이번 주 일요일", date(2026, 12, 27), false), ("1월 3일", date(2027, 1, 3), false), ("모레 저녁 8시 20분", date(2026, 12, 26, 20, 20), true),
                              ("오늘 24시", date(2026, 12, 25), true), ("2027-02-14에 보자", date(2027, 2, 14), false)] {
            XCTAssertEqual(read(s), When(at: at, hasTime: time), s)
        }
        for s in ["3시간 걸렸어", "13월 40일", "안녕"] { XCTAssertNil(read(s), s) }
    }

    func testDetects() {
        func kind(_ s: String) -> Remember.Kind? { Remember.detect(s, at: base, calendar: cal) }
        for (s, k) in [("나 복숭아 알레르기 있어", Remember.Kind.taste), ("여기 가보고 싶다", .wish), ("토요일 7시에 성수역에서 봐", .plan), ("나 고양이 좋아해", .taste), ("나 짜장면 먹고싶어", .wish), ("그 영화 보고 싶다", .wish)] { XCTAssertEqual(kind(s), k, s) }
        for s in ["ㅋㅋㅋ 알겠어", "싫어", "싫어요", "좋아해", "집에 가고 싶다", "보고 싶다", "나도. 벌써 보고 싶다", "너무 보고싶어", "가고 싶다", "오늘 뭐 해", ""] { XCTAssertNil(kind(s), s) }
        XCTAssertEqual(Remember.item("토요일 7시에 성수역에서 봐", at: base, calendar: cal).place, "성수")
    }

    func testShortensToOneLine() {
        for (s, list, title, you) in [
            ("나 복숭아 알레르기 있잖아", "못 먹는 거", "복숭아 (알레르기)", false), ("나 고수 진짜 못 먹어", "못 먹는 거", "고수", false), ("떡볶이 좋아해", "좋아하는 거", "떡볶이", false),
            ("나 노을 진짜 좋아해", "좋아하는 거", "노을", false), ("난 비 오는 날 걷는 거 좋아해", "좋아하는 거", "비 오는 날 걷는 거", false), ("산미 있는 커피는 싫어", "싫어하는 거", "산미 있는 커피", false),
            ("다음엔 성수에 새로 생긴 카페 가보고 싶다", "가고 싶은 곳", "성수에 새로 생긴 카페", false), ("강릉에 가고 싶다", "가고 싶은 곳", "강릉", false), ("붕어빵 먹고 싶다", "먹고 싶은 거", "붕어빵", false),
            ("너 고양이 좋아하잖아", "좋아하는 거", "고양이", true), ("여기 가보고 싶다", "가고 싶은 곳", "여기 가보고 싶다", false), ("점심에 복숭아 나왔는데 못 먹었어", "기억할 것", "점심에 복숭아 나왔는데 못 먹었어", false),
        ] { XCTAssertEqual(Remember.note(s), Remember.Note(list: list, title: title, aboutListener: you), s) }
        for (a, b) in [("내일 5시에 한강 야경 보러 갈까?", "한강 야경"), ("내일 저녁 7시에 우동 먹으러 가자", "우동"), ("토요일 7시에 성수역에서 볼까?", "성수역"), ("내일 7시에 보자", "만난 날"), ("12월 25일 영화", "영화")] { XCTAssertEqual(Remember.brief(a), b) }
        XCTAssertEqual(Remember.josa("지우", "과", "와"), "지우와"); XCTAssertEqual(Remember.josa("민준", "과", "와"), "민준과"); XCTAssertEqual(Remember.josa("Kim", "이", "가"), "Kim가")
        // 맥에서 붙여 넣은 풀어 쓴 한글도 같게 읽는다
        XCTAssertEqual(Remember.note("나 노을 진짜 좋아해".decomposedStringWithCanonicalMapping).title, "노을")
    }

    func testCountsDays() {
        XCTAssertEqual(Dates.count(from: date(2026, 12, 24), to: base, calendar: cal), 1)
        let births = [Dates.Birthday(label: "민호 생일", date: date(1997, 1, 23))]
        let m = Dates.milestones(start: date(2026, 3, 15), now: base, births: births, calendar: cal)
        XCTAssertEqual(m.map { "\($0.label) \($0.left)" }, ["300일 15", "민호 생일 30", "1주년 81"])
        XCTAssertEqual(Dates.milestones(start: date(2026, 12, 24), now: base, calendar: cal)[0].label, "100일")
        XCTAssertEqual(Dates.milestones(start: date(2025, 12, 24), now: base, calendar: cal).first { $0.label == "1주년" }?.left, 0)

        func marks(_ y: Int, _ mo: Int) -> [String] { Dates.month(of: date(y, mo, 9), start: date(2026, 3, 15), births: births, calendar: cal).days.filter { !$0.marks.isEmpty }.map { "\($0.number) " + $0.marks.joined(separator: ",") } }
        XCTAssertEqual(marks(2027, 1), ["8 300일", "23 민호 생일"]); XCTAssertEqual(marks(2026, 3), ["15 사귄 날"]); XCTAssertEqual(marks(2027, 3), ["15 1주년"])
        let dec = Dates.month(of: base, start: date(2026, 3, 15), calendar: cal)
        XCTAssertEqual(dec.blanks, 2); XCTAssertEqual(dec.days.count, 31); XCTAssertEqual(dec.days[23].together, 285)
        XCTAssertEqual(Dates.month(of: date(2028, 2, 1), start: nil, calendar: cal).days.count, 29)
    }

    func testColors() {
        let ink = RGB(0x15161A), white = RGB(0xFFFFFF)
        for t in Tint.allCases {
            XCTAssertGreaterThanOrEqual(t.fill.ink.contrast(t.fill), 7, t.name); XCTAssertEqual(t.fill.ink, t.dark ? white : ink, t.name)
            XCTAssertGreaterThanOrEqual(ink.contrast(t.wash), 7, t.name)
            XCTAssertGreaterThanOrEqual(t.lit.ink.contrast(t.lit), 4.5, t.name); XCTAssertGreaterThanOrEqual(RGB(0x111216).contrast(t.lit), 3, t.name)
            XCTAssertGreaterThanOrEqual(white.contrast(t.deep), 4.5, t.name)
            for u in Tint.allCases where u != t {
                let mix = Tint.ours(t, u), back = Tint.ours(u, t)
                XCTAssertGreaterThanOrEqual(ink.contrast(mix.fill), 4.5, "\(t.name)+\(u.name)")
                XCTAssertGreaterThanOrEqual(white.contrast(mix.deep), 4.5, "\(t.name)+\(u.name)")
                XCTAssertEqual(mix.fill.hex, back.fill.hex)
            }
        }
        XCTAssertEqual(Tint.ours(.apricot, .lilac).fill.hex, "#ee91b6") // 브라우저가 시제품의 CSS 로 그린 색
    }

    func testEnvelopeIsPlainJSON() throws {
        let e = Envelope(id: UUID(), at: Date(timeIntervalSince1970: 1_798_000_000.123), body: .react(UUID(), "❤️"))
        XCTAssertEqual(try JSONDecoder().decode(Envelope.self, from: JSONEncoder().encode(e)), e)
        let future = #"{"id":"1f0c1a52-6f0a-4c70-9a6b-0d1f1a2b3c4d","at":1798000000123,"body":{"kind":"voice","seconds":3}}"#
        XCTAssertEqual(try JSONDecoder().decode(Envelope.self, from: Data(future.utf8)).body.kind, "voice")
    }
}
