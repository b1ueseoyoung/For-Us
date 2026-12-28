import XCTest
@testable import ForUSCore

/// 웹 시제품의 logic.test.js 에 있는 계절 리포트와 같은 경우를 검사한다.
final class SeasonTests: XCTestCase {
    let cal = RulesTests.cal
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))! }
    func recap(_ talks: [Talk], _ from: Date, _ to: Date, plans: [Recap.Walk] = [], _ season: Season = .summer) -> Recap { Recap(talks, plans: plans, term: Term(season: season, year: 2026, from: from, to: to), calendar: cal) }

    func testSplitsTheYearIntoSeasons() {
        let now = at(2026, 12, 24, 17), four = (0..<4).map { Term.at(now, back: $0, calendar: cal) }
        XCTAssertEqual(four.map(\.season.name), ["겨울", "가을", "여름", "봄"]); XCTAssertEqual(four[0].from, at(2026, 12, 1)); XCTAssertEqual(four[0].to, now); XCTAssertEqual(four[1].to, at(2026, 12, 1))
        let feb = Term.at(at(2027, 2, 10), calendar: cal); XCTAssertEqual(feb.from, at(2026, 12, 1), "겨울은 해를 넘긴다"); XCTAssertEqual(feb.year, 2026)
        let may = Term.at(at(2027, 5, 10), back: 1, calendar: cal); XCTAssertEqual(may.season, .winter); XCTAssertEqual(may.to, at(2027, 3, 1))
        XCTAssertEqual(Term.at(now, back: -1, calendar: cal).from, at(2027, 3, 1), "이번 계절의 리포트가 나오는 날")
        let today = Term.today(now, calendar: cal); XCTAssertEqual(today.from, at(2026, 12, 24)); XCTAssertEqual(today.to, now); XCTAssertEqual(today.season, .winter)
    }

    func testNewsStaysForTwoWeeks() {
        for (d, name) in [(at(2026, 12, 3, 17), "가을"), (at(2026, 12, 14, 23), "가을"), (at(2026, 12, 15, 1), nil), (at(2027, 2, 10), nil), (at(2027, 3, 2), "겨울")] as [(Date, String?)] {
            XCTAssertEqual(Term.fresh(d, calendar: cal)?.season.name, name, "\(d)")
        }
        XCTAssertEqual(Term.past(at(2026, 12, 24), since: at(2025, 1, 20), calendar: cal).map { "\($0.year)\($0.season.name)" }, ["2026가을", "2026여름", "2026봄", "2025겨울", "2025가을", "2025여름", "2025봄", "2024겨울"])
        XCTAssertEqual(Term.past(at(2026, 12, 24), since: at(2026, 12, 2), calendar: cal), [])
    }

    func testCountsWhatEachSeasonTells() {
        func m(_ d: Int, _ h: Int, _ min: Int, _ mine: Bool, _ text: String) -> Talk { Talk(mine: mine, at: at(2026, 7, d, h, min), text: text) }
        let r = recap([m(1, 9, 0, true, "일어났어?"), m(1, 9, 3, false, "응"), m(1, 9, 4, true, "감기 조심해"), m(1, 9, 14, false, "조심히 와"), m(1, 9, 20, true, "도착"),
                       m(2, 1, 30, false, "잘 자"), m(2, 1, 40, true, "너도 푹 자 내일 봐"), m(9, 8, 0, false, "좋은 아침")], at(2026, 7, 1), at(2026, 7, 10, 12))
        XCTAssertEqual(r.opener, Both(1, 1), "새벽 1시 반은 전날에 이어진 대화다")
        XCTAssertEqual(r.care, Both(2, 2)); XCTAssertEqual(r.warm, ["감기 조심해", "조심히 와", "잘 자", "푹 자"])
        XCTAssertEqual(r.reply, Both(6, nil)); XCTAssertEqual(r.nights, 1); XCTAssertEqual(r.daily.count, 10); XCTAssertEqual(r.weeks.map(\.n.sum), [7, 1])
        XCTAssertEqual(r.hot?.at, at(2026, 7, 1)); XCTAssertEqual(r.long?.text, "너도 푹 자 내일 봐"); XCTAssertEqual(r.hello?.text, "일어났어?"); XCTAssertEqual(r.chars.yours, 1 + 4 + 2 + 4)
        XCTAssertEqual(r.latest, at(2026, 7, 2, 1, 40))
    }

    func testTellsTheStoryOfTalks() {
        let from = at(2026, 12, 22), to = at(2026, 12, 23)
        func m(_ h: Int, _ min: Int, _ mine: Bool, _ text: String?) -> Talk { Talk(mine: mine, at: at(2026, 12, 22, h, min), text: text) }
        let r = recap([m(22, 0, true, "치킨 먹을까"), m(22, 1, false, "ㅋㅋㅋ 라면도"), m(22, 2, true, "김밥 추가"), m(9, 0, false, "좋아"), m(23, 0, false, nil), Talk(mine: true, at: at(2026, 12, 13), text: "지난주 말")], from, to, .spring)
        XCTAssertEqual(r.by, Both(2, 3)); XCTAssertEqual(r.peak, "밤 10시"); XCTAssertEqual(r.hours[22], Both(2, 1)); XCTAssertEqual(r.giggle, "ㅋㅋㅋ"); XCTAssertEqual(r.funny, true)
        XCTAssertEqual(r.words, ["치킨", "라면", "김밥"]); XCTAssertEqual(r.persona.name, "야식 원정대"); XCTAssertEqual(r.topics.first?.label, "먹는 얘기"); XCTAssertEqual(r.photos.count, 1); XCTAssertEqual(r.days, 1); XCTAssertEqual(r.walks, [])
        let empty = recap([], from, to, .spring); XCTAssertEqual(empty.persona.name, "조용한 단짝"); XCTAssertNil(empty.peak); XCTAssertNil(empty.hello)
        let miss = recap([m(11, 0, true, "보고 싶어"), m(11, 5, false, "나도 보고싶다")], from, to, .spring); XCTAssertEqual(miss.words, ["보고 싶다"]); XCTAssertEqual(miss.peak, "오전 11시")
        for x in ["점심은 밥", "만나자", "회의", "사랑해", "넷플릭스", "비행기", "졸려", "게임", "헬스", "택배", "노래"] { XCTAssertNotEqual(recap([m(12, 0, true, x)], from, to, .spring).persona.name, "조용한 단짝", x) }
    }

    func testNicknamesFollowTheSeason() {
        let from = at(2026, 3, 1), to = at(2026, 6, 1), plans = (1...3).map { Recap.Walk(at: at(2026, 4, $0, 19), label: "\($0)번째") }
        XCTAssertEqual(recap([], from, to, plans: plans, .spring).persona.name, "봄볕 산책단"); XCTAssertEqual(recap([], from, to, plans: plans, .winter).persona.name, "조용한 단짝")
        let shot = Talk(mine: true, at: at(2026, 4, 9, 13)), r = recap([shot, Talk(mine: false, at: at(2026, 4, 9, 14), text: "성수 사람 많다", emoji: ["❤️"])], from, to, plans: plans, .spring)
        XCTAssertEqual(r.walks.map(\.label), ["1번째", "2번째", "3번째", "성수"]); XCTAssertEqual(r.loved?.emoji, "❤️"); XCTAssertEqual(r.daily.count, 92)
    }
}
