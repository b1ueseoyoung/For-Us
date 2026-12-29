import ForUSCore
import SwiftUI

/// 설정. 내 프로필의 맨 아래 줄에서 들어간다
struct SettingsView: View {
    private enum Ask: String, Identifiable {
        case logout = "로그아웃", unlink = "연결 끊기", erase = "계정 삭제"
        var id: String { rawValue }
        func say(_ partner: String) -> String {
            switch self {
            case .logout: "대화는 이 휴대폰에 남아 있어요. 다시 로그인하면 이어져요."
            case .unlink: "이 휴대폰의 대화와 사진, 기억함이 모두 지워지고 되돌릴 수 없어요. \(partner) 휴대폰에 있는 대화는 지워지지 않아요."
            case .erase: "계정과 이 휴대폰의 대화, 사진, 기억함이 모두 지워지고 되돌릴 수 없어요. 구독은 App Store에서 따로 해지해야 해요."
            }
        }
    }
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @State private var asking: Ask?
    @State private var consent = false
    @State private var busy = false
    @State private var failed = false
    var open: (Page) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if store.thinks {
                    Panel {
                        Row(title: "AI로 정리하기", note: note) {
                            Toggle("AI로 정리하기", isOn: Binding { store.pair.ai == true } set: { on in if on { consent = true } else { store.edit { $0.ai = false } } }).labelsHidden().tint(tone.oursDeep)
                        }
                    }
                }
                Panel {
                    if store.shop != nil { line("ForUS Pro", store.plus.until == nil ? "" : "구독 중") { open(.pro) }; Rule() }
                    line("개인정보 처리방침") { open(.privacy) }
                }
                Panel {
                    if store.door != nil { button(.logout); Rule() }
                    button(.unlink)
                    if store.door != nil { Rule(); button(.erase) }
                }
                .disabled(busy).opacity(busy ? 0.5 : 1)
            }
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 56)
        }
        .scrollIndicators(.hidden).page("설정").overlay { if busy { ProgressView() } }
        .task { await store.count() }
        .sheet(isPresented: $consent) { ConsentSheet { yes in store.edit { $0.ai = yes }; consent = false } }
        .alert(asking?.rawValue ?? "", isPresented: Binding { asking != nil } set: { if !$0 { asking = nil } }, presenting: asking) { a in
            Button(a.rawValue, role: .destructive) { run(a) }
            Button("취소", role: .cancel) {}
        } message: { Text($0.say(store.partner)) }
        .alert("지금은 할 수 없어요. 인터넷을 확인하고 다시 해 주세요.", isPresented: $failed) {}
    }
    private var note: String {
        if store.pair.ai != true { return "꺼 두면 이 휴대폰 안에서만 정리해요" }
        if store.plus.until != nil { return "구독 중이라 마음껏 쓸 수 있어요" }
        return store.plus.left.map { "이번 달 \($0)번 남았어요" } ?? "고른 메시지만 Google AI로 보내요"
    }
    private func line(_ title: String, _ side: String = "", _ go: @escaping () -> Void) -> some View {
        Button(action: go) { Row(title: title) { HStack(spacing: 6) { Text(side); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)) }.foregroundStyle(Color.sub) } }.buttonStyle(.plain)
    }
    private func button(_ a: Ask) -> some View { Button { asking = a } label: { Row(title: a.rawValue) { EmptyView() } }.buttonStyle(.plain) }
    private func run(_ a: Ask) {
        busy = true
        Task {
            defer { busy = false }
            do {
                switch a {
                case .logout: await store.logout()
                case .unlink: try await store.unlink()
                case .erase: try await store.erase()
                }
            } catch { failed = true }
        }
    }
}

/// AI 로 보내도 되는지 묻는다. 처음 ✦ 기억하기를 누를 때와, 설정에서 켤 때 뜬다
struct ConsentSheet: View {
    var done: (Bool) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("AI로 정리할까요?").type(23, .extrabold, -0.05)
            Text("선택한 메시지만 일회성 분석되며 서버 저장 및 AI 학습에 사용되지 않습니다.").type(16, .semibold).lineSpacing(4).padding(.top, 10)
            VStack(alignment: .leading, spacing: 9) {
                point("고른 메시지 하나만 Google LLC(미국)의 AI로 보내요. 나머지 대화는 보내지 않아요.")
                point("전화번호, 계좌번호, 카드번호, 주민등록번호, 상세 주소는 가리고 보내요.")
                point("Google은 부정 사용을 막으려고 보낸 내용을 최대 55일 동안 보관할 수 있어요.")
                point("동의하지 않아도 이 휴대폰 안에서 정리해 드려요. 설정에서 언제든 바꿀 수 있어요.")
            }
            .padding(.top, 16).padding(.bottom, 22)
            WideButton(title: "동의하고 AI로 정리하기", fill: .ink, text: .canvas) { done(true) }
            WideButton(title: "AI 없이 정리하기") { done(false) }.padding(.top, 8)
        }
        .padding(.horizontal, 4).sheetStyle()
    }
    private func point(_ s: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) { Text("·").accessibilityHidden(true); Text(s).lineSpacing(3).fixedSize(horizontal: false, vertical: true) }.type(14.5).foregroundStyle(Color.sub)
    }
}

