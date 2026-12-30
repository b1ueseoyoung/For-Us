import ForUSCore
import SwiftUI

/// 이어진 뒤의 앱 전체. 전송, 꾹 누르기, 기억하기의 모션은 두 탭 위에 겹쳐서 그린다.
struct HomeView: View {
    enum Tab { case chat, memory }
    enum Place { case calendar, notes }

    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var tab = Tab.chat
    @State private var place = Place.calendar
    @State private var draft = ""
    @State private var news = false
    /// 대화를 쓰느라 키보드가 올라와 있다. 그동안 위쪽 띠를 접어서 대화를 더 보여 준다
    @State private var typing = false
    @State private var spots = Spots()
    @State private var flight: Flight?
    @State private var focus: Focus?
    @State private var dim = false
    @State private var shining: UUID?
    @State private var spark: Spark?
    @State private var toast: Toast?
    @State private var path: [Page] = []
    @State private var jump: UUID?
    @State private var shown: Shown?
    @State private var event: Shown?
    @State private var report: Term?
    /// 같이 정하기 시트에서 먼저 보일 놀이
    @State private var deciding: Play.Way?
    /// 크게 보고 있는 사진
    @State private var photo: Shot?
    /// 시트가 다 내려간 뒤에 할 일. 지운 것을 시트가 다시 읽지 않게 한다
    @State private var after: (() -> Void)?
    /// AI 를 써도 되는지 묻고 있는 말
    @State private var asking: Message?
    /// 신고하려고 고른 말
    @State private var flagging: Message?
    /// AI 가 정리하고 있는 말
    @State private var working: UUID?

