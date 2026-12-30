import ForUSCore
import SwiftUI
import UIKit

/// 화면과 글자. 고르는 대로 위의 대화가 바뀐다
struct LookView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    private static let names = ["가장 작게", "작게", "보통", "조금 크게", "크게", "더 크게", "가장 크게"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                sample
                Panel {
                    Row(title: "대화 글자 크기", note: "대화와 입력칸에만 적용돼요") { Text(name).foregroundStyle(Color.sub) }
                    HStack(spacing: 14) {
                        Text("가").type(14, .semibold).accessibilityHidden(true)
                        Slider(value: Binding { Double(store.prefs.size) } set: { v in let n = Int(v.rounded()); if n != store.prefs.size { store.prefer { $0.size = n } } }, in: -2...4, step: 1)
                            .tint(tone.oursDeep).accessibilityLabel("대화 글자 크기").accessibilityValue(name)
                        Text("가").type(25, .semibold).accessibilityHidden(true)
                    }
                    .padding(.horizontal, 17).padding(.bottom, 14)
                }
                Panel {
                    ForEach(Store.Prefs.Shade.allCases, id: \.self) { s in
                        if s != .phone { Rule() }
                        Button { store.prefer { $0.shade = s } } label: {
                            Row(title: s.name) { if s == store.prefs.shade { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(tone.oursDeep).accessibilityHidden(true) } }
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(s == store.prefs.shade ? .isSelected : [])
                    }
                }
            }
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 56)
        }
        .scrollIndicators(.hidden).page("화면과 글자").sensoryFeedback(.selection, trigger: store.prefs.size)
    }
    private var name: String { Self.names[min(max(store.prefs.size + 2, 0), 6)] }

    /// 가장 크게 해도 넘치지 않는 높이로 고정해서, 아래의 막대가 손가락 밑에서 움직이지 않게 한다
    private var sample: some View {
        VStack(spacing: 14) {
            said("토요일에 뭐 할까?", mine: false); said("우동 먹으러 가자", mine: true)
        }
        .chatSize().frame(maxWidth: .infinity).frame(height: 216).accessibilityHidden(true)
    }
    private func said(_ text: String, mine: Bool) -> some View {
        BubbleText(text: text, mine: mine).background(tone.bubble(mine), in: BubbleShape(mine: mine, first: true)).frame(maxWidth: 300, alignment: mine ? .trailing : .leading)
            .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
    }
}

extension Store.Prefs.Shade {
    var name: String {
        switch self {
        case .phone: "아이폰 설정대로"
        case .light: "밝게"
        case .dark: "어둡게"
        }
    }
    var style: UIUserInterfaceStyle {
        switch self {
        case .phone: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
    /// 시트와 공유 창까지 함께 바뀌도록 창에 적는다
    @MainActor func paint() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes { scene.windows.forEach { $0.overrideUserInterfaceStyle = style } }
    }
}

extension View {
    /// 설정에서 고른 대화 글자 크기를 아이폰의 글자 크기에 더한다
    func chatSize() -> some View { modifier(ChatSize()) }
}
private struct ChatSize: ViewModifier {
    @Environment(Store.self) private var store
    @Environment(\.dynamicTypeSize) private var phone
    func body(content: Content) -> some View { content.dynamicTypeSize(phone.moved(store.prefs.size)) }
}
extension DynamicTypeSize {
    func moved(_ steps: Int) -> DynamicTypeSize {
        let all = Self.allCases, i = all.firstIndex(of: self) ?? 3
        return all[min(max(i + steps, 0), all.count - 1)]
    }
}
