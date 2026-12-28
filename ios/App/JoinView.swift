import ForUSCore
import SwiftUI

/// 가입 → 이름과 색 → 초대 코드
struct JoinView: View {
    @Environment(Store.self) private var store
    var body: some View {
        if !store.pair.signed { HelloView() } else if store.pair.me.name.isEmpty { NameView() } else { CodeView() }
    }
}

struct WideButton: View {
    var title: String, fill: Color = .field, text: Color = .ink, line = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).type(16.5, .bold).foregroundStyle(text).frame(maxWidth: .infinity).frame(height: 56)
                .background(fill, in: RoundedRectangle(cornerRadius: 19))
                .overlay { if line { RoundedRectangle(cornerRadius: 19).strokeBorder(Color.hairline, lineWidth: 1.5) } }
        }
        .buttonStyle(Press())
    }
}
struct Press: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.97 : 1).animation(.out(0.15), value: c.isPressed) }
}

private struct HelloView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var met = false
    @State private var closed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("ForUS").type(21, .heavy, -0.045).padding(.bottom, 8)
            Text("둘만의\n메신저").type(40, .heavy, -0.06)
            Text("얘기만 하세요.\n취향과 약속은 알아서 모아 둘게요.").type(16.5).foregroundStyle(Color.sub).lineSpacing(4).padding(.top, 12)
            Spacer(minLength: 0)
            WideButton(title: "Apple로 계속하기", fill: .ink, text: .canvas, action: sign)
            WideButton(title: "카카오로 계속하기", fill: Color(RGB(0xFEE500)), text: Color(RGB(0x191600)), action: sign).padding(.top, 8)
            WideButton(title: "Google로 계속하기", fill: .raised, line: true, action: sign).padding(.top, 8)
        }
        .padding(.horizontal, 24).padding(.top, 44).padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background { rings.accessibilityHidden(true) }
        .alert("아직 로그인할 수 없는 빌드예요", isPresented: $closed) {}
        .onAppear { withAnimation(calm ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 1.1)) { met = true } }
    }
    private func sign() { if Launch.canSignIn { store.edit { $0.signed = true } } else { closed = true } }

    /// 두 색이 양쪽에서 와서 만나면 우리 색이 된다
    private var rings: some View {
        ZStack {
            Circle().fill(tone.yours).frame(width: 285).offset(x: met ? -85.5 : -330)
            Circle().fill(tone.mine).frame(width: 285).offset(x: met ? 85.5 : 330)
            Circle().fill(tone.ours).frame(width: 285).offset(x: 85.5).mask { Circle().frame(width: 285).offset(x: -85.5) }.opacity(met ? 1 : 0)
        }
        .offset(y: 30)
    }
}

private struct NameView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @State private var name = ""
    @State private var tint = Tint.apricot
    @FocusState private var typing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("이름과 색을\n정해 주세요").type(40, .heavy, -0.06)
            Text("고른 색이 내 말풍선이 돼요.").type(16.5).foregroundStyle(Color.sub).padding(.top, 12)
            TextField("이름", text: $name).type(20, .bold).focused($typing).submitLabel(.done).autocorrectionDisabled()
                .padding(.horizontal, 20).frame(height: 60).background(Color.field, in: RoundedRectangle(cornerRadius: 19))
                .overlay { if typing { RoundedRectangle(cornerRadius: 19).strokeBorder(Color(tint.fill), lineWidth: 2.5) } }
                .padding(.top, 28).padding(.bottom, 26)
                .onChange(of: name) { if name.count > 10 { name = String(name.prefix(10)) } }
            Swatches(tint: $tint)
            Spacer(minLength: 12)
            WideButton(title: "다음", fill: .ink, text: .canvas) { store.introduce(name: trimmed, tint: tint) }
                .disabled(trimmed.isEmpty).opacity(trimmed.isEmpty ? 0.3 : 1)
        }
        .padding(.horizontal, 24).padding(.top, 44).padding(.bottom, 12)
    }
    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// 여섯 가지 색. 가입할 때와 내 프로필에서 쓴다