    var body: some View {
        NavigationStack(path: $path) {
            home.toolbar(.hidden, for: .navigationBar).navigationDestination(for: Page.self) { p in
                screen(p).overlay(alignment: .bottom) { if let toast { ToastView(toast: toast).padding(.horizontal, 16).padding(.bottom, 24).id(toast.id) } }
            }
        }
        .tint(Color.ink).environment(\.covered, report != nil)
        .sheet(item: $shown, onDismiss: { let run = after; after = nil; run?() }) { x in DetailView(x: x) { a in after = { act(a) }; shown = nil } }
        .sheet(item: $event) { CalendarSheet(plan: $0).ignoresSafeArea() }
        .fullScreenCover(item: $report) { ReportView(term: $0) }
        .fullScreenCover(item: $photo) { PhotoPage(shot: $0) }
        .sheet(item: $deciding, onDismiss: { let run = after; after = nil; run?() }) { w in DecideSheet(way: w) { p in after = { play(p) }; deciding = nil } }
        .sheet(item: $asking, onDismiss: { let run = after; after = nil; run?() }) { m in ConsentSheet { after = { remember(m) }; asking = nil } }
        .sheet(item: $flagging, onDismiss: { let run = after; after = nil; run?() }) { m in FlagSheet(message: m) { leave in if leave { after = unlink }; flagging = nil } }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in if tab == .chat && path.isEmpty { fold(true) } }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in fold(false) }
        .onChange(of: store.knocks) { path = []; report = nil; photo = nil; shown = nil; event = nil; deciding = nil; flagging = nil; toast = nil; go(.chat) }
        .task { if store.live && store.prefs.bell { await Notify.ask() }; await store.count() }
    }
    @ViewBuilder private func screen(_ p: Page) -> some View {
        switch p {
        case .me: MeView { path.append($0) }
        case .past: PastView { report = $0 }
        case .partner: PartnerView { path.append($0) }
        case .us: UsView()
        case .memo(let aboutMe): MemoView(aboutMe: aboutMe, detail: detail)
        case .settings: SettingsView { path.append($0) }
        case .look: LookView()
        case .pro: ProView { path.append($0) }
        case .privacy: LegalView(paper: .privacy)
        case .terms: LegalView(paper: .terms)
        }
    }
    private func detail(_ id: UUID) { toast = nil; shown = store.memory(id).map(Shown.init) }
    private func dismissed(_ term: Term) {
        withAnimation(.out(0.28)) { store.edit { $0.shut = term.id } }
        show("\(term.season.name) 리포트는 내 프로필에 있어요", .init(title: "되돌리기") { toast = nil; withAnimation(.out(0.28)) { store.edit { $0.shut = nil } } })
    }
    private func added(_ id: UUID) {
        guard let x = store.memory(id).map(Shown.init), let at = x.when?.at else { return }
        show("두 사람 달력에 넣었어요", Say.left(at) < 0 ? nil : .init(title: "캘린더에 추가") { toast = nil; event = x })
    }
    private func act(_ a: DetailView.Act) {
        switch a {
        case .jump(let id):
            guard store.reveal(id) else { show("이 기기에 없는 말이에요"); return }
            path = []; go(.chat); jump = id
        case .calendar(let x): event = x
        case .forget(let id):
            guard let x = store.memory(id) else { return }
            let undo = store.forget(x)
            show("지웠어요", .init(title: "되돌리기") { toast = nil; undo() })
        }
    }

    private var home: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    HeadView(tab: tab, news: news, folded: typing && tab == .chat, spots: spots, open: { hush(); toast = nil; path.append($0) }) { go($0) }
                    switch tab {
                    case .chat: ChatView(draft: $draft, jump: $jump, spots: spots, hidden: hidden, flying: flight?.id, shining: shining, working: working, send: send, landed: landed, lift: lift, nudge: nudge, enlarge: enlarge, decide: decide).chatSize()
                        .environment(\.covered, !path.isEmpty || report != nil || photo != nil || deciding != nil || store.shut)
                    case .memory: MemoryView(place: $place, open: { toast = nil; path.append($0) }, detail: detail, enlarge: enlarge, added: added, report: { toast = nil; report = $0 }, dismissed: dismissed)
                    }
                }
                .blur(radius: dim ? 20 : 0)
                .accessibilityHidden(focus != nil)
                Color.canvas.opacity(dim ? 0.46 : 0).ignoresSafeArea().allowsHitTesting(false)
                if let focus { FocusView(focus: focus, size: geo.size, saved: store.memory(of: focus.message), goes: goes(focus.message), flags: !focus.message.mine && store.pair.ended != true, open: $dim) { act($0, focus.message) }.id(focus.message.id) }
                if let f = flight, let to = f.to { FlightView(flight: f, to: to) { flight = nil }.chatSize().id(f.id) }
                if let spark { SparkView(spark: spark, color: tone.ours) }
                if let toast { ToastView(toast: toast).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).padding(.horizontal, 16).padding(.bottom, 76).id(toast.id) }
            }
        }
        .coordinateSpace(.named("home"))
    }
    private var hidden: UUID? { focus?.message.id ?? flight?.id }

    /// 키보드를 내린다. 올려 둔 채 다른 화면에 다녀오면 키보드가 저절로 다시 올라와 입력칸을 덮는다
    private func hush() { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
    private func fold(_ on: Bool) { if typing != on { withAnimation(calm ? nil : .out(0.25)) { typing = on } } }
    private func go(_ t: Tab) {
        withAnimation(nil) { tab = t }
        if t == .memory { news = false }
    }
    private func show(_ text: String, _ action: Toast.Action? = nil) {
        let t = Toast(text: text, action: action)
        withAnimation(.forus) { toast = t }
        Task { try? await Task.sleep(for: .seconds(action == nil ? 2.6 : 4.5)); if toast?.id == t.id { withAnimation(.out(0.2)) { toast = nil } } }
    }

    // MARK: 전송 — 입력창의 글자가 그대로 말풍선이 되어 솟아오른다

    private func send(_ text: String) {
        Haptic.send()
        withAnimation(calm ? nil : .forus) {
            let m = store.send(text: text)
            if !calm { flight = Flight(id: m.id, text: text, from: spots.input) }
        }
    }
    // MARK: 같이 정하기 — 시트가 내려간 뒤에 대화에서 돌아간다

    private func decide(_ w: Play.Way) {
        hush()
        toast = nil; deciding = w
    }
    private func play(_ p: Play) { Haptic.send(); withAnimation(calm ? nil : .forus) { _ = store.send(play: p) } }
    private func nudge(_ n: Nudge, _ m: Message) {
        switch n {
        case .keep: remember(m)
        case .start(let w): decide(w)
        case .again: if let p = m.play?.again { play(p) }
        case .book:
            guard let x = withAnimation(.forus, { store.book(m) }) else { return }
            Haptic.send(); if tab == .chat { news = true }
            show("두 사람 달력에 넣었어요", .init(title: "보기") { find(x) })
        }
    }

    private func landed(_ id: UUID, _ frame: CGRect) { if flight?.id == id && flight?.to == nil { flight?.to = frame } }

    // MARK: 꾹 누르기

    private func lift(_ m: Message) {
        guard focus == nil, flight == nil, m.game == nil || m.played, let frame = spots.bubbles[m.id] else { return }
        Haptic.lift(); toast = nil
        focus = Focus(message: m, frame: frame)
    }
    private func act(_ a: Focus.Action, _ m: Message) {
        focus = nil
        switch a {
        case .none: break
        case .react(let e): withAnimation(.forus) { store.react(m, e) }
        case .copy: UIPasteboard.general.string = store.result(m) ?? m.text; show("복사했어요")
        case .remember: remember(m)
        case .book: nudge(.book, m)
        case .find(let x): find(x)
        case .save:
            guard let data = m.photo else { return }
            Task { show(await Album.save(data)) }
        case .flag: hush(); flagging = m
        case .share: if let image = m.photo.flatMap(UIImage.init(data:)) { Share.open(image) }
        }
    }
    private func unlink() { Task { do { try await store.unlink() } catch { show("지금은 할 수 없어요. 인터넷이 끊겼을 수 있어요.") } } }
    private func enlarge(_ m: Message) {
        guard focus == nil, let shot = Shot(m, who: m.mine ? "나" : store.partner) else { return }
        hush(); toast = nil; photo = shot
    }
    /// ‘기억하기’를 누르면 어디로 가고 누가 보는지
    private func goes(_ m: Message) -> String? {
        guard let text = m.text else { return nil }
        if Remember.detect(text, at: m.at) == .plan { return "두 사람 달력에" }
        return store.thinks && store.pair.ai != false ? "약속이면 두 사람 달력에" : "나만 보는 메모장에"
    }

    // MARK: 기억하기 — 테두리로 빛이 지나가고, 기억함 탭으로 날아간다

    private func remember(_ m: Message) {
        guard store.memory(of: m) == nil, working == nil else { return }
        if store.shouldAsk { hush(); asking = m; return }
        working = m.id; toast = nil
        Task {
            defer { working = nil }
            let ai = store.sends
            var item: Remember.Item?
            if ai {
                if calm { show("정리하고 있어요") }
                let glow = Task { while !calm && !Task.isCancelled { await shine(m); try? await Task.sleep(for: .seconds(0.2)) } } // 답이 올 때까지 빛이 돈다
                item = await store.think(m); glow.cancel(); await glow.value
            } else if !calm { await shine(m) }
            if !calm, let b = spots.bubbles[m.id] {
                let s = Spark(from: CGPoint(x: b.midX, y: b.midY), to: CGPoint(x: spots.memoryTab.maxX + 5, y: spots.memoryTab.minY + 11)); spark = s
                try? await Task.sleep(for: .seconds(0.34 / Launch.speed)); if spark?.id == s.id { spark = nil }
            }
            guard let x = withAnimation(.forus, { store.remember(m, as: item) }) else { return }
            if tab == .chat { news = true }
            if ai && item == nil && store.plus.left == 0 {
                show("이번 달 AI를 다 써서 휴대폰에서 정리했어요", store.shop == nil ? nil : .init(title: "더 쓰기") { toast = nil; path.append(.pro) }); return
            }
            show(x.day != nil ? "두 사람 달력에 넣었어요" : "나만 보는 메모 ‘\(x.list ?? "")’에 적었어요", .init(title: "보기") { find(x) })
        }
    }
    private func shine(_ m: Message) async { shining = m.id; try? await Task.sleep(for: .seconds(0.3 / Launch.speed)); shining = nil }
    private func find(_ x: Memory) { toast = nil; place = x.day != nil ? .calendar : .notes; go(.memory) }
}

