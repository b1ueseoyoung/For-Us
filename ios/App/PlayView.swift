import ForUSCore
import SwiftUI

/// 같이 정하기. 룰렛과 사다리는 시트가 내려가고 대화에서 돌아간다. 코스는 여기서 순서를 보고 나서 보낸다
struct DecideSheet: View {
    @Environment(Store.self) private var store
    @State var way: Play.Way
    @State private var menu: [String] = []
    @State private var chores: [String] = []
    @State private var places: [String] = []
    @State private var start = DecideSheet.weekend
    /// 정해진 순서. by 가 없으면 직접 바꾼 순서다
    @State private var course: [Course.Place]?
    @State private var by: Store.By?
    @State private var busy = false
    @State private var asking = false
    var done: (Play) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if way == .course, let course { result(course) } else {
                    Text("같이 정하기").type(23, .extrabold, -0.05).padding(.horizontal, 4).padding(.bottom, 16).accessibilityAddTraits(.isHeader)
                    HStack(spacing: 7) { ForEach(Play.Way.allCases) { tab($0) } }.padding(.bottom, 18).disabled(busy)
                    VStack(alignment: .leading, spacing: 0) { form }.disabled(busy)
                }
            }
            .padding(.horizontal, 16).padding(.top, 28).padding(.bottom, 20).frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { buttons.padding(.horizontal, 16).padding(.vertical, 10).background(Color.sheet) }
        .sheet(isPresented: $asking) { ConsentSheet { asking = false; arrange() } }
        .foregroundStyle(Color.ink).presentationDetents([.large]).presentationCornerRadius(28).presentationBackground(Color.sheet)
    }

    @ViewBuilder private var form: some View {
        switch way {
        case .wheel:
            Picks(items: $menu, hint: "메뉴나 하고 싶은 거", most: Play.most(.wheel))
            let odd = Play.clash(menu, avoid: notes("못 먹는 거"))
            if !odd.isEmpty { Text("메모장의 못 먹는 거와 겹쳐요: \(odd.joined(separator: ", "))").type(14, .semibold).foregroundStyle(Color.sub).padding(.horizontal, 4).padding(.top, 12) }
            ideas("메모장에 있는 먹고 싶은 거", notes("먹고 싶은 거").filter { $0.count <= Play.longest }, $menu)
            ideas("자주 고르는 메뉴", ["한식", "중식", "일식", "양식", "분식", "치킨", "피자", "고기"], $menu)
        case .ladder:
            Picks(items: $chores, hint: "할 일이나 낼 것", most: Play.most(.ladder))
            Text("둘이 번갈아 나눠 맡아요. 하나만 적으면 한 사람은 통과예요.").type(14).lineSpacing(3).foregroundStyle(Color.sub).padding(.horizontal, 4).padding(.top, 12)
            ideas("자주 나누는 것", ["설거지", "빨래", "장보기", "청소", "운전", "밥값", "커피값"], $chores)
        case .course:
            Picks(items: $places, hint: "가고 싶은 곳", most: Play.most(.course), longest: Course.longest)
            Text("두 곳부터 순서를 짜요. ‘영화 7시’처럼 시각을 함께 적으면 그때에 맞춰요.").type(14).lineSpacing(3).foregroundStyle(Color.sub).padding(.horizontal, 4).padding(.top, 12).padding(.bottom, 16)
            Panel {
                Row(title: "날짜") { DatePicker("날짜", selection: $start, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date).labelsHidden() }
                Rule()
                Row(title: "만나는 때") { DatePicker("만나는 때", selection: $start, displayedComponents: .hourAndMinute).labelsHidden() }
            }
            .environment(\.locale, Locale(identifier: "ko_KR"))
            ideas("메모장에 있는 가고 싶은 곳", notes("가고 싶은 곳").filter { $0.count <= Course.longest }, $places)
        }
    }
    @ViewBuilder private var buttons: some View {
        if way == .course, let course {
            VStack(spacing: 8) {
                WideButton(title: "대화에 보내기", fill: .ink, text: .canvas) { done(.course(Course.build(course, from: start))) }
                WideButton(title: "다시 고르기") { withAnimation(.out(0.2)) { self.course = nil } }
            }
        } else {
            let title = way == .wheel ? "돌리기" : way == .ladder ? "사다리 타기" : busy ? "순서를 짜고 있어요" : "순서 짜기"
            WideButton(title: title, fill: .ink, text: .canvas) {
                switch way {
                case .wheel: done(.wheel(menu))
                case .ladder: done(.ladder(chores))
                case .course: if store.shouldAsk { asking = true } else { arrange() }
                }
            }
            .disabled(!ready || busy).opacity(ready && !busy ? 1 : 0.35)
        }
    }
    private var ready: Bool { way == .wheel ? menu.count > 1 : way == .ladder ? !chores.isEmpty : places.count > 1 }

    // MARK: 데이트 코스

    /// 다가오는 토요일 오후 2시
    private static var weekend: Date { Calendar.current.nextDate(after: .now, matching: DateComponents(hour: 14, weekday: 7), matchingPolicy: .nextTime) ?? .now }
    private func arrange() {
        busy = true
        Task {
            let (xs, how) = await store.route(places, from: start)
            withAnimation(.out(0.25)) { course = xs; by = how; busy = false }
        }
    }
    @ViewBuilder private func result(_ xs: [Course.Place]) -> some View {
        Text("데이트 코스").type(23, .extrabold, -0.05).padding(.horizontal, 4).accessibilityAddTraits(.isHeader)
        Text(Say.day(start)).type(15, .semibold).foregroundStyle(Color.sub).padding(.horizontal, 4).padding(.top, 3).padding(.bottom, 18)
        CourseList(stops: Course.build(xs, from: start)) { i in
            withAnimation(.forus) { course?.swapAt(i, i - 1); course?[i].tip = nil; course?[i - 1].tip = nil; by = nil } // 한마디는 앞의 순서에 맞춘 말이라 옮기면 지운다
        }
        .padding(18).background(Color.field, in: RoundedRectangle(cornerRadius: 24))
        Text(about(xs)).type(14).lineSpacing(4).foregroundStyle(Color.sub).padding(.horizontal, 4).padding(.top, 14)
    }
    /// 누가 어떻게 정했는지와, 어림한 것이 무엇인지
    private func about(_ xs: [Course.Place]) -> String {
        let lost = xs.filter { $0.point == nil }.map(\.name), near = lost.count >= xs.count - 1 ? "적은 순서대로" : "가까운 순서로"
        let how = switch by {
        case .ai: "AI가 정한 순서예요."
        case .off: "\(near) 정했어요."
        case .used: "이번 달 AI를 다 써서 \(near) 정했어요."
        case .broken: "AI에 연결하지 못해서 \(near) 정했어요."
        case nil: "직접 바꾼 순서예요."
        }
        return how + (lost.count < xs.count - 1 ? " 이동 시간은 거리로 어림한 값이라 실제와 다를 수 있어요." : "") + (lost.isEmpty ? "" : " 지도에서 찾지 못한 곳: \(lost.joined(separator: ", "))")
    }

    // MARK: 고를 것

    /// 내 메모장에서 그 제목 아래 적어 둔 것. 두 사람 것을 모두 본다
    private func notes(_ list: String) -> [String] {
        store.memories.filter { $0.day == nil && $0.list == list }.map(\.title).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }
    private func tab(_ w: Play.Way) -> some View {
        Button { way = w } label: {
            Text(w.name).type(15.5, .bold).foregroundStyle(way == w ? Color.canvas : .ink).padding(.horizontal, 14).frame(height: 40)
                .background(way == w ? Color.ink : .field, in: Capsule()).contentShape(Capsule())
        }
        .buttonStyle(Press()).accessibilityAddTraits(way == w ? .isSelected : [])
    }
    @ViewBuilder private func ideas(_ title: String, _ words: [String], _ items: Binding<[String]>) -> some View {
        let most = Play.most(way), left = words.filter { !items.wrappedValue.contains($0) }.prefix(12)
        if !left.isEmpty {
            Text(title).type(14, .semibold).foregroundStyle(Color.sub).padding(.horizontal, 4).padding(.top, 26).padding(.bottom, 10)
            Wrap(gap: 7) {
                ForEach(left, id: \.self) { w in
                    Button { withAnimation(.out(0.18)) { items.wrappedValue.append(w) } } label: {
                        HStack(spacing: 5) { Image(systemName: "plus").font(.system(size: 11, weight: .bold)).foregroundStyle(Color.sub); Text(w).type(15, .semibold) }
                            .padding(.leading, 11).padding(.trailing, 14).frame(height: 38).overlay { Capsule().strokeBorder(Color.hairline, lineWidth: 1.5) }.contentShape(Capsule())
                    }
                    .buttonStyle(Press()).accessibilityLabel("\(w) 넣기")
                }
            }
            .disabled(items.wrappedValue.count >= most).opacity(items.wrappedValue.count >= most ? 0.35 : 1)
        }
    }
}

