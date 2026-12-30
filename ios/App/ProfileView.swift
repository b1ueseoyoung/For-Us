import ForUSCore
import SwiftUI

/// 옆에서 밀려 들어오는 화면
enum Page: Hashable { case me, partner, us, past, memo(aboutMe: Bool), settings, look, pro, privacy, terms }

extension View {
    /// 밀려 들어온 화면의 위쪽 제목
    func page(_ title: String) -> some View {
        navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .principal) { Text(title).type(18, .extrabold, -0.04).foregroundStyle(Color.ink) } }
            .background(Color.canvas.ignoresSafeArea()).foregroundStyle(Color.ink)
    }
    /// 아래에서 올라오는 시트. 내용만큼만 올라온다
    func sheetStyle() -> some View { modifier(SheetStyle()) }
}
private struct SheetStyle: ViewModifier {
    @State private var height: CGFloat = 320
    func body(content: Content) -> some View {
        content.padding(.horizontal, 16).padding(.top, 28).padding(.bottom, 12).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .foregroundStyle(Color.ink).presentationDetents([.height(height)]).presentationCornerRadius(28).presentationBackground(Color.sheet)
    }
}

/// 회색 판 하나에 모아 둔 줄들
struct Panel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View { VStack(spacing: 0) { content }.background(Color.field, in: RoundedRectangle(cornerRadius: 24)) }
}
struct Rule: View { var body: some View { Color.hairline.frame(height: 1) } }
struct Row<Control: View>: View {
    var title: String, note: String? = nil
    @ViewBuilder var control: Control
    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) { Text(title).type(16, .semibold); if let note { Text(note).type(13).foregroundStyle(Color.sub).monospacedDigit() } }
            Spacer(minLength: 0)
            control.type(16).monospacedDigit()
        }
        .padding(.horizontal, 17).padding(.vertical, 8).frame(minHeight: 56).contentShape(Rectangle())
    }
}
/// 줄 오른쪽에 바로 적는 칸
struct RowField: View {
    var title: String, hint: String, most: Int
    @Binding var text: String
    var body: some View {
        TextField(title, text: $text, prompt: Text(hint).foregroundStyle(Color.sub)).multilineTextAlignment(.trailing).submitLabel(.done).autocorrectionDisabled().frame(minHeight: 40)
            .accessibilityLabel(title) // 안내 글이 따로 있으면 제목을 읽어 주지 않는다
            .onChange(of: text) { if text.count > most { text = String(text.prefix(most)) } }
    }
}
private func head(_ text: String) -> some View { Text(text).type(20, .extrabold, -0.045).padding(.top, 30).padding(.bottom, 12).padding(.horizontal, 2).accessibilityAddTraits(.isHeader) }

/// 날짜 하나를 고르는 시트
struct DaySheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var day: Date
    private var title: String, range: ClosedRange<Date>, clear: (() -> Void)?, done: (Date) -> Void
    init(title: String, day: Date, range: ClosedRange<Date>, clear: (() -> Void)? = nil, done: @escaping (Date) -> Void) {
        _day = State(initialValue: min(max(day, range.lowerBound), range.upperBound)); self.title = title; self.range = range; self.clear = clear; self.done = done
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).type(23, .extrabold, -0.05).padding(.horizontal, 4)
            DatePicker(title, selection: $day, in: range, displayedComponents: .date).datePickerStyle(.wheel).labelsHidden().environment(\.locale, Locale(identifier: "ko_KR")).frame(maxWidth: .infinity)
            WideButton(title: "저장", fill: .ink, text: .canvas) { done(Calendar.current.startOfDay(for: day)); dismiss() }
            if let clear { WideButton(title: "지우기") { clear(); dismiss() } }
        }
        .sheetStyle()
    }
    static let past = Calendar.current.date(from: DateComponents(year: 1930))!
}