/// 모션이 출발하고 도착할 자리. 화면을 다시 그리게 하지 않으려고 관찰하지 않는 상자에 둔다
@MainActor final class Spots {
    var bubbles: [UUID: CGRect] = [:]
    var input = CGRect.zero
    var memoryTab = CGRect.zero
}
struct Flight { var id: UUID, text: String, from: CGRect; var to: CGRect? }
struct Spark { let id = UUID(); var from: CGPoint, to: CGPoint }
struct Focus {
    enum Action { case none, react(String), copy, remember, book, find(Memory), save, share, flag }
    var message: Message, frame: CGRect
}
struct Toast { struct Action { var title: String, run: () -> Void }; let id = UUID(); var text: String; var action: Action? }

private struct FlightView: View {
    @Environment(\.tone) private var tone
    var flight: Flight, to: CGRect, done: () -> Void
    @State private var up = false
    @State private var inked = false

    var body: some View {
        BubbleText(text: flight.text, mine: true).frame(width: to.width, height: to.height)
            .background(inked ? tone.mine : .field, in: BubbleShape(mine: true, first: true))
            .offset(x: up ? to.minX : flight.from.minX, y: up ? to.minY : flight.from.midY - to.height / 2)
            .allowsHitTesting(false).accessibilityHidden(true)
            .onAppear {
                withAnimation(.linear(duration: 0.07).speed(Launch.speed)) { inked = true }
                withAnimation(.forus) { up = true } completion: { done() }
            }
    }
}