/// 구독
struct ProView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @State private var offers: [Offer]?
    @State private var pick: String?
    @State private var busy = false
    @State private var says: String?
    var open: (Page) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Rings().frame(width: 104).padding(.bottom, 22)
                Text("한 사람만 구독하면\n둘 다 쓸 수 있어요").type(30, .heavy, -0.055)
                Text("AI로 정리하기를 횟수 제한 없이 써요. 구독하지 않으면 한 사람이 한 달에 30번까지 쓸 수 있어요.").type(16).lineSpacing(4).foregroundStyle(Color.sub).padding(.top, 12).padding(.bottom, 28)
                if let until = store.plus.until {
                    Panel { Row(title: "구독 중") { Text(until == .distantFuture ? "" : "\(Say.full(until))까지").foregroundStyle(Color.sub) } }
                } else if let offers {
                    if offers.isEmpty { Text("지금은 가격을 불러올 수 없어요.").type(15).foregroundStyle(Color.sub) } else {
                        ForEach(offers) { o in choice(o).padding(.bottom, 8) }
                        WideButton(title: "구독하기", fill: .ink, text: .canvas) { act { try await store.shop?.buy(pick ?? "") } none: { nil } }.padding(.top, 10)
                        Text("구독은 자동으로 이어지고, 기간이 끝나기 24시간 전까지 App Store 계정에서 해지할 수 있어요.").type(13).lineSpacing(3).foregroundStyle(Color.sub).padding(.top, 14)
                    }
                } else { ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40) }
                HStack(spacing: 18) {
                    Button("구독 복원") { act { try await store.shop?.restore() } none: { "복원할 구독이 없어요." } }
                    Link("이용약관", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    Button("개인정보 처리방침") { open(.privacy) }
                }
                .buttonStyle(.plain).type(14, .semibold).foregroundStyle(Color.sub).padding(.top, 22)
            }
            .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 56).disabled(busy)
        }
        .scrollIndicators(.hidden).page("ForUS Pro").overlay { if busy { ProgressView() } }
        .task { offers = (try? await store.shop?.offers()) ?? []; pick = offers?.last?.id }
        .alert(says ?? "", isPresented: Binding { says != nil } set: { if !$0 { says = nil } }) {}
    }
    private func choice(_ o: Offer) -> some View {
        Button { pick = o.id } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) { Text(o.name).type(17, .bold); if let n = o.note { Text(n).type(13.5).foregroundStyle(Color.sub) } }
                Spacer()
                Text(o.price).type(17, .extrabold).monospacedDigit()
            }
            .padding(.horizontal, 18).frame(height: 68).background(Color.field, in: RoundedRectangle(cornerRadius: 19))
            .overlay { if o.id == pick { RoundedRectangle(cornerRadius: 19).strokeBorder(tone.oursDeep, lineWidth: 2.5) } }.contentShape(Rectangle())
        }
        .buttonStyle(Press()).accessibilityAddTraits(o.id == pick ? .isSelected : [])
    }
    private func act(_ work: @escaping () async throws -> Date?, none: @escaping () -> String?) {
        busy = true
        Task {
            defer { busy = false }
            do { if let until = try await work() { withAnimation(.out(0.25)) { store.bought(until: until) } } else { says = none() } } catch { says = "App Store에 연결하지 못했어요. 잠시 뒤에 다시 해 주세요." }
        }
    }
}

/// 개인정보 처리방침. legal/privacy.md 를 그대로 보여 준다
struct PrivacyView: View {
    private static let lines: [String] = Bundle.main.url(forResource: "privacy", withExtension: "md").flatMap { try? String(contentsOf: $0, encoding: .utf8) }?.split(whereSeparator: \.isNewline).map(String.init) ?? []
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(Self.lines.enumerated()), id: \.offset) { _, l in
                    if l.hasPrefix("# ") { Text(l.dropFirst(2)).type(27, .heavy, -0.055).padding(.bottom, 6) } else if l.hasPrefix("## ") {
                        Text(l.dropFirst(3)).type(18, .extrabold, -0.04).padding(.top, 28).padding(.bottom, 8).accessibilityAddTraits(.isHeader)
                    } else if l.hasPrefix("- ") {
                        HStack(alignment: .firstTextBaseline, spacing: 8) { Text("·").accessibilityHidden(true); Text(l.dropFirst(2)).lineSpacing(4) }.type(15).foregroundStyle(Color.sub).padding(.bottom, 7)
                    } else { Text(l).type(15).lineSpacing(4).foregroundStyle(Color.sub).padding(.bottom, 8) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 56)
        }
        .scrollIndicators(.hidden).page("개인정보 처리방침")
    }
}
