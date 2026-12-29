import XCTest
@testable import ForUSCore

final class PlayTests: XCTestCase {
    /// 늘 같은 순서로 나오는 난수
    private struct Dice: RandomNumberGenerator {
        var s: UInt64 = 7
        mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
    }
    private func copy(_ p: Play) throws -> Play { try JSONDecoder().decode(Play.self, from: JSONEncoder().encode(p)) }

    func testWheelIsFairAndLooksTheSameOnBothPhones() throws {
        var r = Dice(), n = [String: Int]()
        for _ in 0..<6000 {
            let p = Play.wheel(["우동", "피자", "치킨"], using: &r); XCTAssertTrue(p.fine); n[p.items[p.pick], default: 0] += 1
            let at = p.turn! * 3 - Double(p.pick); XCTAssertTrue((0.19...0.81).contains(at), "금 위에 멈추지 않는다: \(at)")
        }
        for (k, v) in n { XCTAssertEqual(Double(v), 2000, accuracy: 200, k) }
        let p = Play.wheel(["우동", "피자"], using: &r), q = try copy(p); XCTAssertEqual(p, q); XCTAssertEqual(p.pick, q.pick)
    }

    func testLadderGivesEveryChoreOnce() throws {
        var r = Dice()
        for chores in [["밥값"], ["설거지", "빨래"], ["설거지", "빨래", "장보기"], ["설거지", "빨래", "장보기", "청소", "운전"]] {
            var mine = 0, most = 0; let all = chores.count == 1 ? chores + [Play.pass] : chores
            for _ in 0..<3000 {
                let p = Play.ladder(chores, using: &r), a = p.share(starter: true), b = p.share(starter: false)
                XCTAssertTrue(p.fine); XCTAssertEqual((a + b).sorted(), all.sorted(), "하나도 빠지거나 겹치지 않는다"); XCTAssertLessThanOrEqual(abs(a.count - b.count), 1)
                if a.contains(chores[0]) { mine += 1 }; if a.count > b.count { most += 1 }
            }
            XCTAssertEqual(mine, 1500, accuracy: 150, "\(chores.count)개"); if all.count % 2 == 1 { XCTAssertEqual(most, 1500, accuracy: 150, "하나 더 맡는 사람도 반반이다") }
        }
        let p = Play.ladder(["밥값"], using: &r), q = try copy(p); XCTAssertEqual(p.share(starter: true), q.share(starter: true)); XCTAssertEqual(p.again?.items.sorted(), ["밥값", Play.pass].sorted())
    }

    func testBrokenPlaysAreNotDrawn() {
        let bad = [Play(kind: "wheel", items: ["하나"], turn: 0.1), Play(kind: "wheel", items: ["가", "나"], turn: 1), Play(kind: "wheel", items: ["가", "나"]), Play(kind: "wheel", items: ["가", ""], turn: 0),
                   Play(kind: "ladder", items: ["가", "나"], rungs: [1], owners: [true, false]), Play(kind: "ladder", items: ["가", "나"], rungs: [0], owners: [true]), Play(kind: "bingo", items: ["가", "나"])]
        for p in bad { XCTAssertFalse(p.fine, "\(p)") }
    }

    func testKnowsWhenTheyCannotDecide() {
        for s in ["오늘 뭐 먹지", "저녁 뭐먹을까?", "점심 뭘 먹을지 모르겠어", "야식 뭐 시킬까", "메뉴 추천해 줘"] { XCTAssertEqual(Play.asks(s), .wheel, s) }
        for s in ["설거지 누가 할래?", "운전은 누가 해?", "밥값 누가 낼까", "누가 치울 거야"] { XCTAssertEqual(Play.asks(s), .ladder, s) }
        for s in ["점심 뭐 먹었어?", "뭐 해?", "누가 그래", "저녁 먹자", "뭐 먹고 있어", "누구 만나?"] { XCTAssertNil(Play.asks(s), s) }
    }

    func testReadsWhatIsTyped() {
        XCTAssertEqual(Play.items(" 우동, 피자,,치킨\n "), ["우동", "피자", "치킨"]); XCTAssertEqual(Play.items("  "), [])
        XCTAssertEqual(Play.items("아주아주아주아주아주아주아주 긴 이름").first?.count, Play.longest)
        XCTAssertEqual(Play.clash(["고수 쌀국수", "우동", "회덮밥", "교회 앞 분식"], avoid: ["고수", "복숭아 (알레르기)", "회"]), ["고수 쌀국수", "회덮밥"])
        XCTAssertEqual(Play.clash(["복숭아 빙수"], avoid: ["복숭아 (알레르기)"]), ["복숭아 빙수"])
    }
}