private struct SparkView: View {
    var spark: Spark, color: Color
    @State private var there = false
    var body: some View {
        Circle().fill(color).frame(width: 13, height: 13).scaleEffect(there ? 0.7 : 1).position(there ? spark.to : spark.from)
            .allowsHitTesting(false).accessibilityHidden(true).onAppear { withAnimation(.forus) { there = true } }
    }
}

private struct ToastView: View {
    var toast: Toast
    var body: some View {
        HStack(spacing: 14) {
            Text(toast.text).type(14.5, .semibold)
            if let a = toast.action { Button(a.title, action: a.run).buttonStyle(.plain).type(14.5, .extrabold).fixedSize() }
        }
        .foregroundStyle(Color.canvas).padding(.horizontal, 18).padding(.vertical, 13)
        .background(Color.ink, in: RoundedRectangle(cornerRadius: 18)).shadow(color: .black.opacity(0.16), radius: 17, y: 10)
        .transition(.offset(y: 16).combined(with: .opacity))
        .accessibilityElement(children: .combine).onAppear { AccessibilityNotification.Announcement(toast.text).post() }
    }
}

/// 꾹 누른 말풍선만 떠오르고, 위에 반응, 아래에 할 일이 펼쳐진다
private struct FocusView: View {
    @Environment(\.tone) private var tone
    var focus: Focus, size: CGSize, saved: Memory?, goes: String?, flags: Bool
    @Binding var open: Bool
    var finish: (Focus.Action) -> Void
    private static let emoji = ["❤️", "👍", "😂", "😮", "😢"]

