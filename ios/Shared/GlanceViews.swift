import ForUSCore
import SwiftUI
import WidgetKit

/// 홈 화면과 잠금 화면의 위젯 그림. 앱의 검사에서도 그려 볼 수 있게 여기에 둔다
struct GlanceSmall: View {
    var glance: Glance, now: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rings().frame(width: 62)
            Spacer(minLength: 6)
            Text("\(glance.days(now))일째").type(27, .heavy, -0.055).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            GlanceLine(glance: glance, now: now).padding(.top, 3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).foregroundStyle(Color.ink).toned(glance)
    }
}
/// 약속이 있으면 약속을, 없으면 상대의 마지막 말을 두 줄까지
private struct GlanceLine: View {
    var glance: Glance, now: Date
    var body: some View {
        Group {
            if let last = glance.last { Text(last.text).privacySensitive() } else if let p = glance.next(now) { Text(GlanceSay.plan(p, now)) } else { Text("\(Remember.josa(glance.partner, "과", "와")) 함께") }
        }
        .type(13.5, .semibold).foregroundStyle(Color.sub).lineLimit(2).multilineTextAlignment(.leading)
    }
}

struct GlanceMedium: View {
    var glance: Glance, now: Date
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let tone = Tone(me: glance.me, you: glance.you, dark: scheme == .dark)
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                Rings().frame(width: 62)
                Spacer(minLength: 6)
                Text("\(glance.days(now))일째").type(27, .heavy, -0.055).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                Text(glance.partner).type(13.5, .semibold).foregroundStyle(Color.sub).lineLimit(1).padding(.top, 3)
            }
            .frame(width: 104, alignment: .leading)
            VStack(alignment: .leading, spacing: 8) {
                Spacer(minLength: 0)
                Text(glance.last?.text ?? "아직 받은 말이 없어요").type(14.5).lineSpacing(2).lineLimit(3).foregroundStyle(tone.yourInk).privacySensitive()
                    .padding(.horizontal, 13).padding(.vertical, 9).background(tone.yours, in: UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 17, bottomTrailingRadius: 17, topTrailingRadius: 17))
                if let p = glance.next(now) {
                    HStack(spacing: 7) { Circle().fill(tone.ours).frame(width: 9, height: 9); Text(GlanceSay.plan(p, now)).type(13.5, .semibold).lineLimit(1) }.padding(.leading, 2)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(Color.ink).toned(glance)
    }
}

/// 잠금 화면. 색은 시계에 맞춰 iOS 가 정한다
struct GlanceLock: View {
    var glance: Glance, now: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("\(glance.days(now))일째").type(17, .heavy, -0.04).monospacedDigit().widgetAccentable()
            if let last = glance.last { Text(last.text).type(13.5, .semibold).lineLimit(glance.next(now) == nil ? 2 : 1).privacySensitive() }
            if let p = glance.next(now) { Text(GlanceSay.plan(p, now)).type(13.5, .semibold).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// 아직 이어지지 않았을 때
struct GlanceEmpty: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { Rings(waiting: true).frame(width: 62); Text("앱에서\n연결하면 보여요").type(14.5, .semibold).foregroundStyle(Color.sub) }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

enum GlanceSay {
    static func plan(_ p: Glance.Coming, _ now: Date) -> String {
        let left = Say.left(p.when.at, now: now), day = left == 0 ? "오늘" : left == 1 ? "내일" : left < 7 ? Say.weekday(p.when.at) : Say.short(p.when.at)
        return [day, p.when.hasTime ? Say.clock(p.when.at) : nil, p.name].compactMap { $0 }.joined(separator: " ")
    }
}
private struct Toned: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var glance: Glance
    func body(content: Content) -> some View { content.environment(\.tone, Tone(me: glance.me, you: glance.you, dark: scheme == .dark)) }
}
private extension View { func toned(_ g: Glance) -> some View { modifier(Toned(glance: g)) } }
