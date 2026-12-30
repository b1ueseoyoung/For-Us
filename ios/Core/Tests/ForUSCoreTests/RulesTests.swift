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
                          ("900101-1234567", "주민등록번호"), ("성수이로 88 302호로 와", "상세 주소"), ("101동 1203호", "상세 주소"),
                          ("현관 비번 1234*", "비밀번호"), ("현관 비밀번호는 *1234# 이야", "비밀번호"), ("와이파이 비번 abc12345", "비밀번호"), ("비번이 뭐였지? 0412야", "비밀번호"),
                          ("010/1234/5678", "전화번호"), ("공일공 1234 5678이야", "전화번호"), ("공동현관 #1234# 누르고 들어와", "비밀번호"), ("국민은행 123456 78 901234", "계좌번호"), ("앞자리 900101", "주민등록번호")] {
            let r = Mask.apply(s)
            XCTAssertEqual(r.found, [kind], s)
            XCTAssertNil(r.text.range(of: #"\d{4}"#, options: .regularExpression), r.text)
        }
        // 동네와 건물 이름까지 통째로 가린다
        for (s, out) in [("서울 강남구 테헤란로 123번길 45로 와", "[상세 주소 가림]로 와"), ("서울특별시 성동구 성수이로 88, 3층 302호", "[상세 주소 가림]"), ("도착하면 성수이로 88로 와", "도착하면 [상세 주소 가림]로 와"),
                         ("역삼동 123-45 3층", "[상세 주소 가림]"), ("역삼동 123번지야", "[상세 주소 가림]야"), ("내 메일은 forus.test@example.com 이야", "내 메일은 [이메일 가림] 이야")] { XCTAssertEqual(Mask.apply(s).text, out) }
        for s in ["2026-12-25에 보자", "토요일 7시에 만나", "버스로 30분 걸려", "12월 31일 저녁 8시", "제주로 3일 가자", "나 내일 비번이야 3시에 보자", "비번이라 2026-12-25에 쉬어", "비번이니까 2027년에 가자", "나 비번 5일이야",
                  "성수동 3시에 보자", "운동 10-20분만 하자", "활동 3-4시간 했어", "연남동 3-4일에 가자", "이동 1시간 걸려", "을지로 3가에서 봐", "종로 3가역 7시", "친구 2명 더 와", "점수 3-2로 이겼어", "카페 2층에서 봐", "별로 10점은 아니야", "현관에 20000원 뒀어", "반지 11호 껴", "강의실 302호에서 봐", "2호선 앞에서 봐"] { XCTAssertEqual(Mask.apply(s).text, s) }
    }

    func testReadsDates() {
        func read(_ s: String) -> When? { Dates.read(s, from: base, calendar: cal) }
        for (s, at, time) in [("내일 7시", date(2026, 12, 25, 19), true), ("토요일 오전 11시 반", date(2026, 12, 26, 11, 30), true), ("다음 주 화요일", date(2026, 12, 29), false),
                              ("이번 주 일요일", date(2026, 12, 27), false), ("1월 3일", date(2027, 1, 3), false), ("모레 저녁 8시 20분", date(2026, 12, 26, 20, 20), true),
                              ("오늘 24시", date(2026, 12, 25), true), ("2027-02-14에 보자", date(2027, 2, 14), false),
                              ("낼 새벽 5시", date(2026, 12, 25, 5), true), ("토욜 저녁 6:30", date(2026, 12, 26, 18, 30), true), ("글피 네 시 반", date(2026, 12, 27, 16, 30), true), ("오늘 밤 12시", date(2026, 12, 25), true),
                              ("28일에", date(2026, 12, 28), false), ("3일에", date(2027, 1, 3), false), ("다음 달 31일", date(2027, 1, 31), false), ("12/30 송년회", date(2026, 12, 30), false), ("1.15 결혼식", date(2027, 1, 15), false),
                              ("다다음 주 토요일", date(2027, 1, 9), false), ("이번 주말", date(2026, 12, 26), false), ("크리스마스에", date(2026, 12, 25), false), ("설날에", date(2027, 2, 7), false), ("오늘 말고 내일 5시 말고 6시", date(2026, 12, 25, 18), true)] {
            XCTAssertEqual(read(s), When(at: at, hasTime: time), s)
        }
        for s in ["3시간 걸렸어", "13월 40일", "안녕", "3일 동안", "3일에 한 번", "잠시만", "보낼 거야"] { XCTAssertNil(read(s), s) }
    }

    func testDetects() {
        func kind(_ s: String) -> Remember.Kind? { Remember.detect(s, at: base, calendar: cal) }
        for (s, k) in [("나 복숭아 알레르기 있어", Remember.Kind.taste), ("여기 가보고 싶다", .wish), ("토요일 7시에 성수역에서 봐", .plan), ("나 고양이 좋아해", .taste), ("나 짜장면 먹고싶어", .wish), ("그 영화 보고 싶다", .wish),
                       ("오늘 말고 내일 저녁에 치킨 먹자", .plan), ("가을이 제일 좋아", .taste), ("언젠가 아이슬란드 가자", .wish)] { XCTAssertEqual(kind(s), k, s) }
        for s in ["ㅋㅋㅋ 알겠어", "싫어", "싫어요", "좋아해", "집에 가고 싶다", "보고 싶다", "나도. 벌써 보고 싶다", "너무 보고싶어", "가고 싶다", "오늘 뭐 해", ""] { XCTAssertNil(kind(s), s) }
        // 날마다 주고받는 말에는 기억하기를 권하지 않는다
        let root = (0..<5).reduce(URL(fileURLWithPath: #filePath)) { u, _ in u.deletingLastPathComponent() }
        let chat = (try? String(contentsOf: root.appendingPathComponent("eval/chat.txt"), encoding: .utf8))?.split(whereSeparator: \.isNewline).map(String.init) ?? []
        XCTAssertGreaterThan(chat.count, 100); XCTAssertEqual(chat.filter { kind($0) != nil }, [])
        XCTAssertEqual(Remember.item("오늘 7시에 회사 앞에서 봐", at: base, calendar: cal).place, "회사 앞")
        XCTAssertEqual(Remember.item("토요일 7시에 성수역에서 봐", at: base, calendar: cal).place, "성수")
    }

    func testShortensToOneLine() {
        for (s, list, title, you) in [
            ("나 복숭아 알레르기 있잖아", "못 먹는 거", "복숭아 (알레르기)", false), ("나 고수 진짜 못 먹어", "못 먹는 거", "고수", false), ("떡볶이 좋아해", "좋아하는 거", "떡볶이", false),
            ("나 노을 진짜 좋아해", "좋아하는 거", "노을", false), ("난 비 오는 날 걷는 거 좋아해", "좋아하는 거", "비 오는 날 걷는 거", false), ("산미 있는 커피는 싫어", "싫어하는 거", "산미 있는 커피", false),
            ("다음엔 성수에 새로 생긴 카페 가보고 싶다", "가고 싶은 곳", "성수에 새로 생긴 카페", false), ("강릉에 가고 싶다", "가고 싶은 곳", "강릉", false), ("붕어빵 먹고 싶다", "먹고 싶은 거", "붕어빵", false),
            ("난 단 거 별로 안 좋아해", "싫어하는 거", "단 거", false), ("내 최애는 마라샹궈야", "좋아하는 거", "마라샹궈", false), ("가을이 제일 좋아", "좋아하는 거", "가을", false), ("고양이 너무 좋아", "좋아하는 거", "고양이", false),
            ("너 고양이 좋아하잖아", "좋아하는 거", "고양이", true), ("여기 가보고 싶다", "가고 싶은 곳", "여기 가보고 싶다", false), ("점심에 복숭아 나왔는데 못 먹었어", "기억할 것", "점심에 복숭아 나왔는데 못 먹었어", false),
        ] { XCTAssertEqual(Remember.note(s), Remember.Note(list: list, title: title, aboutListener: you), s) }
        for (a, b) in [("내일 5시에 한강 야경 보러 갈까?", "한강 야경"), ("내일 저녁 7시에 우동 먹으러 가자", "우동"), ("토요일 7시에 성수역에서 볼까?", "성수역"), ("내일 7시에 보자", "만난 날"), ("12월 25일 영화", "영화"), ("토요일 2시 영화 예매해 놨어", "영화 예매"), ("다음 주 월요일부터 출장이야", "출장")] { XCTAssertEqual(Remember.brief(a), b) }
        XCTAssertEqual(Remember.josa("지우", "과", "와"), "지우와"); XCTAssertEqual(Remember.josa("민준", "과", "와"), "민준과"); XCTAssertEqual(Remember.josa("Kim", "이", "가"), "Kim가")
        // 여러 줄로 쓴 말도 한 줄로 적는다
        XCTAssertEqual(Remember.note("나 고수 진짜 못 먹어\n다음에 꼭 빼 줘").title, "고수"); XCTAssertNil(Remember.detect("오늘 뭐 해?\n저녁에?", at: base, calendar: cal)); XCTAssertEqual(Remember.detect("오늘 어때?\n7시에 성수역", at: base, calendar: cal), .plan)
        let long = Remember.item("토요일에 볼까?\n\n7시에 성수역에서", at: base, calendar: cal); XCTAssertEqual(long.title, "토요일에 볼까? 7시에 성수역에서"); XCTAssertEqual(long.when, When(at: date(2026, 12, 26, 19), hasTime: true))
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
            XCTAssertGreaterThanOrEqual(RGB(0xF3F3F1).contrast(t.deep), 3, t.name); XCTAssertGreaterThanOrEqual(RGB(0x1C1C1E).contrast(t.lit), 3, "\(t.name): 회색 판 위의 사다리 선")
            for u in Tint.allCases where u != t {
                let mix = Tint.ours(t, u), back = Tint.ours(u, t)
                XCTAssertGreaterThanOrEqual(ink.contrast(mix.fill), 4.5, "\(t.name)+\(u.name)")
                XCTAssertGreaterThanOrEqual(white.contrast(mix.deep), 4.5, "\(t.name)+\(u.name)")
                XCTAssertEqual(mix.fill.hex, back.fill.hex)
            }
        }
        XCTAssertEqual(Tint.ours(.apricot, .lilac).fill.hex, "#ee91b6") // 브라우저가 시제품의 CSS 로 그린 색
        XCTAssertLessThan(Tint.ours(.lilac, .lime).fill.lch.c, 0.09, "반대색 둘의 가운데가 형광색으로 튄다")
    }

    /// 둘이 같은 색을 골라도 누가 한 말인지 보인다
    func testSameColors() {
        let ink = RGB(0x15161A), white = RGB(0xFFFFFF)
        for t in Tint.allCases {
            let b = t.beside(t); XCTAssertEqual(t.beside(t == .sky ? .lime : .sky), t.look)
            XCTAssertGreaterThanOrEqual(b.fill.contrast(t.fill), 1.15, t.name); XCTAssertGreaterThanOrEqual(b.fill.ink.contrast(b.fill), 7, t.name); XCTAssertGreaterThanOrEqual(ink.contrast(b.wash), 7, t.name)
            XCTAssertGreaterThanOrEqual(white.contrast(b.deep), 4.5, t.name); XCTAssertNotEqual(b.deep, t.deep); XCTAssertNotEqual(b.wash, t.wash); XCTAssertNotEqual(b.lit, t.lit)
        }
    }

    /// 종이 끊긴 채 조용하면 뜸하게 묻는다. 쉬지 않고 2초마다 물으면 한 시간에 1,800번이다
    func testAsksLessWhenQuiet() {
        var gaps: [Int] = []
        while gaps.reduce(0, +) < 1800 { gaps.append(Pace.turns(tied: false, online: true, quiet: gaps.count)) }
        XCTAssertEqual(Array(gaps.prefix(19)), Array(repeating: 1, count: 15) + [2, 4, 8, 8]); XCTAssertTrue((230...250).contains(gaps.count), "한 시간에 \(gaps.count)번")
        XCTAssertEqual((0...3).map { Pace.turns(tied: false, online: false, quiet: $0) }, [1, 2, 4, 4]); XCTAssertEqual(Pace.turns(tied: true, online: true, quiet: 0), 12)
    }

    /// 웹 버전이 보내는 모양(web/test/envelopes.json)을 하나도 빠뜨리지 않고 읽는다
    func testReadsWhatTheWebWrites() throws {
        let root = (0..<5).reduce(URL(fileURLWithPath: #filePath)) { u, _ in u.deletingLastPathComponent() }
        let all = try JSONDecoder().decode([Envelope.Body].self, from: Data(contentsOf: root.appendingPathComponent("web/test/envelopes.json"))), id = UUID(uuidString: "3F0C6C1E-0000-4000-8000-000000000001")!
        XCTAssertEqual(all.map(\.kind), ["text", "react", "react", "read", "got", "hi", "card", "card", "start", "plan", "plan", "unplan"])
        XCTAssertEqual(all[1], .react(id, "❤️")); XCTAssertEqual(all[2], .react(id, nil)); XCTAssertEqual(all[4], .got([id], [Date(timeIntervalSinceReferenceDate: 820_317_600.123)]))
        XCTAssertEqual(all[6].card, Card(name: "지우", tint: .navy, line: "오늘은 칼퇴", birth: Date(timeIntervalSinceReferenceDate: -87_091_200))); XCTAssertEqual(all[7].card?.tint, .charcoal)
        let p = try XCTUnwrap(all[9].plan); XCTAssertEqual([p.label, p.place], ["우동 데이트", "성수"]); XCTAssertEqual(p.from, id); XCTAssertEqual(p.yours, true); XCTAssertTrue(p.when.hasTime); XCTAssertEqual(all[11].refs, [p.id])
    }

    /// 한 번에 받는 200개의 답이 봉투 하나(16KB)에 담기고, 때가 그대로 돌아온다. 긴 글은 그림 글자를 반으로 자르지 않고 줄인다
    func testReceiptsAndLongTextFitInOneEnvelope() throws {
        let got = Envelope.Body.got((0..<200).map { _ in UUID() }, (0..<200).map { Date(timeIntervalSince1970: 1_798_000_000.123 + Double($0) * 0.137) }), json = try JSONEncoder().encode(got)
        XCTAssertLessThan(json.count + 800, 16_384); XCTAssertEqual(try JSONDecoder().decode(Envelope.Body.self, from: json), got)
        XCTAssertNil(try JSONDecoder().decode(Envelope.Body.self, from: Data(#"{"kind":"got","refs":[]}"#.utf8)).times)
        let home = "👨‍👩‍👧‍👦", long = String(repeating: home, count: 1000).fit(4000)
        XCTAssertEqual(long.replacingOccurrences(of: home, with: ""), ""); XCTAssertTrue((3980...4000).contains(long.utf16.count)); XCTAssertEqual("짧은 말".fit(4000), "짧은 말")
    }

    func testEnvelopeIsPlainJSON() throws {
        let e = Envelope(id: UUID(), at: Date(timeIntervalSince1970: 1_798_000_000.123), body: .react(UUID(), "❤️"))
        XCTAssertEqual(try JSONDecoder().decode(Envelope.self, from: JSONEncoder().encode(e)), e)
        let future = #"{"id":"1f0c1a52-6f0a-4c70-9a6b-0d1f1a2b3c4d","at":1798000000123,"body":{"kind":"voice","seconds":3}}"#
        XCTAssertEqual(try JSONDecoder().decode(Envelope.self, from: Data(future.utf8)).body.kind, "voice")
    }
}