    var body: some View {
        let m = focus.message, r = focus.frame, mine = m.mine
        let note = saved == nil && m.game == nil ? goes : nil, menu = !m.isPhoto || m.hasPhoto
        let menuHeight: CGFloat = !menu ? 0 : (m.game != nil && m.play?.way != .course ? 89 : note == nil ? 135 : 151) + (flags ? 46 : 0), floor = size.height - 8
        let y = max(76, min(r.minY, floor - menuHeight - 12 - r.height))
        let left = { (w: CGFloat) in min(max(mine ? r.maxX - w : r.minX, 10), size.width - w - 10) }
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(Rectangle()).ignoresSafeArea().onTapGesture { close(.none) }.accessibilityLabel("닫기").accessibilityAddTraits(.isButton)
            BubbleBody(message: m, first: true).chatSize().frame(width: r.width, height: r.height)
                .compositingGroup().shadow(color: .black.opacity(open ? 0.28 : 0), radius: 18, y: 14) // 묶지 않으면 안에 든 그림에도 그림자가 따로 진다
                .scaleEffect(open ? 1.03 : 0.97, anchor: mine ? .trailing : .leading).offset(x: r.minX, y: open ? y : r.minY)
            HStack(spacing: 0) {
                ForEach(Array(Self.emoji.enumerated()), id: \.offset) { i, e in
                    Button { close(.react(e)) } label: {
                        Text(e).font(.system(size: 26)).frame(width: 46, height: 46)
                            .background(m.myEmoji == e ? tone.mine : .clear, in: RoundedRectangle(cornerRadius: 15))
                    }
                    .buttonStyle(Press()).offset(y: open ? 0 : 10 + CGFloat(i) * 5)
                    .accessibilityLabel("\(e) 반응").accessibilityAddTraits(m.myEmoji == e ? .isSelected : [])
                }
            }
            .padding(5).background(Color.raised, in: RoundedRectangle(cornerRadius: 20)).modifier(Pop(open: open, anchor: mine ? .bottomTrailing : .bottomLeading))
            .offset(x: left(240), y: y - 70)
            if menu {
                VStack(alignment: .leading, spacing: 0) {
                    if m.isPhoto {
                        item("저장", "square.and.arrow.down", .save); item("공유", "square.and.arrow.up", .share)
                    } else {
                        if let saved { item(saved.day != nil ? "달력에서 보기" : "메모장에서 보기", "bookmark", .find(saved)) }
                        else if m.play?.way == .course { item("두 사람 달력에 넣기", "calendar", .book) } else if m.game == nil { item("기억하기", nil, .remember, note) }
                        item("복사", "square.on.square", .copy)
                    }
                    if flags { item("신고", "flag", .flag) }
                    Text("\(Say.stamp(m.at)) \(Say.clock(m.at))").type(12.5).foregroundStyle(Color.sub).padding(.horizontal, 13).frame(height: 31)
                }
                .padding(6).frame(width: 224, alignment: .leading).background(Color.raised, in: RoundedRectangle(cornerRadius: 20))
                .modifier(Pop(open: open, anchor: mine ? .topTrailing : .topLeading))
                .offset(x: left(224), y: min(y + r.height + 12, floor - menuHeight))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .onAppear { withAnimation(.forus) { open = true } }
        .accessibilityAddTraits(.isModal).accessibilityAction(.escape) { close(.none) }
    }
    private func item(_ title: String, _ icon: String?, _ a: Focus.Action, _ note: String? = nil) -> some View {
        Button { close(a) } label: {
            HStack(spacing: 12) {
                if let icon { Image(systemName: icon).font(.system(size: 17, weight: .medium)).frame(width: 21) } else { Text("✦").font(.system(size: 19)).foregroundStyle(tone.oursDeep).frame(width: 21).accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).type(16.5, icon == nil ? .extrabold : .semibold)
                    if let note { Text(note).type(12.5, .semibold).foregroundStyle(Color.sub).lineLimit(1).minimumScaleFactor(0.8) }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 13).frame(height: note == nil ? 46 : 62).contentShape(Rectangle())
        }
        .buttonStyle(Press()).accessibilityLabel(title).accessibilityHint(note ?? "")
    }
    private func close(_ a: Focus.Action) {
        guard open else { return }
        withAnimation(.out(0.18)) { open = false } completion: { finish(a) }
    }
    private struct Pop: ViewModifier {
        var open: Bool, anchor: UnitPoint
        func body(content: Content) -> some View { content.shadow(color: .black.opacity(0.16), radius: 17, y: 10).scaleEffect(open ? 1 : 0.5, anchor: anchor).opacity(open ? 1 : 0) }
    }
}

/// 위쪽: 탭 한 줄과 두 사람의 띠. 두 색이 겹친 자리가 우리 색이다
private struct HeadView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    var tab: HomeView.Tab, news: Bool, folded: Bool, spots: Spots, open: (Page) -> Void, go: (HomeView.Tab) -> Void

