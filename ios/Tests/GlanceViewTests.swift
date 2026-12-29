import ForUSCore
import SwiftUI
import UserNotifications
import XCTest
@testable import ForUS

/// 위젯 세 가지를 밝은 화면과 어두운 화면으로 그려 본다
@MainActor final class GlanceViewTests: XCTestCase {
    private let now = Calendar.current.date(bySettingHour: 14, minute: 0, second: 0, of: .now)!
    private func day(_ n: Int, _ h: Int = 0) -> Date { Calendar.current.date(bySettingHour: h, minute: 0, second: 0, of: Calendar.current.date(byAdding: .day, value: n, to: now)!)! }

    func testPictures() throws {
        let full = Glance(partner: "민호", me: .apricot, you: .lilac, start: day(-284), last: .init(text: "토요일 7시에 성수역에서 볼까?", at: now), plans: [.init(name: "성수역", when: When(at: day(2, 19), hasTime: true))])
        let long = Glance(partner: "우리집귀여운곰돌이", me: .sky, you: .lemon, start: day(-1284), last: .init(text: String(repeating: "오늘 네가 데리러 와 줘서 정말 고마웠어. ", count: 5), at: now), plans: [.init(name: "제주도 가족 여행 비행기 타러 가기", when: When(at: day(0, 19), hasTime: true))])
        let calm = Glance(partner: "민호", me: .navy, you: .charcoal, start: day(-284), last: .init(text: "토요일 7시에 성수역에서 볼까?", at: now))
        let new = Glance(partner: "민호", me: .mint, you: .lime, start: day(0))
        func card(_ w: CGFloat, _ h: CGFloat, _ v: some View) -> some View { v.padding(16).frame(width: w, height: h).background(Color.canvas, in: RoundedRectangle(cornerRadius: 24)) }
        for scheme in [ColorScheme.light, .dark] {
            let sheet = VStack(alignment: .leading, spacing: 14) {
                ForEach(Array([full, long, new, calm].enumerated()), id: \.offset) { _, g in
                    HStack(spacing: 14) { card(158, 158, GlanceSmall(glance: g, now: self.now)); card(338, 158, GlanceMedium(glance: g, now: self.now)); GlanceLock(glance: g, now: self.now).frame(width: 160, height: 72).foregroundStyle(.white).padding(10).background(Color.indigo) }
                }
                card(158, 158, GlanceEmpty())
            }
            .padding(20).background(Color.gray).environment(\.colorScheme, scheme)
            let r = ImageRenderer(content: sheet); r.scale = 2
            let a = XCTAttachment(image: try XCTUnwrap(r.uiImage)); a.name = "55-widget-\(scheme == .dark ? "dark" : "light")"; a.lifetime = .keepAlways; add(a)
        }
    }

    /// 앱, 위젯, 알림이 함께 쓰는 자리에 적고 읽는다
    func testSharedPlace() throws {
        let g = Glance(partner: "민호", me: .apricot, you: .lilac, start: day(-3), last: .init(text: "안녕", at: now))
        guard Glance.save(g) else { throw XCTSkip("앱 그룹 권한 없이 빌드했다") }
        XCTAssertEqual(Glance.load(), g); Glance.save(nil); XCTAssertNil(Glance.load())
    }

    /// 알림이 뜨기 직전에 상대의 이름을 적고, 위젯의 마지막 말을 바꾼다
    func testNotificationGetsThePartnersName() throws {
        guard Glance.save(Glance(partner: "민호", me: .apricot, you: .lilac, start: day(-3))) else { throw XCTSkip("앱 그룹 권한 없이 빌드했다") }
        defer { Glance.save(nil) }
        func arrive(_ kind: String, _ body: String) -> UNNotificationContent? {
            let c = UNMutableNotificationContent(); c.title = "ForUS"; c.body = body; c.userInfo = ["kind": kind]
            var out: UNNotificationContent?
            Service().didReceive(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil)) { out = $0 }
            return out
        }
        XCTAssertEqual(arrive("text", "집 도착했어")?.title, "민호"); XCTAssertEqual(Glance.load()?.last?.text, "집 도착했어")
        let plan = arrive("plan", "약속을 적었어요: 영화"); XCTAssertEqual(plan?.title, "민호"); XCTAssertEqual(plan?.body, "약속을 적었어요: 영화"); XCTAssertEqual(Glance.load()?.last?.text, "집 도착했어")
        Glance.save(nil); XCTAssertEqual(arrive("text", "안녕")?.title, "ForUS", "연결을 끊은 뒤에는 그대로 둔다")
    }
}
