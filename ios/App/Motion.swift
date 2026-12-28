import SwiftUI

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