/// 내 프로필
struct MeView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @State private var name = ""
    @State private var line = ""
    @State private var picking = false
    var open: (Page) -> Void

    var body: some View {
        let me = store.pair.me, there = Tone(me: store.pair.you.tint, you: me.tint, dark: false) // 상대 화면에서 보는 색
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Avatar(name: me.name, color: tone.mine, size: 116, ink: tone.myInk).frame(maxWidth: .infinity).padding(.bottom, 20)
                Panel {
                    Row(title: "이름") { RowField(title: "이름", hint: me.name, most: 10, text: $name) }
                    Rule()
                    Row(title: "한마디") { RowField(title: "한마디", hint: "지금 뭐 해?", most: 16, text: $line) }
                    Rule()
                    Button { picking = true } label: { Row(title: "생일") { Text(me.birth.map(Say.full) ?? "적어 두기").foregroundStyle(Color.sub) } }.buttonStyle(.plain)
                }
                Panel {
                    let names = store.pastTerms.filter { store.count(in: $0).all > 0 }.prefix(3).map(\.season.name).joined(separator: ", ")
                    Button { open(.past) } label: {
                        Row(title: "지난 리포트") { HStack(spacing: 6) { Text(names.isEmpty ? "아직 없어요" : names); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)) }.foregroundStyle(Color.sub) }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 12)
                head("내 색")
                Swatches(tint: Binding { me.tint } set: { t in withAnimation(.out(0.2)) { store.edit { $0.me.tint = t } } }, columns: 4)
                HStack(spacing: 16) {
                    Rings().frame(width: 86)
                    let same = me.tint == store.pair.you.tint
                    Text(same ? "둘 다 \(Remember.josa(me.tint.name, "이라서", "라서")) \(store.partner) 색은 조금 옅게 보여요. 겹친 가운데가 우리 색이에요." : "\(store.partner)의 \(Remember.josa(store.pair.you.tint.name, "과", "와")) 겹친 가운데가 우리 색이에요.").type(14.5).lineSpacing(4).foregroundStyle(Color.sub)
                }
                .padding(.top, 18).padding(.horizontal, 2)
                head("\(store.partner) 화면에는 이렇게 보여요")
                HStack(spacing: 8) {
                    Avatar(name: me.name, color: .white.opacity(0.6), size: 36)
                    VStack(alignment: .leading, spacing: 0) { Text(me.name).type(15.5, .extrabold, -0.035); if !me.line.isEmpty { Text(me.line).type(12.5) } }
                }
                .foregroundStyle(there.yourInk).padding(.leading, 5).padding(.trailing, 22).frame(height: 46).background(there.yours, in: Capsule()).accessibilityElement(children: .combine)
                Panel {
                    Button { open(.settings) } label: { Row(title: "설정") { Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.sub) } }.buttonStyle(.plain)
                }
                .padding(.top, 30)
            }
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 56)
        }
        .scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively).page("내 프로필")
        .onAppear { name = me.name; line = me.line; store.editing = true }
        .onDisappear { store.editing = false; Task { await store.sync() } }
        .onChange(of: name) { let s = name.trimmingCharacters(in: .whitespaces); if !s.isEmpty && s != store.pair.me.name { store.edit { $0.me.name = s } } }
        .onChange(of: line) { let s = line.trimmingCharacters(in: .whitespaces); if s != store.pair.me.line { store.edit { $0.me.line = s } } }
        .sheet(isPresented: $picking) {
            DaySheet(title: "내 생일", day: me.birth ?? Calendar.current.date(from: DateComponents(year: 2000))!, range: DaySheet.past...Date.now,
                     clear: me.birth == nil ? nil : { store.edit { $0.me.birth = nil } }) { d in store.edit { $0.me.birth = d } }
        }
    }
}

