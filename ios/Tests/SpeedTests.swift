import ForUSCore
import SwiftData
import SwiftUI
import XCTest
@testable import ForUS

/// 대화가 3만 건, 사진이 500장 쌓인 휴대폰에서 자주 하는 일이 얼마나 걸리는지 잰다.
/// 시뮬레이터에서 잰 숫자라 실제 휴대폰과 다르다. 한도는 갑자기 느려진 것만 잡도록 넉넉하게 둔다
@MainActor final class SpeedTests: XCTestCase {
    private func time<T>(_ name: String, within most: Double, _ work: @MainActor () async throws -> T) async rethrows -> T {
        let clock = ContinuousClock(), from = clock.now, out = try await work(), took = (clock.now - from) / .seconds(1)
        print("SPEED \(name): \(Int((took * 1000).rounded()))ms"); XCTAssertLessThan(took, most, name)
        return out
    }
    private func photo(_ n: Int) -> Data {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 1280, height: 960), format: f).jpegData(withCompressionQuality: 0.75) { g in
            var x = UInt32(n + 1)
            for i in 0..<1200 { x = x &* 1664525 &+ 1013904223; UIColor(hue: Double(x >> 24) / 255, saturation: 0.5, brightness: 0.9, alpha: 1).setFill(); g.fill(CGRect(x: i % 40 * 32, y: i / 40 * 32, width: 32, height: 32)) }
        }
    }

    func testThirtyThousandMessages() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store"), defaults = UserDefaults(suiteName: UUID().uuidString)!, post = Post(), you = Post.Window(post: post, me: 1, thinks: false)
        func open() throws -> Store { Store(relay: Post.Window(post: post, me: 0, thinks: false), container: try ModelContainer(for: Schema(Store.models), configurations: ModelConfiguration(url: url)), defaults: defaults) }
        let now = Date.now, term = Term.at(now, back: 1), first = now.addingTimeInterval(-730 * 86400), pics = (0..<5).map(photo), start = UUID()
        let said = ["오늘 뭐 먹을까", "곱창 어때 ㅋㅋㅋ", "나 지금 퇴근했어", "보고싶어", "토요일 7시에 성수역에서 볼까?", "좋아", "비 온대 우산 챙겨", "영화 예매했어", "사랑해", "잘 자"]
        do {
            let box = try ModelContainer(for: Schema(Store.models), configurations: ModelConfiguration(url: url)), c = ModelContext(box); c.autosaveEnabled = false
            // 2년 동안의 대화. 지난 계절 하나에만 11,000건이 있다
            func when(_ i: Int) -> Date {
                let (a, b, k, n) = i < 18_000 ? (first, term.from, i, 18_000) : i < 29_000 ? (term.from, term.to, i - 18_000, 11_000) : (term.to, now.addingTimeInterval(-60), i - 29_000, 1000)
                return a.addingTimeInterval(b.timeIntervalSince(a) * Double(k) / Double(n))
            }
            for i in 0..<30_000 {
                let isPhoto = i % 60 == 30
                let m = Message(id: i == 0 ? start : UUID(), mine: i % 7 < 3, at: when(i), text: isPhoto ? nil : said[i % said.count], photo: isPhoto ? pics[i / 60 % pics.count] : nil, ratio: 4 / 3, stage: .read, seen: true)
                if i % 50 == 7 { m.yourEmoji = "❤️" }
                c.insert(m); if i % 2000 == 1999 { try c.save() }
            }
            try c.save()
            let s = try open(); s.edit { $0.signed = true; $0.start = first; $0.me = Card(name: "지우", tint: .apricot); $0.you = Card(name: "민호", tint: .lilac); $0.sent = $0.me }
        }
        try await you.accept("123456")
        let s = try await time("앱을 켜고 최근 대화 읽기", within: 2) { try open() }; XCTAssertEqual(s.messages.count, 90); XCTAssertTrue(s.hasOlder)
        _ = await time("글 보내기", within: 1) { s.send(text: "나 도착했어") }
        await s.sync()
        await time("지난 대화 90개 더 읽기", within: 1) { s.older() }
        let month = await time("한 달 사진 찾기", within: 2) { s.photos(from: term.from, to: term.from.addingTimeInterval(30 * 86400)) }; XCTAssertGreaterThan(month.count, 50)
        for i in 0..<200 { try await you.send(UUID(), .text("\(i)")) }
        await time("밀린 말 200개 받기", within: 10) { await s.sync() }; XCTAssertEqual(s.messages[0].text, "199")
        XCTAssertEqual(s.messages(in: term).count, 11_000)
        let r = await time("대화 11,000건인 계절의 리포트 만들기", within: 20) { await Report.make(term, s) }
        let card = try await time("공유 그림(1080×1920) 그리기", within: 5) { try XCTUnwrap(r.picture(Format.recap, partner: "민호", show: Set(Part.allCases), line: "")) }; XCTAssertEqual(card.size.height * card.scale, 1920)
        let found = await time("2년 전 첫 말까지 거슬러 가기", within: 30) { s.reveal(start) }; XCTAssertTrue(found)
        _ = await time("그 상태에서 글 보내기", within: 10) { s.send(text: "이거 기억나?") }; XCTAssertEqual(s.messages.count, 90, "보내면 거슬러 불러온 말은 접는다")
    }
}
