import ForUSCore
import SwiftUI

/// 위쪽을 풀로 묶은 메모지
struct Paper<Content: View>: View {
    @Environment(\.tone) private var tone
    @Environment(\.colorScheme) private var scheme
    var aboutMe: Bool
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            (aboutMe ? tone.mine : tone.yours).frame(height: 20)
            VStack(alignment: .leading, spacing: 0) { content }.padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 18)
        }
        .background(Color.paper).clipShape(UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 16, bottomTrailingRadius: 16, topTrailingRadius: 5))
        .shadow(color: .black.opacity(scheme == .dark ? 0 : 0.12), radius: 10, y: 6)
    }
}
/// 제목 뒤에 칠한 형광펜
private struct Marker: ViewModifier {
    @Environment(\.tone) private var tone
    @Environment(\.colorScheme) private var scheme
    var aboutMe: Bool
    private var deep: Bool { (aboutMe ? tone.myInk : tone.yourInk) != .on }
    func body(content: Content) -> some View {
        content.padding(.horizontal, 6).background(alignment: .bottom) { (aboutMe ? tone.mine : tone.yours).opacity(deep ? (scheme == .dark ? 1 : 0.4) : scheme == .dark ? 0.36 : 0.62).frame(height: 11).offset(y: -10) }.padding(.leading, -6)
    }
}
extension Store { func padTitle(_ aboutMe: Bool) -> String { aboutMe ? "내 메모" : "\(partner) 메모" } }

/// 한 사람에 한 장. 누르면 열려서 고칠 수 있다. 나에게만 보인다
struct PadView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    var aboutMe: Bool, open: () -> Void

    var body: some View {
        let topics = store.pad(aboutMe: aboutMe)
        Paper(aboutMe: aboutMe) {
            Text(store.padTitle(aboutMe)).type(24, .extrabold, -0.045).frame(height: 36)
            if topics.isEmpty { Text("좋아하는 거, 못 먹는 거, 가고 싶은 곳을 적어 두는 곳이에요").type(16).foregroundStyle(Color.sub).frame(maxWidth: .infinity, minHeight: 36, alignment: .leading) }
            ForEach(topics, id: \.name) { t in
                Text(t.name).type(17, .bold).frame(height: 36).modifier(Marker(aboutMe: aboutMe)).padding(.top, t.name == topics.first?.name ? 0 : 18)
                ForEach(Array(t.lines.enumerated()), id: \.element.id) { i, l in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(i + 1).").monospacedDigit().frame(minWidth: 20, alignment: .leading); Text(l.text); Spacer(minLength: 0)
                        if l.from != nil { Text("✦").foregroundStyle(tone.oursDeep).accessibilityLabel("대화에서 나온 말") }
                    }
                    .type(17).frame(minHeight: 36)
                }
            }
        }
        .overlay { Button(action: open) { Color.clear.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("\(store.padTitle(aboutMe)) 열어서 고치기") }
    }
}

