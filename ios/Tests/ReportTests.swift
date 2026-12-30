import ForUSCore
import Observation
import SwiftUI
import XCTest
@testable import ForUS

/// 계절마다 모든 장면을 여러 시각으로 그려 한 장에 모은다
@MainActor final class ReportTests: XCTestCase {
    private var store: Store!
    private var terms: [Term] { [Term.at(.now)] + store.pastTerms }
    override func setUp() async throws { store = Demo.store(at: "chat", past: true) }

    private func attach(_ image: UIImage?, _ name: String) throws { let a = XCTAttachment(image: try XCTUnwrap(image)); a.name = name; a.lifetime = .keepAlways; add(a) }
    private func film(_ width: CGFloat, _ s: Stage, _ draw: @escaping (GraphicsContext) -> Void) -> some View {
        Canvas { g, _ in var g = g; g.scaleBy(x: width / Paint.W, y: width / Paint.W); draw(g) }.frame(width: width, height: width * s.H / Paint.W).clipped()
    }

    func testEverySlideOfEverySeason() async throws {
        XCTAssertEqual(Set(terms.map(\.season)).count, 4)
        for term in terms {
            var r = await Report.make(term, store); r.stage.H = 2341; r.stage.top = 330; r.stage.bottom = 2091
            let slides = Slide.all(r.recap, r.stage), s = r.stage, d = r.recap, ids = slides.map(\.id)
            print("ForUS \(term.id) \(d.count)개 \(ids) \(d.persona.name) \(d.topics.map { "\($0.label) \($0.n)" }) 밤 \(d.nights) 챙김 \(d.care) 답장 \(d.reply)")
            XCTAssertEqual(ids.first, "cover"); XCTAssertEqual(ids.last, "end")
            if term.to.timeIntervalSince(term.from) > 60 * 86400 { XCTAssertTrue(ids.contains("photo")); XCTAssertGreaterThan(ids.count, 5) } // 막 시작한 계절은 셀 것이 적다
            func at(_ x: Slide, _ t: Double) -> some View {
                let memo = Slide.Memo(); if x.question != nil && t > 2000 { memo.pick = true; memo.at = 1500 }
                return film(236, s) { x.draw($0, t, s, memo) }
            }
            let sheet = ImageRenderer(content: VStack(spacing: 6) { ForEach([900.0, 2500, 4000, 2e4], id: \.self) { t in HStack(spacing: 6) { ForEach(slides, id: \.id) { at($0, t) } } } }.background(Color.gray))
            sheet.scale = 1; try attach(sheet.uiImage, "50-\(term.season)-slides")
            let turns = ImageRenderer(content: HStack(spacing: 6) { ForEach([0.12, 0.3, 0.45, 0.6, 0.8], id: \.self) { p in
                self.film(236, s) { s.cross($0, p, 1) { slides[0].draw($0, 4200, s, .init()) } next: { slides[1].draw($0, 700, s, .init()) } }
            } }.background(Color.gray))
            turns.scale = 1; try attach(turns.uiImage, "51-\(term.season)-turns")
        }
    }

    /// 어두운 색을 골라도 모든 장면의 글자가 읽히는지 그려 본다
    func testDarkTints() async throws {
        for (me, you) in [(Tint.navy, Tint.apricot), (.navy, .charcoal)] {
            store.edit { $0.me.tint = me; $0.you.tint = you }
            for term in terms {
                var r = await Report.make(term, store); r.stage.H = 2341; r.stage.top = 330; r.stage.bottom = 2091
                let slides = Slide.all(r.recap, r.stage), s = r.stage
                let sheet = ImageRenderer(content: HStack(spacing: 6) { ForEach(slides, id: \.id) { x in
                    let memo = Slide.Memo(); let _ = x.question.map { _ in memo.pick = true; memo.at = 1500 }
                    self.film(300, s) { x.draw($0, 2e4, s, memo) }
                } }.background(Color.gray))
                sheet.scale = 1; try attach(sheet.uiImage, "56-\(you)-\(term.season)")
            }
        }
        let term = try XCTUnwrap(store.pastTerms.first), r = await Report.make(term, store)
        for f in Format.allCases where f != .polaroid || !r.pics.isEmpty { try attach(r.picture(f, partner: "민호", show: Set(Part.allCases), line: ""), "57-calm-\(f)") }
    }