    var body: some View {
        VStack(spacing: folded ? 0 : 8) {
            HStack(spacing: 16) {
                button("채팅", .chat)
                button("기억함", .memory)
                    .overlay(alignment: .topTrailing) { if news { Circle().fill(tone.ours).frame(width: 8, height: 8).offset(x: 9, y: 7).accessibilityLabel("새 소식 있음") } }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("home")) } action: { spots.memoryTab = $0 }
                Spacer()
                Button { open(.me) } label: { Avatar(name: store.pair.me.name, color: tone.mine, size: 34, ink: tone.myInk).padding(3).overlay { Circle().strokeBorder(tone.mine, lineWidth: 2) }.contentShape(Circle()) }
                    .buttonStyle(Press()).accessibilityLabel("내 프로필")
            }
            .frame(height: 40).padding(.horizontal, 2)
            // 접을 때는 탭 줄 밑으로 밀려 올라가며 사라진다. 숨기기만 하면 화면을 읽어 주는 기능에는 단추가 남는다
            ZStack(alignment: .bottom) { if !folded { band.transition(.opacity) } }.frame(maxWidth: .infinity).frame(height: folded ? 0 : Self.tall, alignment: .bottom).clipped()
        }
        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 10)
        .background(alignment: .bottom) { LinearGradient(colors: [.canvas, .canvas.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 16).offset(y: 16) }
        .zIndex(1)
    }
    private func button(_ title: String, _ t: HomeView.Tab) -> some View {
        Button { go(t) } label: { Text(title).type(24, tab == t ? .heavy : .bold, -0.05).foregroundStyle(tab == t ? Color.ink : .sub.opacity(0.8)).frame(height: 40) }
            .buttonStyle(.plain).accessibilityAddTraits(tab == t ? .isSelected : [])
    }

    static let tall: CGFloat = 46
    private var band: some View {
        HStack(spacing: -26) {
            Button { open(.partner) } label: { HStack(spacing: 8) {
                Avatar(name: store.partner, color: .white.opacity(0.6), size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text(store.partner).type(15.5, .extrabold, -0.035)
                    if !store.pair.you.line.isEmpty { Text(store.pair.you.line).type(12.5, .medium) }
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(tone.yourInk).padding(.leading, 5).padding(.trailing, 30).frame(maxWidth: .infinity).frame(height: Self.tall).background(tone.yours, in: Capsule()) }.buttonStyle(.plain)
            Button { open(.us) } label: { VStack(alignment: .leading, spacing: 0) {
                Text("\(store.dayNumber)일째").type(15.5, .extrabold, -0.035).monospacedDigit()
                Text(next).type(12.5, .medium).monospacedDigit()
            }
            .foregroundStyle(tone.myInk).padding(.leading, 38).padding(.trailing, 16).frame(maxWidth: .infinity, alignment: .leading).frame(height: Self.tall).background(tone.mine, in: Capsule()) }.buttonStyle(.plain)
        }
        .lineLimit(1)
        .overlay { // 두 띠의 둥근 끝이 겹친 자리. 화면 너비와 상관없이 한가운데다
            GeometryReader { g in
                let h = Self.tall, mid = g.size.width / 2
                Path(ellipseIn: CGRect(x: mid + 13 - h, y: 0, width: h, height: h)).intersection(Path(ellipseIn: CGRect(x: mid - 13, y: 0, width: h, height: h))).fill(tone.ours)
            }
            .allowsHitTesting(false)
        }
        .frame(height: Self.tall)
    }
    private var next: String {
        let today = Calendar.current.startOfDay(for: .now)
        if let p = store.memories.filter({ ($0.day ?? .distantPast) >= today }).min(by: { $0.day! < $1.day! }), let d = p.day { return "\(Say.left(d) < 7 ? Say.weekday(d) : Say.short(d)) \(p.name)" }
        guard let m = Dates.milestones(start: store.pair.start ?? .now, now: .now, births: store.births).first else { return "" }
        return m.left == 0 ? "오늘 \(m.label)" : "\(m.label)까지 \(m.left)일"
    }
}

extension Store {
    var births: [Dates.Birthday] {
        [pair.me.birth.map { .init(label: "내 생일", date: $0) }, pair.you.birth.map { .init(label: "\(partner) 생일", date: $0) }].compactMap { $0 }
    }
}