/// 펼친 메모지. 엔터는 다음 번호, 빈 줄에서 지우면 앞줄로 간다
struct MemoView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    var aboutMe: Bool, detail: (UUID) -> Void
    @State private var topics: [Topic] = []
    @State private var cursor: UUID?

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Paper(aboutMe: aboutMe) {
                        Text(store.padTitle(aboutMe)).type(24, .extrabold, -0.045).frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                        ForEach(topics) { t in section(t).padding(.top, t.id == topics.first?.id ? 0 : 18) }
                    }
                    .padding(.bottom, 24)
                    Text("새 제목").type(15).foregroundStyle(Color.sub).padding(.horizontal, 2)
                    Wrap(gap: 8) {
                        ForEach(Remember.lists.filter { n in !topics.contains { $0.name == n } }, id: \.self) { n in chip(n) { start(n) } }
                        chip("제목 직접 쓰기") { start("") }
                    }
                    .padding(.top, 10).padding(.bottom, 24)
                    Text("\(store.partner)에게는 보이지 않아요. ✦ 표시는 대화에서 가져온 말이에요.").type(15).lineSpacing(5).foregroundStyle(Color.sub).padding(.horizontal, 2)
                }
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 56)
            }
            .scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
            .onChange(of: cursor) { if let cursor { Task { try? await Task.sleep(for: .seconds(0.35)); withAnimation(.out(0.2)) { scroll.scrollTo(cursor) } } } }
        }
        .page("메모장")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { if cursor != nil { Button("완료") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }.type(16, .bold) } } }
        .onAppear { if topics.isEmpty { topics = store.pad(aboutMe: aboutMe) } }
        .onChange(of: topics) { store.write(topics, aboutMe: aboutMe) }
        // 여기서 지우거나 되돌리면 메모지도 따라간다
        .onChange(of: store.memories.map(\.id)) {
            let now = store.pad(aboutMe: aboutMe)
            if Set(now.flatMap(\.lines).map(\.id)) != Set(topics.flatMap(\.lines).filter { !blank($0.text) }.map(\.id)) { topics = now }
        }
    }
    private func blank(_ s: String) -> Bool { s.allSatisfy(\.isWhitespace) }

    private func section(_ t: Topic) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            LineField(id: t.id, text: Binding { t.name } set: { set(t.id, $0) }, cursor: $cursor, label: "제목", bold: true,
                      enter: { if let first = t.lines.first { cursor = first.id } else { add(to: t.id) } }, erase: { false }, leave: { named(t.id) })
                .overlay(alignment: .leading) { if t.name.isEmpty { Text("제목").type(17, .bold).opacity(0.62).allowsHitTesting(false).accessibilityHidden(true) } }
                .modifier(Marker(aboutMe: aboutMe))
            ForEach(Array(t.lines.enumerated()), id: \.element.id) { i, l in
                HStack(alignment: .top, spacing: 8) {
                    Text("\(i + 1).").type(17).monospacedDigit().frame(minWidth: 20, minHeight: 36, alignment: .leading).accessibilityHidden(true)
                    LineField(id: l.id, text: Binding { l.text } set: { set(t.id, l.id, $0) }, cursor: $cursor, label: "메모 한 줄",
                              enter: { add(to: t.id, after: l.id) }, erase: { back(t.id, l.id) }, leave: { tidy(t.id) }).frame(maxWidth: .infinity, alignment: .leading)
                    if l.from != nil {
                        Button { detail(l.id) } label: { Text("✦").type(15).foregroundStyle(tone.oursDeep).frame(width: 34, height: 36).contentShape(Rectangle()) }
                            .buttonStyle(.plain).padding(.trailing, -10).accessibilityLabel("\(l.text), 어느 대화에서 나온 말인지 보기")
                    }
                }
            }
            Button { add(to: t.id) } label: { Text("이어서 적기").type(17).foregroundStyle(Color.sub).padding(.leading, 28).frame(maxWidth: .infinity, minHeight: 36, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain)
        }
    }
    private func chip(_ title: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Text(title).type(15, .semibold).padding(.horizontal, 15).frame(height: 40).background(Color.field, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Press())
    }

    private func at(_ topic: UUID) -> Int? { topics.firstIndex { $0.id == topic } }
    private func set(_ topic: UUID, _ name: String) { if let i = at(topic) { topics[i].name = name } }
    private func set(_ topic: UUID, _ line: UUID, _ text: String) { if let i = at(topic), let j = topics[i].lines.firstIndex(where: { $0.id == line }) { topics[i].lines[j].text = text } }
    private func add(to topic: UUID, after line: UUID? = nil) {
        guard let i = at(topic) else { return }
        // 아래에 빈 줄이 이미 있으면 그 줄로 간다
        let j = line.flatMap { l in topics[i].lines.firstIndex { $0.id == l } }.map { $0 + 1 } ?? topics[i].lines.count
        if line == nil, let last = topics[i].lines.last, blank(last.text) { cursor = last.id; return }
        let new = Topic.Line(); topics[i].lines.insert(new, at: j); cursor = new.id
    }
    private func start(_ name: String) {
        let line = Topic.Line(), t = Topic(name: name, lines: name.isEmpty ? [] : [line])
        topics.append(t); cursor = name.isEmpty ? t.id : line.id
    }
    /// 빈 줄에서 지우면 앞줄로 간다. 앞줄이 없으면 false
    private func back(_ topic: UUID, _ line: UUID) -> Bool {
        guard let i = at(topic), let j = topics[i].lines.firstIndex(where: { $0.id == line }), j > 0 else { return false }
        cursor = topics[i].lines[j - 1].id; return true
    }
    /// 줄을 떠날 때 비어 있으면 치운다
    private func tidy(_ topic: UUID) {
        guard let i = at(topic) else { return }
        topics[i].lines.removeAll { blank($0.text) && $0.id != cursor }
        if topics[i].lines.isEmpty && cursor != topic { topics.remove(at: i) }
    }
    /// 제목을 비워 두고 떠나면 아래에 줄이 있을 때만 남긴다
    private func named(_ topic: UUID) {
        guard let i = at(topic), blank(topics[i].name) else { return }
        if topics[i].lines.isEmpty { topics.remove(at: i) } else { topics[i].name = Remember.Note.other }
    }
}

