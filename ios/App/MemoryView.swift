import ForUSCore
import SwiftUI

/// 기억함. 날짜가 있으면 달력, 없으면 메모장
struct MemoryView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @Binding var place: HomeView.Place
    var open: (Page) -> Void, detail: (UUID) -> Void, enlarge: (Message) -> Void, added: (UUID) -> Void, report: (Term) -> Void, dismissed: (Term) -> Void

    var body: some View {
        VStack(spacing: 0) {
        HStack(spacing: 10) { // 아래로 내려도 어디인지 보이게 스크롤 밖에 둔다
            pick(.calendar, "달력", "약속, 기념일, 그날 사진")
            pick(.notes, "메모장", "좋아하는 거, 가고 싶은 곳")
        }
        .padding(.horizontal, 16).padding(.top, 16)
        ScrollViewReader { scroll in ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch place {
                case .calendar:
                    if let news = store.news {
                        SeasonCard(term: news, news: true) { report(news) }
                            .overlay(alignment: .topTrailing) {
                                Button { dismissed(news) } label: { Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).frame(width: 46, height: 46).contentShape(Rectangle()) }
                                    .buttonStyle(.plain).foregroundStyle(news.season == .autumn || news.season == .winter ? Color.white : .on).accessibilityLabel("\(news.season.name) 리포트 배너 지우기")
                            }
                            .padding(.bottom, 22).transition(.opacity)
                    }
                    MonthView(show: detail, enlarge: enlarge, added: added) { withAnimation(.out(0.26)) { scroll.scrollTo("day") } }
                case .notes: VStack(spacing: 16) { ForEach([false, true], id: \.self) { me in PadView(aboutMe: me) { open(.memo(aboutMe: me)) } } }
                }
            }
            .padding(.horizontal, 16).padding(.top, 22).padding(.bottom, 50)
        }
        .scrollIndicators(.hidden) }
        }
    }
    private func pick(_ p: HomeView.Place, _ name: String, _ what: String) -> some View {
        Button { place = p } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(name).type(21, .extrabold, -0.05).foregroundStyle(place == p ? Color.ink : .sub)
                Text(what).type(13, .semibold, -0.035).foregroundStyle(Color.sub).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 11)
            .overlay(alignment: .bottom) { Rectangle().fill(place == p ? tone.ours : .field).frame(height: place == p ? 3 : 1.5) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(place == p ? .isSelected : [])
    }
}