/// 상대 프로필. 띠의 왼쪽을 누르면 열린다
struct PartnerView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @State private var nick = ""
    var open: (Page) -> Void

    var body: some View {
        let you = store.pair.you
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(spacing: 6) {
                    Text(you.name.prefix(1)).type(64, .heavy).frame(maxHeight: .infinity).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) { Text(store.partner).type(34, .heavy, -0.055); if !you.line.isEmpty { Text(you.line).type(17, .semibold) } }.frame(maxWidth: .infinity, alignment: .leading)
                }
                .foregroundStyle(tone.yourInk).padding(20).frame(height: 196).background { tone.yours.padding(.top, -600) }.padding(.horizontal, -16).padding(.bottom, 16)
                Panel {
                    Row(title: "내가 부르는 이름", note: "나에게만 이렇게 보여요") { RowField(title: "내가 부르는 이름", hint: you.name, most: 10, text: $nick) }
                    Rule()
                    Row(title: "생일") { Text(birthday ?? "아직 적지 않았어요").foregroundStyle(Color.sub) }.accessibilityElement(children: .combine)
                }
                PadView(aboutMe: false) { open(.memo(aboutMe: false)) }.padding(.top, 16)
            }
            .padding(.horizontal, 16).padding(.bottom, 56)
        }
        .scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively).page("")
        // 시계와 배터리가 상대의 색 위에 놓이므로, 그 색에서 읽히는 쪽으로 맞춘다
        .toolbarBackground(tone.yours, for: .navigationBar).toolbarBackground(.visible, for: .navigationBar).toolbarColorScheme(tone.yourInk == .on ? .light : .dark, for: .navigationBar)
        .onAppear { nick = store.pair.nick ?? "" }
        .onChange(of: nick) { let s = nick.trimmingCharacters(in: .whitespaces); if s != store.pair.nick ?? "" { store.edit { $0.nick = s.isEmpty ? nil : s } } }
    }
    private var birthday: String? {
        guard let b = store.pair.you.birth, let m = Dates.milestones(start: .now, now: .now, births: [.init(label: "생일", date: b)]).first(where: { $0.label == "생일" }) else { return nil }
        return "\(Say.short(m.at)), \(Say.soon(m.left))"
    }
}

/// 우리. 띠의 오른쪽을 누르면 열린다
struct UsView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @State private var picking = false

    var body: some View {
        let start = store.pair.start ?? .now
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: -23) {
                    Avatar(name: store.partner, color: tone.yours, size: 128, ink: tone.yourInk).padding(5).background(Color.canvas, in: Circle())
                    Avatar(name: store.pair.me.name, color: tone.mine, size: 128, ink: tone.myInk).padding(5).background(Color.canvas, in: Circle())
                }
                .frame(maxWidth: .infinity).padding(.top, 6).padding(.bottom, 16)
                VStack(spacing: 4) {
                    Text("\(store.dayNumber)일째").type(48, .heavy, -0.055).monospacedDigit()
                    Text("\(store.partner) & \(store.pair.me.name)").type(16, .semibold).foregroundStyle(Color.sub)
                }
                .frame(maxWidth: .infinity).padding(.bottom, 24).accessibilityElement(children: .combine)
                Panel { Button { picking = true } label: { Row(title: "사귄 날", note: "두 사람 화면이 함께 바뀌어요") { Text(Say.full(start)).foregroundStyle(Color.sub) } }.buttonStyle(.plain) }
                head("다가오는 날")
                Panel {
                    let days = Dates.milestones(start: start, now: .now, births: store.births)
                    ForEach(days, id: \.label) { m in
                        Row(title: m.label, note: Say.day(m.at)) { Text(Say.soon(m.left)).foregroundStyle(Color.sub) }.accessibilityElement(children: .combine)
                        if m.label != days.last?.label { Rule() }
                    }
                }
            }
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 56)
        }
        .scrollIndicators(.hidden).page("우리")
        .sheet(isPresented: $picking) { DaySheet(title: "사귄 날", day: start, range: DaySheet.past...Date.now) { store.since($0) } }
    }
}