/// 엔터와 빈 줄에서 지우기를 알려 주는 칸. SwiftUI 의 TextField 는 빈 줄에서 지운 것을 알려 주지 않는다
private struct LineField: UIViewRepresentable {
    var id: UUID
    @Binding var text: String
    @Binding var cursor: UUID?
    var label: String, bold = false
    var enter: () -> Void, erase: () -> Bool, leave: () -> Void

    final class Box: UITextView {
        var erase: () -> Bool = { false }, wanted = false
        override func deleteBackward() {
            if !text.isEmpty { super.deleteBackward() } else if !erase() { resignFirstResponder() }
        }
        override func didMoveToWindow() { super.didMoveToWindow(); focus() }
        /// 화면을 그리는 도중에 키보드를 옮기면 안 되므로 한 박자 뒤에 한다
        func focus() { DispatchQueue.main.async { [self] in if wanted && window != nil && !isFirstResponder { becomeFirstResponder() } } }
    }
    final class Coordinator: NSObject, UITextViewDelegate {
        var field: LineField
        init(_ field: LineField) { self.field = field }
        func textView(_ v: UITextView, shouldChangeTextIn range: NSRange, replacementText s: String) -> Bool {
            if s == "\n" { if v.text.allSatisfy(\.isWhitespace) { v.resignFirstResponder() } else { field.enter() }; return false }
            guard s.contains(where: \.isNewline) else { return true }
            // 여러 줄을 붙여 넣으면 한 줄로 잇는다
            v.text = (v.text as NSString).replacingCharacters(in: range, with: s.split(whereSeparator: \.isNewline).joined(separator: " ")); textViewDidChange(v)
            return false
        }
        func textViewDidChange(_ v: UITextView) { field.text = v.text; v.invalidateIntrinsicContentSize() }
        func textViewDidBeginEditing(_ v: UITextView) { if field.cursor != field.id { field.cursor = field.id } }
        func textViewDidEndEditing(_ v: UITextView) { (v as? Box)?.wanted = false; if field.cursor == field.id { field.cursor = nil }; DispatchQueue.main.async { [self] in field.leave() } }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> Box {
        let v = Box()
        v.delegate = context.coordinator; v.isScrollEnabled = false; v.backgroundColor = .clear; v.textContainer.lineFragmentPadding = 0
        v.textContainerInset = UIEdgeInsets(top: 7, left: 0, bottom: 7, right: 0); v.textColor = UIColor(Color.ink); v.autocorrectionType = .no
        v.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: UIFont(name: bold ? "SUITE-Bold" : "SUITE-Medium", size: 17) ?? .systemFont(ofSize: 17)); v.adjustsFontForContentSizeCategory = true
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal); v.accessibilityLabel = label; v.accessibilityIdentifier = label
        return v
    }
    func updateUIView(_ v: Box, context: Context) {
        context.coordinator.field = self; v.erase = erase
        if v.text != text { v.text = text }
        v.wanted = cursor == id
        if v.wanted && !v.isFirstResponder { v.focus() }
    }
    func sizeThatFits(_ p: ProposedViewSize, uiView v: Box, context: Context) -> CGSize? {
        guard let width = p.width, width.isFinite, width > 0 else { return nil }
        let s = v.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: bold ? min(width, max(s.width, 44)) : width, height: max(36, s.height.rounded(.up)))
    }
}

/// 줄이 차면 다음 줄로 넘어간다
private struct Wrap: Layout {
    var gap: CGFloat
    func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { CGSize(width: p.width ?? 300, height: place(subviews, p.width ?? 300).height) }
    func placeSubviews(in r: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, at) in zip(subviews, place(subviews, r.width).points) { view.place(at: CGPoint(x: r.minX + at.x, y: r.minY + at.y), proposal: .unspecified) }
    }
    private func place(_ subviews: Subviews, _ width: CGFloat) -> (points: [CGPoint], height: CGFloat) {
        var x: CGFloat = 0, y: CGFloat = 0, tall: CGFloat = 0, points: [CGPoint] = []
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > width { x = 0; y += tall + gap; tall = 0 }
            points.append(CGPoint(x: x, y: y)); x += s.width + gap; tall = max(tall, s.height)
        }
        return (points, y + tall)
    }
}