    func testSharedPictureHidesNicknameAndWords() async throws {
        store.edit { $0.nick = "곰돌이" }
        let term = try XCTUnwrap(store.pastTerms.first), r = await Report.make(term, store), slides = Slide.all(r.recap, r.stage); XCTAssertEqual(r.stage.left.name, "곰돌이")
        for id in ["end", slides[1].id] { let image = try XCTUnwrap(r.picture(id, partner: "민호")); XCTAssertEqual(image.size.width * image.scale, 1080); XCTAssertEqual(image.size.height * image.scale, 1920); try attach(image, "52-share-\(id)") }
        for slide in slides where ["hello", "letter", "heart", "cover"].contains(slide.id) { XCTAssertFalse(slide.share, "대화가 담긴 장면은 따로 보내지 않는다") }
    }

    func testEveryKeepsake() async throws {
        let term = try XCTUnwrap(store.pastTerms.first); store.edit { $0.nick = "곰돌이" }
        func shoot(_ r: Report, _ name: String, _ show: Set<Part> = Set(Part.allCases), _ line: String = "") throws { for f in Format.allCases where f != .polaroid || !r.pics.isEmpty { try attach(r.picture(f, partner: "민호", show: show, line: line), "53-\(f)-\(name)") } }
        let plain = await Report.make(term, store), sent = plain.recap.photos.count; XCTAssertFalse(plain.pics.isEmpty); try shoot(plain, "all")
        let one = UIGraphicsImageRendererFormat(); one.scale = 1
        let tall = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 900), format: one).jpegData(withCompressionQuality: 0.8) { UIColor.systemTeal.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 600, height: 900)); UIColor.white.setFill(); $0.cgContext.fillEllipse(in: CGRect(x: 200, y: 300, width: 200, height: 200)) }
        store.add(print: tall, at: term.to.addingTimeInterval(-1))
        let own = await Report.make(term, store), first = try XCTUnwrap(own.pics.first)
        XCTAssertTrue(first.own); XCTAssertEqual(own.stage.photos.first?.size.height, 900); XCTAssertEqual(own.recap.photos.count, sent, "직접 올린 사진은 주고받은 사진으로 세지 않는다"); XCTAssertEqual(own.stage.notes.first?.date, "")
        try shoot(own, "own", [.topics, .stats], "올가을 제일 좋았던 하루였어")
        store.edit { $0.cover = plain.pics[1].id }; let moved = await Report.make(term, store); XCTAssertEqual(moved.pics.first?.id, plain.pics[1].id); XCTAssertEqual(moved.pics.count, own.pics.count)
        store.drop(print: first.id); let back = await Report.make(term, store); XCTAssertEqual(back.pics.map(\.id), plain.pics.map(\.id))
    }

    func testTodayOnly() async throws {
        let fresh = Demo.store(at: "chat"), r = await Report.make(Term.today(.now), fresh, today: true)
        XCTAssertEqual(r.stage.word, "오늘"); XCTAssertFalse(r.stage.range.contains("-"))
        for f in Format.allCases where f != .polaroid || !r.pics.isEmpty { try attach(r.picture(f, partner: "민호", show: [.topics, .moments, .stats], line: ""), "54-today-\(f)") }
    }

    /// 답을 고르면 화면에 알려야 투명한 답 단추가 걷히고 다음 장으로 넘길 수 있다
    func testAnswerReachesTheScreen() {
        let reel = Reel(), told = expectation(description: "화면에 알림")
        reel.start([Slide(id: "quiz", light: true, question: "누굴까?", say: "") { _, _, _, _ in }, Slide(id: "next", light: true, say: "") { _, _, _, _ in }])
        XCTAssertTrue(withObservationTracking { reel.waiting } onChange: { told.fulfill() })
        reel.pick(true); wait(for: [told], timeout: 1); XCTAssertFalse(reel.waiting)
        reel.go(1); XCTAssertFalse(reel.waiting); reel.go(0); XCTAssertTrue(reel.waiting, "되돌아가면 다시 묻는다")
    }

    func testBannerCanBePutAway() {
        guard let news = store.news else { return } // 계절이 바뀌고 두 주 동안만 뜬다
        store.edit { $0.shut = news.id }; XCTAssertNil(store.news)
    }
}