extension Play.Way {
    var name: String { self == .wheel ? "룰렛" : self == .ladder ? "사다리타기" : "데이트 코스" }
}

/// 가는 순서와 시각. up 이 있으면 순서를 바꿀 수 있다
struct CourseList: View {
    @Environment(\.tone) private var tone
    var stops: [Course.Stop], up: ((Int) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(stops.enumerated()), id: \.element.name) { i, s in
                let next = i + 1 < stops.count ? stops[i + 1] : nil
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Say.clock(s.at)).type(13, .bold).monospacedDigit().foregroundStyle(Color.sub)
                        Text(s.name).type(17.5, .extrabold, -0.04).fixedSize(horizontal: false, vertical: true)
                        if let tip = s.tip { Text(tip).type(14).foregroundStyle(Color.sub).fixedSize(horizontal: false, vertical: true) }
                        if let move = next?.move { Text("\(next?.walk == true ? "걸어서" : "차나 지하철로") \(move)분쯤").type(13, .semibold).monospacedDigit().foregroundStyle(tone.oursDeep).padding(.top, 9) }
                    }
                    .padding(.bottom, next == nil ? 0 : 18).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                    if let up, i > 0 {
                        Button { up(i) } label: { Image(systemName: "arrow.up").font(.system(size: 14, weight: .bold)).frame(width: 38, height: 38).background(Color.canvas, in: Circle()).contentShape(Circle()) }
                            .buttonStyle(Press()).accessibilityLabel("\(s.name) 앞으로 옮기기")
                    }
                }
                .padding(.leading, 25)
                .overlay(alignment: .topLeading) {
                    VStack(spacing: 4) { Circle().fill(tone.ours).frame(width: 13, height: 13); if next != nil { Capsule().fill(tone.ours.opacity(0.45)).frame(width: 3) } }.padding(.top, 2).accessibilityHidden(true)
                }
            }
        }
    }
}

