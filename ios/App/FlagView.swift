import ForUSCore
import SwiftUI

/// 신고. 고른 말이 있으면 그 말과 함께, 없으면 이유만 보낸다. done 이 참이면 연결도 끊는다
struct FlagSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @State private var why: Flag?
    @State private var sent = false
    @State private var busy = false
    @State private var failed = false
    @State private var leaving = false
    var message: Message? = nil
    var done: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { if sent { thanks } else { ask } }
            .padding(.horizontal, 4).sheetStyle()
            .alert("지금은 보낼 수 없어요. 잠시 뒤에 다시 해 볼까요?", isPresented: $failed) {}
            .alert("연결 끊기", isPresented: $leaving) {
                Button("연결 끊기", role: .destructive) { done(true) }
                Button("취소", role: .cancel) {}
            } message: { Text(store.farewell) }
    }
    private var what: String {
        guard let message else { return "고른 이유를 운영자에게 보내요. 대화는 보내지 않아요." }
        return message.isPhoto ? "고른 이유와 사진을 받은 때를 운영자에게 보내요. 사진은 보내지 않아요." : "고른 이유와 이 메시지 하나를 운영자에게 보내요. 나머지 대화는 보내지 않아요."
    }
    @ViewBuilder private var ask: some View {
        Text("어떤 점이 불편했어요?").type(23, .extrabold, -0.05)
        Text("\(what) \(store.partner)에게는 알리지 않고, 90일 뒤에 지워요.").type(16).lineSpacing(4).foregroundStyle(Color.sub).padding(.top, 10).padding(.bottom, 18)
        Panel {
            ForEach(Flag.allCases, id: \.self) { f in
                if f != Flag.allCases.first { Rule() }
                Button { why = f } label: { Row(title: f.say) { Image(systemName: "checkmark").font(.system(size: 16, weight: .bold)).foregroundStyle(tone.oursDeep).opacity(why == f ? 1 : 0) } }
                    .buttonStyle(.plain).accessibilityAddTraits(why == f ? .isSelected : [])
            }
        }
        WideButton(title: "신고하기", fill: .ink, text: .canvas, action: send).disabled(why == nil || busy).opacity(why == nil || busy ? 0.35 : 1).padding(.top, 18)
    }
    @ViewBuilder private var thanks: some View {
        Text("신고를 받았어요").type(23, .extrabold, -0.05)
        Text("더 얘기하고 싶지 않으면 연결을 끊을 수 있어요. 끊으면 서로 메시지를 보낼 수 없어요.").type(16).lineSpacing(4).foregroundStyle(Color.sub).padding(.top, 10)
        if why == .threat || why == .sexual { Text("급할 때는 경찰 112나 여성긴급전화 1366에서 도와줘요.").type(16).lineSpacing(4).foregroundStyle(Color.sub).padding(.top, 10) }
        WideButton(title: "확인", fill: .ink, text: .canvas) { done(false) }.padding(.top, 22)
        WideButton(title: "연결 끊기") { leaving = true }.padding(.top, 8)
    }
    private func send() {
        guard let why else { return }
        busy = true
        Task {
            defer { busy = false }
            do { try await store.flag(why, message); withAnimation(.out(0.2)) { sent = true } } catch { failed = true }
        }
    }
}

private extension Flag {
    var say: String {
        switch self {
        case .threat: "협박하거나 괴롭혀요"
        case .sexual: "원하지 않는 성적인 말이나 사진을 보내요"
        case .scam: "돈이나 개인정보를 요구해요"
        case .other: "다른 이유예요"
        }
    }
}
