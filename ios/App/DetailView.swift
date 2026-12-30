import EventKitUI
import ForUSCore
import SwiftUI

/// 기억 하나를 화면에 보일 때 쓰는 값. 열어 둔 사이 상대가 지워도 화면이 깨지지 않는다
struct Shown: Identifiable, Equatable {
    var id: UUID, name: String, when: When?, place: String?, mine: Bool, from: UUID?
    init(_ x: Memory) { id = x.id; name = x.name; when = x.when; place = x.place; mine = x.mine; from = x.from }
}

/// 약속이나 메모를 누르면 올라오는 시트
struct DetailView: View {
    enum Act { case jump(UUID), calendar(Shown), forget(UUID) }

    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @State var x: Shown
    var act: (Act) -> Void
    @State private var editing = false
    @State private var photo: Shot?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if editing, let when = x.when {
                PlanForm(title: "약속 고치기", note: "\(store.partner) 달력도 함께 바뀌어요.", ok: "저장", was: x.name, name: x.name, place: x.place ?? "", when: when) { name, when, place in
                    store.change(x.id, name: name, when: when, place: place)
                    if let now = store.memory(x.id) { x = Shown(now) }
                    editing = false
                } cancel: { editing = false }
            } else { card }
        }
        .sheetStyle().fullScreenCover(item: $photo) { PhotoPage(shot: $0) }
    }

    @ViewBuilder private var card: some View {
        let shots = photos
        if !shots.isEmpty {
            HStack(spacing: 4) { ForEach(shots) { s in if let data = s.photo {
                Button { photo = Shot(s, who: s.mine ? "나" : store.partner) } label: { Color.clear.overlay { PhotoView(id: s.id, data: data, side: 900) }.clipped().contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel("그날 주고받은 사진, 크게 보기")
            } } }
                .frame(height: 220).clipShape(RoundedRectangle(cornerRadius: 22)).padding(.top, -12).padding(.bottom, 18)
        }
        Text(x.name).type(23, .extrabold, -0.05).padding(.horizontal, 4).padding(.bottom, 10)
        if let when = x.when {
            VStack(alignment: .leading, spacing: 4) {
                Text(spell(when))
                Text("\(x.mine ? "내가" : Remember.josa(store.partner, "이", "가")) 넣은 약속이에요. 둘 다 볼 수 있어요.")
            }
            .type(14).monospacedDigit().foregroundStyle(Color.sub).padding(.horizontal, 4).padding(.bottom, 16)
        }
        let said = store.message(x.from)
        if let said {
            VStack(alignment: .leading, spacing: 7) {
                BubbleBody(message: said, first: true)
                Text("\(said.mine ? "나" : store.partner), \(Say.stamp(said.at)) \(Say.clock(said.at))").type(13).foregroundStyle(Color.sub).padding(.horizontal, 4)
            }
            .padding(.horizontal, 4).padding(.bottom, 18).accessibilityElement(children: .combine)
        }
        Panel {
            if let said { row("bubble.left", "대화에서 보기") { act(.jump(said.id)) }; Rule() }
            if let when = x.when {
                row("pencil", "고치기") { editing = true }; Rule()
                if Say.left(when.at) >= 0 { row("calendar.badge.plus", "캘린더에 추가") { act(.calendar(x)) }; Rule() }
            }
            row("trash", x.when == nil ? "지우기" : "두 사람 달력에서 지우기") { act(.forget(x.id)) }
        }
    }
    private func spell(_ when: When) -> String {
        var out = [Say.title(when.at)]
        if when.hasTime { out.append(Say.clock(when.at)) }
        if let place = x.place, !x.name.contains(place) { out.append(place) }
        return out.joined(separator: ", ")
    }
    private func row(_ icon: String, _ title: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            HStack(spacing: 13) { Image(systemName: icon).font(.system(size: 18, weight: .medium)).frame(width: 24).accessibilityHidden(true); Text(title).type(16, .semibold); Spacer(minLength: 0) }
                .padding(.horizontal, 17).frame(height: 56).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var photos: [Message] {
        guard let at = x.when?.at else { return [] }
        let start = Calendar.current.startOfDay(for: at)
        return Array(store.photos(from: start, to: Calendar.current.date(byAdding: .day, value: 1, to: start)!).prefix(3))
    }
}

/// 약속을 적거나 고치는 양식
struct PlanForm: View {
    @Environment(\.tone) private var tone
    /// was 는 고치기 전의 이름이다. 이름을 비워 두면 그대로 쓰고, 새 약속이면 이름을 적어야 넣을 수 있다
    var title: String, note: String, ok: String, was: String?
    @State private var name: String
    @State private var place: String
    @State private var day: Date
    @State private var timed: Bool
    var save: (String, When, String?) -> Void, cancel: () -> Void

    init(title: String, note: String, ok: String, was: String? = nil, name: String = "", place: String = "", when: When, save: @escaping (String, When, String?) -> Void, cancel: @escaping () -> Void) {
        self.title = title; self.note = note; self.ok = ok; self.was = was; self.save = save; self.cancel = cancel
        _name = State(initialValue: name); _place = State(initialValue: place); _day = State(initialValue: when.at); _timed = State(initialValue: when.hasTime)
    }

    var body: some View {
        let korean = Locale(identifier: "ko_KR"), named = clean(name) ?? was
        VStack(alignment: .leading, spacing: 0) {
            Text(title).type(23, .extrabold, -0.05).padding(.horizontal, 4).padding(.bottom, 14)
            Panel {
                Row(title: "이름") { RowField(title: "약속 이름", hint: was ?? "영화 보기", most: 30, text: $name) }
                Rule()
                Row(title: "장소") { RowField(title: "장소", hint: "적어 두기", most: 30, text: $place) }
                Rule()
                Row(title: "날짜") { DatePicker("날짜", selection: $day, displayedComponents: .date).labelsHidden().environment(\.locale, korean) }
                Rule()
                Row(title: "시간 정하기") { Toggle("시간 정하기", isOn: $timed).labelsHidden().tint(tone.oursDeep) }
                if timed { Rule(); Row(title: "몇 시") { DatePicker("시간", selection: $day, displayedComponents: .hourAndMinute).labelsHidden().environment(\.locale, korean) } }
            }
            .onChange(of: timed) { if timed && day == Calendar.current.startOfDay(for: day) { day.addTimeInterval(12 * 3600) } } // 시간이 없던 약속은 정오부터 고른다
            Text(note).type(14).foregroundStyle(Color.sub).padding(.horizontal, 4).padding(.top, 12).padding(.bottom, 18)
            WideButton(title: ok, fill: .ink, text: .canvas) {
                if let named { save(named, When(at: timed ? day : Calendar.current.startOfDay(for: day), hasTime: timed), clean(place)) }
            }
            .disabled(named == nil).opacity(named == nil ? 0.35 : 1)
            WideButton(title: "취소", action: cancel).padding(.top, 8)
        }
    }
    private func clean(_ s: String) -> String? { let t = s.trimmingCharacters(in: .whitespacesAndNewlines); return t.isEmpty ? nil : t }
}

/// 아이폰의 캘린더에 넣는 화면. 시스템이 그리므로 캘린더를 볼 권한은 묻지 않는다
struct CalendarSheet: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    var plan: Shown

    func makeCoordinator() -> Done { Done { dismiss() } }
    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let page = EKEventEditViewController(), book = EKEventStore(), event = EKEvent(eventStore: book)
        event.title = plan.name; event.location = plan.place
        if let when = plan.when { event.startDate = when.at; event.endDate = when.at.addingTimeInterval(3600); event.isAllDay = !when.hasTime }
        page.eventStore = book; page.event = event; page.editViewDelegate = context.coordinator
        return page
    }
    func updateUIViewController(_ page: EKEventEditViewController, context: Context) {}

    final class Done: NSObject, EKEventEditViewDelegate {
        private let close: () -> Void
        init(_ close: @escaping () -> Void) { self.close = close }
        func eventEditViewController(_ page: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) { close() }
    }
}