struct Swatches: View {
    @Binding var tint: Tint
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Tint.allCases, id: \.self) { t in
                Button { tint = t } label: {
                    VStack(spacing: 7) {
                        Circle().fill(Color(t.fill)).frame(width: 44).padding(5)
                            .overlay { if t == tint { Circle().strokeBorder(Color.ink, lineWidth: 2.5) } }
                        Text(t.name).type(13, t == tint ? .extrabold : .semibold).foregroundStyle(t == tint ? Color.ink : .sub)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain).accessibilityAddTraits(t == tint ? .isSelected : [])
            }
        }
    }
}

private struct CodeView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @State private var mine: String?
    @State private var typed = ""
    @State private var note = ""
    @State private var copied = false
    @State private var busy = false
    @FocusState private var typing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 키보드가 올라오면 그림과 복사 단추를 접어서 제목과 숫자가 잘리지 않게 한다
            if !typing { Rings(waiting: true).frame(width: 132).padding(.bottom, 26) }
            Text("연인에게\n이 코드를 보내세요").type(40, .heavy, -0.06).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 0) {
                ForEach(Array((mine ?? "······").enumerated()), id: \.offset) { i, n in
                    if i > 0 { Spacer(minLength: 0) }
                    Text(String(n)).type(54, .heavy, 0).monospacedDigit().foregroundStyle(mine == nil ? Color.sub.opacity(0.4) : .ink)
                }
            }
            .padding(.top, 24).accessibilityElement(children: .ignore).accessibilityLabel(mine.map { "내 초대 코드 \($0)" } ?? "코드를 만드는 중")
            if !typing { Button(copied ? "복사했어요" : "코드 복사") { UIPasteboard.general.string = mine; copied = true }
                .buttonStyle(.plain).type(14.5, .bold).foregroundStyle(Color.on)
                .padding(.horizontal, 17).frame(height: 40).background(tone.mine, in: RoundedRectangle(cornerRadius: 14)).padding(.top, 14)
                .disabled(mine == nil) }
            Spacer(minLength: 12)
            Text("코드를 받았다면").type(16, .bold)
            cells.padding(.top, 14)
            Text(note).type(14.5).lineSpacing(3).frame(maxWidth: .infinity, minHeight: 46, alignment: .topLeading).padding(.top, 12)
        }
        .padding(.horizontal, 24).padding(.top, 20)
        .contentShape(Rectangle()).onTapGesture { typing = false }.animation(.out(0.2), value: typing)
        .task { while mine == nil && !Task.isCancelled { do { mine = try await store.invite() } catch { note = Self.say(error); try? await Task.sleep(for: .seconds(3)) } } }
    }

    private var cells: some View {
        HStack(spacing: 8) {
            ForEach(0..<6, id: \.self) { i in
                Text(i < typed.count ? String(Array(typed)[i]) : "").type(26, .extrabold, 0).monospacedDigit()
                    .frame(maxWidth: .infinity).frame(height: 60).background(Color.field, in: RoundedRectangle(cornerRadius: 17))
                    .overlay { if typing && i == min(5, typed.count) { RoundedRectangle(cornerRadius: 17).strokeBorder(tone.mine, lineWidth: 2.5) } }
            }
        }
        .accessibilityHidden(true)
        .overlay {
            TextField("", text: $typed).keyboardType(.numberPad).textContentType(.oneTimeCode).focused($typing)
                .foregroundStyle(.clear).tint(.clear).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle()).onTapGesture { typing = true }
                .accessibilityLabel("받은 코드 6자리")
        }
        .onChange(of: typed) {
            let only = String(typed.filter { $0.isASCII && $0.isNumber }.prefix(6))
            if only != typed { typed = only; return }
            if !typed.isEmpty { note = "" }
            if typed.count == 6 && !busy { Task { await enter() } }
        }
    }
    private func enter() async {
        busy = true; defer { busy = false }
        do { try await store.accept(typed) } catch { note = Self.say(error); typed = "" }
    }
    private static func say(_ e: Error) -> String {
        switch e as? RelayError {
        case .notFound: "코드가 맞지 않아요. 상대 화면의 숫자를 다시 확인해 주세요."
        case .own: "내 코드예요. 상대에게 받은 코드를 넣어 주세요."
        case .tooMany: "여러 번 틀렸어요. 한 시간 뒤에 다시 넣어 주세요."
        case .alreadyLinked: "이미 연결됐어요. 잠시만 기다려 주세요."
        default: "연결이 끊겼어요. 인터넷을 확인해 주세요."
        }
    }
}