/// 적는 칸과, 지금까지 고른 것
private struct Picks: View {
    @Environment(\.tone) private var tone
    @Binding var items: [String]
    var hint: String, most: Int, longest = Play.longest
    @State private var typed = ""
    @FocusState private var typing: Bool

    var body: some View {
        let full = items.count >= most
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                TextField(hint, text: $typed, prompt: Text(full ? "\(most)개까지 넣을 수 있어요" : hint).foregroundStyle(Color.sub)).type(16.5, .medium).focused($typing).submitLabel(.done).autocorrectionDisabled()
                    .accessibilityLabel(hint).onSubmit { if !typed.trimmingCharacters(in: .whitespaces).isEmpty { add(); typing = true } }
                if !typed.allSatisfy(\.isWhitespace) { Button("넣기") { add() }.buttonStyle(.plain).type(15, .bold).foregroundStyle(tone.myInk).padding(.horizontal, 15).frame(height: 40).background(tone.mine, in: RoundedRectangle(cornerRadius: 14)) }
            }
            .padding(.leading, 16).padding(.trailing, 6).frame(height: 52).background(Color.field, in: RoundedRectangle(cornerRadius: 19)).disabled(full)
            if !items.isEmpty {
                Wrap(gap: 7) {
                    ForEach(items, id: \.self) { x in
                        Button { withAnimation(.out(0.18)) { items.removeAll { $0 == x } } } label: {
                            HStack(spacing: 7) { Text(x).type(15.5, .bold); Image(systemName: "xmark").font(.system(size: 10.5, weight: .heavy)).opacity(0.6) }
                                .foregroundStyle(Color.on).padding(.leading, 15).padding(.trailing, 12).frame(height: 40).background(tone.ours, in: Capsule()).contentShape(Capsule())
                        }
                        .buttonStyle(Press()).accessibilityLabel("\(x) 빼기")
                    }
                }
            }
        }
    }
    private func add() {
        let fresh = Play.items(typed, longest: longest).reduce(into: [String]()) { if !items.contains($1) && !$0.contains($1) { $0.append($1) } }
        withAnimation(.out(0.18)) { items += fresh.prefix(max(0, most - items.count)) }
        typed = ""
    }
}

