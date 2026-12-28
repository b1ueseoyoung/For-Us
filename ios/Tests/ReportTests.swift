import ForUSCore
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

    func testSharedPictureHidesNicknameAndWords() async throws {
        store.edit { $0.nick = "곰돌이" }
        let term = try XCTUnwrap(store.pastTerms.first), r = await Report.make(term, store), slides = Slide.all(r.recap, r.stage); XCTAssertEqual(r.stage.left.name, "곰돌이")
        for id in ["end", slides[1].id] { let image = try XCTUnwrap(r.picture(id, partner: "민호")); XCTAssertEqual(image.size.width * image.scale, 1080); XCTAssertEqual(image.size.height * image.scale, 1920); try attach(image, "52-share-\(id)") }
        for slide in slides where ["hello", "letter", "heart", "cover"].contains(slide.id) { XCTAssertFalse(slide.share, "대화가 담긴 장면은 따로 보내지 않는다") }
    }

    func testBannerCanBePutAway() {
        guard let news = store.news else { return } // 계절이 바뀌고 두 주 동안만 뜬다
        store.edit { $0.shut = news.id }; XCTAssertNil(store.news)
    }
}
