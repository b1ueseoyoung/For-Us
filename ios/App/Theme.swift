import ForUSCore
import SwiftUI

extension Color {
    init(_ c: RGB) { self.init(.sRGB, red: c.r, green: c.g, blue: c.b) }
    private init(light: UIColor, dark: UIColor) { self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light }) }
    private static func solid(_ hex: UInt32) -> UIColor { let c = RGB(hex); return UIColor(red: c.r, green: c.g, blue: c.b, alpha: 1) }

    static let canvas = Color(light: .white, dark: .black)
    static let field = Color(light: solid(0xF3F3F1), dark: solid(0x1C1C1E))
    static let ink = Color(light: solid(0x15161A), dark: solid(0xF5F5F7))
    static let sub = Color(light: solid(0x74767C), dark: solid(0x97999F))
    static let raised = Color(light: .white, dark: solid(0x29292C))
    static let sheet = Color(light: .white, dark: solid(0x141416))
    static let paper = Color(light: solid(0xFBFAF5), dark: solid(0x26262A))
    static let hairline = Color(light: solid(0x15161A).withAlphaComponent(0.09), dark: .white.withAlphaComponent(0.11))
    /// 두 사람의 색 위에 놓는 글자. 화면 모드와 상관없이 어둡다
    static let on = Color(RGB(0x15161A))
}

/// 이 폰에서 본 두 사람의 색과, 둘이 만난 우리 색
struct Tone: Equatable {
    var mine, yours, ours, oursDeep: Color
    init(me: Tint, you: Tint, dark: Bool) {
        let mix = Tint.ours(me, you)
        mine = Color(me.fill); yours = Color(you.fill); ours = Color(mix.fill)
        oursDeep = Color(dark ? mix.fill : mix.deep)
    }
    func bubble(_ isMine: Bool) -> Color { isMine ? mine : yours }
}

extension EnvironmentValues {
    @Entry var tone = Tone(me: .apricot, you: .lilac, dark: false)
    /// 리포트에 가려져 있는 동안 뒤의 움직임을 멈춘다
    @Entry var covered = false
}

enum Suite: String { case medium = "Medium", semibold = "SemiBold", bold = "Bold", extrabold = "ExtraBold", heavy = "Heavy" }

extension View {
    /// 시제품의 글꼴 단위 그대로: 크기, 굵기, 자간(em)
    func type(_ size: CGFloat, _ weight: Suite = .medium, _ em: CGFloat = -0.02) -> some View {
        font(.custom("SUITE-\(weight.rawValue)", size: size, relativeTo: .body)).tracking(size * em)
    }
}

extension Animation {
    /// 기획서의 스프링. 전송과 꾹 누르기가 함께 쓴다
    static var forus: Animation { .spring(response: 0.32, dampingFraction: 0.78).speed(Launch.speed) }
    static func out(_ seconds: Double) -> Animation { .easeOut(duration: seconds).speed(Launch.speed) }
}

@MainActor enum Haptic {
    private static let light = UIImpactFeedbackGenerator(style: .light), medium = UIImpactFeedbackGenerator(style: .medium)
    static func send() { light.impactOccurred() }
    static func lift() { medium.impactOccurred() }
}

/// 두 사람의 색이 겹치면 우리 색이 된다. 로고와 가입 화면에서 같은 그림을 쓴다
struct Rings: View {
    @Environment(\.tone) private var tone
    var waiting = false
    var body: some View {
        Canvas { g, size in
            let k = size.width / 160
            let l = Path(ellipseIn: CGRect(x: 0, y: 0, width: 100 * k, height: 100 * k)), r = Path(ellipseIn: CGRect(x: 60 * k, y: 0, width: 100 * k, height: 100 * k))
            if waiting { g.stroke(Path(ellipseIn: CGRect(x: k, y: k, width: 98 * k, height: 98 * k)), with: .color(.sub), style: .init(lineWidth: 1.6 * k, dash: [5 * k, 5 * k])) } else { g.fill(l, with: .color(tone.yours)) }
            g.fill(r, with: .color(tone.mine))
            if !waiting { g.fill(l.intersection(r), with: .color(tone.ours)) }
        }
        .aspectRatio(1.6, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

struct Avatar: View {
    var name: String, color: Color, size: CGFloat
    var body: some View {
        Text(name.prefix(1)).type(size * 0.4, .extrabold).foregroundStyle(Color.on)
            .frame(width: size, height: size).background(color, in: Circle()).accessibilityHidden(true)
    }
}

/// 날짜와 시간을 화면에 적는 말
enum Say {
    private static func make(_ f: String) -> DateFormatter { let d = DateFormatter(); d.locale = Locale(identifier: "ko_KR"); d.dateFormat = f; return d }
    private static let clockF = make("a h:mm"), dayF = make("M월 d일 EEEE"), shortF = make("M월 d일"), weekF = make("EEEE"), week1F = make("EEE"), fullF = make("yyyy년 M월 d일")
    static func clock(_ d: Date) -> String { clockF.string(from: d) }
    static func day(_ d: Date) -> String { dayF.string(from: d) }
    static func short(_ d: Date) -> String { shortF.string(from: d) }
    static func weekday(_ d: Date) -> String { weekF.string(from: d) }
    static func week1(_ d: Date) -> String { week1F.string(from: d) }
    static func full(_ d: Date) -> String { fullF.string(from: d) }
    static func soon(_ days: Int) -> String { days == 0 ? "오늘" : "\(days)일 남음" }
    static func left(_ d: Date, now: Date = .now) -> Int { Dates.count(from: now, to: d) - 1 }
    static func title(_ d: Date) -> String {
        switch left(d) {
        case 0: "오늘, " + day(d)
        case -1: "어제, " + day(d)
        default: day(d)
        }
    }
    static func stamp(_ d: Date) -> String {
        switch left(d) {
        case 0: "오늘"
        case -1: "어제"
        case -6 ..< -1: weekday(d)
        default: day(d)
        }
    }
}