/// 대화에 놓이는 놀이 한 판. 처음 볼 때 한 번 돌아가고, 그 뒤로는 결과가 그대로 보인다
struct PlayCard: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @Environment(\.covered) private var covered
    @Environment(\.accessibilityReduceMotion) private var calm
    var message: Message, play: Play
    @State private var ran: Double
    @State private var landed: Bool
    init(message: Message, play: Play) {
        self.message = message; self.play = play
        let still = message.played || play.way == .course // 코스는 돌아가는 것이 없다
        _ran = State(initialValue: still ? 1 : 0); _landed = State(initialValue: still)
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack { Text((play.way ?? .wheel).name); Spacer(minLength: 0); if let at = play.stops?.first?.at { Text("\(Say.short(at)) \(Say.week1(at))") } }.type(13.5, .bold).monospacedDigit().foregroundStyle(Color.sub)
            switch play.way {
            case .course: CourseList(stops: play.stops ?? [])
            case .ladder: ladder
            default: wheel
            }
        }
        .padding(.horizontal, 16).padding(.top, 13).padding(.bottom, 17).frame(maxWidth: play.way == .ladder && play.items.count > 4 ? 330 : 272)
        .background(Color.field, in: RoundedRectangle(cornerRadius: 24))
        .task(id: covered) { await run() }
    }
    private func run() async {
        if play.way == .course && !message.played { store.finish(message) }
        guard !covered, ran == 0 else { return }
        try? await Task.sleep(for: .milliseconds(400)) // 자리를 잡은 뒤에 돈다
        guard !Task.isCancelled else { return }
        if calm { ran = 1; end(); return }
        let turn: Animation = play.way == .ladder ? .timingCurve(0.35, 0, 0.45, 1, duration: 2.8) : .timingCurve(0.12, 0.62, 0.12, 1, duration: 3.6)
        withAnimation(turn.speed(Launch.speed)) { ran = 1 } completion: { end() }
    }
    private func end() {
        guard !landed else { return }
        Haptic.lift(); withAnimation(.forus) { landed = true; store.finish(message) }
    }

    @ViewBuilder private var wheel: some View {
        ZStack {
            Wheel(items: play.items, tone: tone, turn: play.turn ?? 0)
            Wheel(items: play.items, tone: tone, turn: play.turn ?? 0, keep: play.pick).opacity(landed ? 1 : 0)
        }
        .rotationEffect(.degrees(ran * (6 - (play.turn ?? 0)) * 360))
        .overlay { Circle().fill(Color.field).frame(width: 34, height: 34) }
        .overlay(alignment: .top) { Pointer().fill(Color.ink).frame(width: 22, height: 19).offset(y: -9) }
        .aspectRatio(1, contentMode: .fit)
        Text(play.items[play.pick]).type(25, .heavy, -0.05).multilineTextAlignment(.center).scaleEffect(landed ? 1 : 0.7).opacity(landed ? 1 : 0)
    }

    @ViewBuilder private var ladder: some View {
        let owners = play.owners ?? [], ends = owners.indices.map { play.path($0).last! }
        VStack(spacing: 8) {
            HStack(spacing: 0) { ForEach(Array(owners.enumerated()), id: \.offset) { _, o in face(o, 30).frame(maxWidth: .infinity) } }
            ZStack {
                Rails(play: play).stroke(Color.sub.opacity(0.32), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                ForEach(owners.indices, id: \.self) { i in
                    Trail(play: play, lane: i).trim(from: 0, to: ran).stroke(tone.line(owners[i] == message.mine), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                }
            }
            .frame(height: 172)
            HStack(alignment: .top, spacing: 4) {
                ForEach(Array(play.items.enumerated()), id: \.offset) { i, x in
                    let isMine = ends.firstIndex(of: i).map { owners[$0] == message.mine } ?? true
                    Text(x).type(13.5, .bold).lineLimit(x.count > 5 || x.contains(" ") ? 2 : 1).minimumScaleFactor(0.7).multilineTextAlignment(.center).foregroundStyle(landed ? (isMine ? tone.myInk : tone.yourInk) : .ink)
                        .padding(.horizontal, 3).padding(.vertical, 6).frame(maxWidth: .infinity).background(landed ? tone.bubble(isMine) : .canvas, in: RoundedRectangle(cornerRadius: 11))
                }
            }
            .padding(.horizontal, -8)
        }
        VStack(alignment: .leading, spacing: 8) {
            ForEach([message.mine, !message.mine], id: \.self) { starter in
                HStack(spacing: 9) { face(starter, 26); Text(play.share(starter: starter).joined(separator: ", ")).type(17, .extrabold, -0.04) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).opacity(landed ? 1 : 0)
    }
    /// starter 는 사다리를 시작한 사람이다
    private func face(_ starter: Bool, _ size: CGFloat) -> some View {
        let me = starter == message.mine
        return Avatar(name: me ? store.pair.me.name : store.partner, color: me ? tone.mine : tone.yours, size: size, ink: me ? tone.myInk : tone.yourInk)
    }
}

/// 룰렛 판. keep 이 있으면 그 칸만 남기고 흐리게 덮는다
private struct Wheel: View {
    var items: [String], tone: Tone, turn: Double, keep: Int? = nil
    var body: some View {
        Canvas { g, size in
            let n = items.count, r = size.width / 2, c = CGPoint(x: r, y: r), one = 360 / Double(n)
            for i in 0..<n where i != keep {
                var p = Path(); p.move(to: c); p.addArc(center: c, radius: r, startAngle: .degrees(one * Double(i) - 90), endAngle: .degrees(one * Double(i + 1) - 90), clockwise: false); p.closeSubpath()
                if keep != nil { g.fill(p, with: .color(.field.opacity(0.7))); continue }
                let (fill, ink) = paint(i, n); g.fill(p, with: .color(fill)); g.stroke(p, with: .color(.field), lineWidth: 2)
                // 둘레를 따라 적되, 멈췄을 때 아래쪽에 오는 글자는 거꾸로 읽히지 않게 돌려 적는다
                let at = one * (Double(i) + 0.5), low = cos((at - turn * 360) * .pi / 180) < -0.01
                var h = g; h.translateBy(x: c.x, y: c.y); h.rotate(by: .degrees(at)); h.translateBy(x: 0, y: -r * 0.7); if low { h.rotate(by: .degrees(180)) }
                let room = 1.4 * r * sin(.pi / Double(n)) * 0.84, most = max(2, Int(room / 10)), x = items[i]
                let t = h.resolve(Text(x.count > most ? String(x.prefix(most - 1)) + "…" : x).font(.custom("SUITE-ExtraBold", fixedSize: 18)).foregroundStyle(ink)), k = min(1, room / max(1, t.measure(in: CGSize(width: 1000, height: 100)).width))
                h.scaleBy(x: k, y: k); h.draw(t, at: .zero)
            }
        }
    }
    /// 내 색, 상대 색, 우리 색을 차례로 쓰되 처음과 끝이 같은 색으로 붙지 않게 한다
    private func paint(_ i: Int, _ n: Int) -> (Color, Color) {
        let k = i == n - 1 && n % 3 == 1 ? 1 : i % 3
        return k == 0 ? (tone.mine, tone.myInk) : k == 1 ? (tone.yours, tone.yourInk) : (tone.ours, .on)
    }
}
private struct Pointer: Shape {
    func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: r.midX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.closeSubpath() } }
}

private extension Play {
    func x(_ lane: Int, _ r: CGRect) -> CGFloat { r.minX + r.width * (CGFloat(lane) + 0.5) / CGFloat(items.count) }
    func y(_ row: Int, _ r: CGRect) -> CGFloat { r.minY + r.height * CGFloat(row + 1) / CGFloat((rungs?.count ?? 0) + 1) }
}
/// 색이 지나가기 전의 사다리
private struct Rails: Shape {
    var play: Play
    func path(in r: CGRect) -> Path {
        Path { p in
            for i in play.items.indices { p.move(to: CGPoint(x: play.x(i, r), y: r.minY)); p.addLine(to: CGPoint(x: play.x(i, r), y: r.maxY)) }
            for (j, g) in (play.rungs ?? []).enumerated() { p.move(to: CGPoint(x: play.x(g, r), y: play.y(j, r))); p.addLine(to: CGPoint(x: play.x(g + 1, r), y: play.y(j, r))) }
        }
    }
}
/// 한 줄에서 출발해 내려가는 길. 가로줄은 두 사람이 엇갈려 지나가므로 위아래로 조금 비켜 그린다
private struct Trail: Shape {
    var play: Play, lane: Int
    func path(in r: CGRect) -> Path {
        let way = play.path(lane)
        return Path { p in
            p.move(to: CGPoint(x: play.x(lane, r), y: r.minY))
            for j in 1..<max(way.count, 1) where way[j] != way[j - 1] {
                let y = play.y(j - 1, r) + (way[j] > way[j - 1] ? -2.5 : 2.5)
                p.addLine(to: CGPoint(x: play.x(way[j - 1], r), y: y)); p.addLine(to: CGPoint(x: play.x(way[j], r), y: y))
            }
            p.addLine(to: CGPoint(x: play.x(way.last ?? lane, r), y: r.maxY))
        }
    }
}