private struct MonthView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @State private var month = Date.now
    @State private var day = Calendar.current.startOfDay(for: .now)
    @State private var adding = false
    private let cal = Calendar.current
    var show: (UUID) -> Void, enlarge: (Message) -> Void, added: (UUID) -> Void, near: () -> Void

    var body: some View {
        let grid = Dates.month(of: month, start: store.pair.start, births: store.births)
        let shots = Dictionary(grouping: store.photos(from: grid.days[0].date, to: cal.date(byAdding: .month, value: 1, to: grid.days[0].date)!)) { cal.startOfDay(for: $0.at) }
        let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 7)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(title).type(27, .heavy, -0.055).monospacedDigit()
                Spacer()
                turn("chevron.left", "지난달", -1); turn("chevron.right", "다음 달", 1)
            }
            .frame(height: 44).padding(.bottom, 4)
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(Array("일월화수목금토"), id: \.self) { Text(String($0)).type(12.5, .semibold).foregroundStyle(Color.sub).frame(height: 26) }.accessibilityHidden(true)
                ForEach(0..<grid.blanks, id: \.self) { _ in Color.clear.frame(height: 62) }
                ForEach(grid.days) { cell($0, shots[$0.date] ?? []) }
            }
            .id(title)
            if let d = grid.days.first(where: { $0.date == day }) { VStack(alignment: .leading, spacing: 0) { detail(d, shots[d.date] ?? []) }.padding(.bottom, 12).id("day") }
            let coming = plans.filter { $0.day! >= cal.startOfDay(for: .now) && !cal.isDate($0.day!, inSameDayAs: day) }
            if !coming.isEmpty { Text("다가오는 약속").type(20, .extrabold, -0.045).padding(.top, 30).padding(.bottom, 10); group(coming) }
            if plans.isEmpty {
                Text("채팅에서 “토요일 7시에 볼까?” 같은 말을 꾹 누르고 ‘기억하기’를 누르면 달력에 들어와요. 날짜를 고르고 ‘약속 적기’로 바로 적어도 돼요.").type(15).lineSpacing(5).foregroundStyle(Color.sub)
                    .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.horizontal, 14).padding(.vertical, 40)
            }
        }
        .sheet(isPresented: $adding) {
            PlanForm(title: "약속 적기", note: "\(store.partner) 달력에도 함께 보여요.", ok: "적기", when: When(at: day, hasTime: false)) { name, when, place in
                let x = store.plan(name, when: when, place: place)
                month = when.at; day = cal.startOfDay(for: when.at); adding = false; added(x.id)
            } cancel: { adding = false }.sheetStyle()
        }
    }
    private var plans: [Memory] { store.memories.filter { $0.day != nil }.sorted { $0.day! < $1.day! } }
    private var title: String {
        let c = cal.dateComponents([.year, .month], from: month)
        return (c.year == cal.component(.year, from: .now) ? "" : "\(c.year!)년 ") + "\(c.month!)월"
    }
    private func turn(_ icon: String, _ name: String, _ n: Int) -> some View {
        Button {
            let first = cal.date(from: cal.dateComponents([.year, .month], from: cal.date(byAdding: .month, value: n, to: month)!))!
            withAnimation(.out(0.26)) { month = first; day = cal.isDate(first, equalTo: .now, toGranularity: .month) ? cal.startOfDay(for: .now) : first }
        } label: { Image(systemName: icon).font(.system(size: 18, weight: .semibold)).frame(width: 42, height: 44) }
            .buttonStyle(.plain).accessibilityLabel(name)
    }
    private func cell(_ d: Dates.Day, _ shots: [Message]) -> some View {
        let plain = shots.isEmpty, plan = plans.first { cal.isDate($0.day!, inSameDayAs: d.date) }, today = cal.isDateInToday(d.date), label = plan?.name ?? d.marks.first
        // 바탕이 사진이면 흰 글자, 약속이면 어두운 글자, 아니면 화면의 글자색. 오늘은 그 색으로 동그라미를 채우고 숫자를 뒤집는다
        let paint: Color = !plain ? .white : plan != nil ? .on : .ink, flipped: Color = !plain ? .on : plan != nil ? .white : .canvas
        return Button { day = d.date; Task { try? await Task.sleep(for: .milliseconds(60)); near() } } label: {
            VStack(spacing: 0) {
                Text("\(d.number)").type(16, .semibold).monospacedDigit().foregroundStyle(today ? flipped : paint)
                    .frame(minWidth: 27, minHeight: 27).background { if today { Circle().fill(paint) } }
                if let label { Text(label).type(11.5, .bold, -0.055).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8).foregroundStyle(plan == nil && plain ? tone.oursDeep : paint).padding(.horizontal, 2) }
                Spacer(minLength: 0)
            }
            .padding(.top, 5).frame(maxWidth: .infinity).frame(height: 62)
            .background {
                if let shot = shots.first, let data = shot.photo { PhotoView(id: shot.id, data: data, side: 420).overlay(Color.black.opacity(0.56)).frame(height: 62) } else if plan != nil { tone.ours }
            }
            .clipShape(RoundedRectangle(cornerRadius: 15))
            .overlay { if d.date == day { RoundedRectangle(cornerRadius: 15).strokeBorder(Color.ink, lineWidth: 2.5) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(([Say.day(d.date), plan?.name, plain ? nil : "사진 \(shots.count)장"] + d.marks).compactMap { $0 }.joined(separator: ", ")).accessibilityAddTraits(d.date == day ? .isSelected : [])
    }
    @ViewBuilder private func detail(_ d: Dates.Day, _ shots: [Message]) -> some View {
        let marks = d.marks.filter { $0 != "\(d.together)일" }
        HStack(alignment: .top) { VStack(alignment: .leading, spacing: 2) {
            Text(Say.day(d.date)).type(20, .extrabold, -0.045)
            Text(([cal.isDateInToday(d.date) ? "오늘" : nil, d.together > 0 ? "\(d.together)일째" : nil] + marks).compactMap { $0 }.joined(separator: ", ")).type(14, .semibold).foregroundStyle(Color.sub).monospacedDigit()
        }
        Spacer(minLength: 12)
        Button { adding = true } label: { Text("약속 적기").type(14.5, .bold).padding(.horizontal, 14).frame(height: 36).background(Color.field, in: Capsule()).padding(.vertical, 4).contentShape(Rectangle()) }.buttonStyle(Press()) }
        .padding(.top, 20).padding(.horizontal, 2)
        let here = plans.filter { cal.isDate($0.day!, inSameDayAs: d.date) }
        if !here.isEmpty { group(here).padding(.top, 10) }
        if !shots.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 8) { ForEach(Array(shots.enumerated()), id: \.element.id) { i, s in
                    if let data = s.photo {
                        Button { enlarge(s) } label: { PhotoView(id: s.id, data: data, side: 420).frame(width: 132, height: 132).clipShape(RoundedRectangle(cornerRadius: 20)).contentShape(Rectangle()) }
                            .buttonStyle(Press()).accessibilityLabel("그날 사진 \(shots.count)장 중 \(i + 1)번째, 크게 보기")
                    }
                } }.padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden).padding(.horizontal, -16).padding(.top, 10)
        }
    }
    private func group(_ xs: [Memory]) -> some View {
        VStack(spacing: 0) {
            ForEach(xs) { x in
                Button { show(x.id) } label: { HStack(spacing: 12) {
                    VStack(spacing: 0) { Text(Say.week1(x.day!)).type(11, .semibold); Text("\(cal.component(.day, from: x.day!))").type(20, .heavy, -0.045).monospacedDigit() }
                        .foregroundStyle(Color.on).frame(width: 48, height: 48).background(tone.ours, in: Circle())
                    VStack(alignment: .leading, spacing: 1) { Text(x.name).type(17, .bold); Text(about(x)).type(13).foregroundStyle(Color.sub).monospacedDigit() }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.vertical, 11).contentShape(Rectangle()) }.buttonStyle(.plain)
                if x.id != xs.last?.id { Color.hairline.frame(height: 1).padding(.leading, 72) }
            }
        }
        .background(Color.field, in: RoundedRectangle(cornerRadius: 24))
    }
    private func about(_ x: Memory) -> String {
        let left = Say.left(x.day!)
        return [left < 0 ? nil : Say.soon(left), x.hasTime ? Say.clock(x.day!) : nil, x.place.flatMap { x.name.contains($0) ? nil : $0 }].compactMap { $0 }.joined(separator: ", ")
    }
}
