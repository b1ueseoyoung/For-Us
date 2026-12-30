import ForUSCore
import SwiftUI

/// 리포트 하나를 그리는 데 필요한 것. 세는 일은 화면 밖에서 한다
struct Report {
    /// 리포트에 쓸 수 있는 사진. own 은 대화에 없이 직접 올린 것
    struct Pic: Identifiable { var id: UUID, own: Bool }
    var recap: Recap, stage: Stage, pics: [Pic]
    let stamp = UUID().uuidString

    /// side 는 사진을 읽는 크기, few 는 쓸 사진 수
    @MainActor static func make(_ term: Term, _ store: Store, today: Bool = false, few: Int = 5, side: Int = 1280) async -> Report {
        let found = store.messages(in: term).filter { !$0.missing && !$0.lost && $0.game == nil }, me = store.pair.me, you = store.pair.you
        let talks = found.map { Talk(id: $0.id, mine: $0.mine, at: $0.at, text: $0.text?.oneLine, emoji: [$0.myEmoji, $0.yourEmoji].compactMap { $0 }) }, walks = store.walks
        let recap = await Task.detached { Recap(talks, plans: walks, term: term) }.value
        let mine = store.prints(in: term), cover = store.pair.cover
        var pics = mine.map { Pic(id: $0.id, own: true) } + recap.photos.map { Pic(id: $0, own: false) }
        if let i = pics.firstIndex(where: { $0.id == cover }) { pics.insert(pics.remove(at: i), at: 0) } // 고른 사진을 맨 앞에 쓴다
        let picked = pics.prefix(few).compactMap { p in store.picture(p.id).map { (pic: p, data: $0) } }, files = picked.map { $0.data }
        let pictures = await Task.detached { files.map { Shrink.image($0, side).map { UIImage(cgImage: $0) } } }.value
        let shown = Dictionary(zip(picked.map { $0.pic.id }, pictures).compactMap { k, v in v.map { (k, $0) } }) { a, _ in a }

        func person(_ mine: Bool) -> Stage.Person { let c = mine ? me.tint.look : you.tint.beside(me.tint); return .init(mine: mine, name: mine ? me.name : store.partner, fill: term.season == .autumn || term.season == .winter ? c.lit : c.fill, deep: c.deep, wash: c.wash) }
        var s = Stage(left: person(false), right: person(true), ours: Tint.ours(me.tint, you.tint).fill, together: "\(store.dayNumber)일째", season: term.season, year: term.year, range: term.range)
        s.photos = pictures.compactMap { $0 }
        s.bits = found.map { .init(mine: $0.mine, text: $0.text?.oneLine, photo: shown[$0.id]) }
        s.today = today
        func walk(_ m: Message) -> String? { recap.walks.first { Calendar.current.isDate($0.at, inSameDayAs: m.at) }?.label }
        for (p, image) in zip(picked, pictures) where image != nil {
            let m = found.first { $0.id == p.pic.id }
            s.notes.append(Stage.Note(label: m.flatMap { walk($0) } ?? "", date: m.map { Term.dot($0.at) } ?? ""))
        }
        if let first = picked.first {
            if let m = found.first(where: { $0.id == first.pic.id }) {
                let hearts = [m.myEmoji, m.yourEmoji].compactMap { $0 }.count
                s.best = walk(m) ?? "이 장면"; s.bestNote = Say.short(m.at) + (hearts > 0 ? ", 반응 \(hearts)개" : "")
            } else { s.best = "직접 고른 장면" }
        }
        return Report(recap: recap, stage: s, pics: pics)
    }

    /// 공유할 그림. 내가 부르는 이름 대신 본명을 쓴다
    @MainActor func picture(_ id: String, partner: String) -> UIImage? {
        let s = safe(partner)
        return Slide.all(recap, s).first { $0.id == id }.flatMap { slide in image { slide.draw($0, 2e4, s, .init()) } }
    }
    /// 고른 모양으로 그린 그림
    @MainActor func picture(_ format: Format, partner: String, show: Set<Part>, line: String) -> UIImage? {
        var s = safe(partner); s.show = show; s.line = line
        let made = s, d = recap
        return image { made.keepsake($0, format, d) }
    }
    private func safe(_ partner: String) -> Stage { var s = stage; s.safe = true; s.left.name = partner; s.H = 1920; s.top = 130; s.bottom = 1790; return s }
    @MainActor private func image(_ draw: @escaping (GraphicsContext) -> Void) -> UIImage? {
        let r = ImageRenderer(content: Canvas { g, size in var g = g; g.scaleBy(x: size.width / Paint.W, y: size.width / Paint.W); draw(g) }.frame(width: 360, height: 640))
        r.scale = 3; r.isOpaque = true
        return r.uiImage
    }
}

extension Term {
    private var last: Date { to.addingTimeInterval(-1) }
    static func dot(_ d: Date) -> String { let c = Calendar.current.dateComponents([.month, .day], from: d); return "\(c.month!).\(c.day!)" }
    /// "9.1 - 11.30"
    var range: String { let a = Term.dot(from), b = Term.dot(last); return a == b ? a : "\(a) - \(b)" }
    var months: String { "\(Calendar.current.component(.month, from: from))월부터 \(Calendar.current.component(.month, from: last))월까지" }
}

extension Store {
    /// 배너로 알릴 지난 계절. 계절이 바뀌고 두 주 동안만 있고, 지우면 이 폰에는 다시 뜨지 않는다
    var news: Term? {
        let cal = Calendar.current, t = Launch.season.flatMap { s in Term.past(.now, since: cal.date(byAdding: .year, value: -1, to: .now)!).first { $0.season == s } } ?? Term.fresh(.now)
        return t.flatMap { $0.id == pair.shut || count(in: $0).all == 0 ? nil : $0 }
    }
    var pastTerms: [Term] { began.map { Term.past(.now, since: $0) } ?? [] }
    /// 두 사람 달력에 있는 약속. 나만 보는 메모는 리포트에 넣지 않는다
    var walks: [Recap.Walk] { memories.compactMap { x in x.day.map { .init(at: $0, label: x.name) } }.sorted { $0.at < $1.at } }
}

/// 누르면 그 계절의 리포트가 열리는 카드. 배너와 지난 리포트가 함께 쓴다
struct SeasonCard: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.covered) private var covered
    var term: Term
    var news = false, still = false
    var open: () -> Void
    @State private var stage: Stage?
    @State private var born = Date.now

    var body: some View {
        let n = store.count(in: term), dark = term.season == .autumn || term.season == .winter
        Button(action: open) {
            GeometryReader { geo in
                HStack(spacing: 0) {
                    Color.clear.frame(width: geo.size.width * 0.41 + 6)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(news ? "\(term.season.name) 리포트가\n나왔어요" : term.season.name).type(news ? 21 : 25, .heavy, -0.05).lineSpacing(1)
                        if !news { Text(term.months).type(13.5, .bold, -0.03) }
                        Text("메시지 \(Paint.num(n.all))개" + (n.photos > 0 ? ", 사진 \(n.photos)장" : "")).type(13.5, .bold, -0.03).padding(.top, news ? 3 : 0)
                    }
                    .monospacedDigit().multilineTextAlignment(.leading).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }
            }
            .foregroundStyle(dark ? Color.white : .on).background { picture }.background(blank)
            .frame(height: 128).clipShape(RoundedRectangle(cornerRadius: 26)).contentShape(RoundedRectangle(cornerRadius: 26))
        }
        .buttonStyle(Press())
        .task(id: "\(term.id) \(n.all) \(store.pair.me.tint) \(store.pair.you.tint) \(store.pair.cover?.uuidString ?? "")") { stage = await Report.make(term, store, few: 1, side: 480).stage; born = .now }
    }
    /// 그림이 준비되는 짧은 동안 깔아 두는 색. 그림의 바탕과 같아서 바뀌는 것이 보이지 않는다
    private var blank: Color {
        let me = store.pair.me.tint.look, you = store.pair.you.tint.beside(store.pair.me.tint)
        return Color(Stage.bg(term.season, you.fill, me.fill, you.deep, me.deep))
    }
    @ViewBuilder private var picture: some View {
        if let stage {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: calm || still || covered)) { time in
                let t = calm || still ? 2e4 : time.date.timeIntervalSince(born) * 1000 * Launch.speed
                Canvas { g, size in
                    var g = g, s = stage; let k = size.width / Paint.W
                    s.H = size.height / k; g.scaleBy(x: k, y: k); s.banner(g, t)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

/// 지난 리포트. 내 프로필에서 연다
struct PastView: View {
    @Environment(Store.self) private var store
    var open: (Term) -> Void

    var body: some View {
        let all = store.pastTerms.filter { store.count(in: $0).all > 0 }, now = Term.at(.now), next = Term.at(.now, back: -1)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(all) { t in
                    if t.id == all.first(where: { $0.year == t.year })?.id { Text("\(String(t.year))년").type(20, .extrabold, -0.045).padding(.top, 8).padding(.horizontal, 2) }
                    SeasonCard(term: t, still: t.id != all.first?.id) { open(t) } // 맨 위의 것만 움직인다
                }
                Text((all.isEmpty ? "아직 끝난 계절이 없어요. " : "") + "이번 \(now.season.name) 리포트는 \(Say.short(next.from))에 나와요.").type(14.5).foregroundStyle(Color.sub).padding(.top, 10).padding(.horizontal, 2)
            }
            .padding(.horizontal, 16).padding(.bottom, 56)
        }
        .scrollIndicators(.hidden).page("지난 리포트")
    }
}

/// 넘겨 보는 동안의 시각과 자리
@MainActor @Observable final class Reel {
    private(set) var slides: [Slide] = []
    private(set) var i = 0
    private(set) var t = 0.0
    private(set) var wipe = 1.0
    private(set) var way = 1.0
    private(set) var before: (i: Int, t: Double)?
    var held = false
    @ObservationIgnored var calm = false
    @ObservationIgnored private(set) var memos: [Slide.Memo] = []
    @ObservationIgnored private var last: Date?

    var slide: Slide? { slides.indices.contains(i) ? slides[i] : nil }
    /// 퀴즈의 답을 기다리는 중인지. memos 는 화면이 지켜보지 않으므로 따로 적어 둔다
    private(set) var waiting = false
    private func look() { waiting = slide?.question != nil && memos[i].pick == nil }
    /// 지금 장이 얼마나 지났는지
    var part: Double {
        guard let s = slide, s.ms > 0 else { return 1 }
        if s.question != nil { return memos[i].pick == nil ? min(0.4, t / 9e3) : min(1, 0.4 + 0.6 * (t - memos[i].at) / s.ms) }
        return min(1, t / s.ms)
    }
    func start(_ s: [Slide]) { slides = s; memos = s.map { _ in .init() }; i = 0; t = calm ? 2e4 : 0; wipe = 1; look() }
    /// 사진을 바꾸고 돌아왔을 때. 보던 장에 그대로 머문다
    func swap(_ s: [Slide]) {
        let id = slide?.id, old = slides, kept = memos
        memos = s.map { n in old.firstIndex { $0.id == n.id }.map { kept[$0] } ?? .init() }
        slides = s; i = s.firstIndex { $0.id == id } ?? 0; before = nil; wipe = 1; look()
    }
    func go(_ n: Int) {
        guard slides.indices.contains(n) else { return }
        before = (i, t); way = n < i ? -1 : 1; i = n; t = calm ? 2e4 : 0; wipe = calm ? 1 : 0
        if slides[n].question != nil { memos[n].pick = nil }
        look()
    }
    func pick(_ mine: Bool) {
        guard waiting else { return }
        memos[i].at = calm ? t - 2e4 : t; memos[i].pick = mine; t += 0.001; look() // 멈춘 화면도 다시 그리게 한다
        Haptic.send()
    }
    func step(_ now: Date) {
        let dt = min(60, now.timeIntervalSince(last ?? now) * 1000) * Launch.speed; last = now
        if held || calm || slides.isEmpty { return }
        t += dt; if wipe < 1 { wipe = min(1, wipe + dt / 900) }
        if part >= 1, slides[i].ms > 0 { go(i + 1) }
    }
}

/// 계절 리포트: 연말 결산처럼 한 장씩 넘겨 본다
struct ReportView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var calm
    var term: Term
    @State private var reel = Reel()
    @State private var report: Report?
    @State private var downAt: Date?
    @State private var studio = false

    var body: some View {
        GeometryReader { geo in
            let light = reel.slide?.light ?? (term.season == .autumn || term.season == .winter), ink = light ? Color.white : .on
            ZStack(alignment: .top) {
                film(geo.size)
                HStack(spacing: 0) { turn(-1, "이전 장면").frame(width: geo.size.width * 0.32); turn(1, "다음 장면") }
                if reel.waiting, let report {
                    VStack(spacing: 0) { guess(report.stage.left).frame(height: (geo.size.height - 120) * 0.47); guess(report.stage.right) }.padding(.top, 120)
                }
                HStack(spacing: 4) { ForEach(reel.slides.indices, id: \.self) { n in bar(n, ink) } }.padding(.horizontal, 16).padding(.top, 58).accessibilityHidden(true)
                Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 19, weight: .semibold)).frame(width: 46, height: 46).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel("닫기").frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 8).padding(.top, 68)
                tools(ink).frame(maxHeight: .infinity, alignment: .bottom).padding(.horizontal, 16).padding(.bottom, 30)
            }
            .foregroundStyle(ink).preferredColorScheme(light ? .dark : .light)
            .task {
                let r = await made(geo.size)
                report = r; reel.calm = calm; reel.start(Slide.all(r.recap, r.stage))
            }
            .fullScreenCover(isPresented: $studio, onDismiss: { Task { let r = await made(geo.size); report = r; reel.swap(Slide.all(r.recap, r.stage)); reel.held = false } }) { StudioView(term: term) }
        }
        .ignoresSafeArea().background(Color.on.ignoresSafeArea())
        .onChange(of: reel.i) { if let s = reel.slide { AccessibilityNotification.Announcement(s.question ?? s.say).post() } }
    }

    private func made(_ size: CGSize) async -> Report {
        var r = await Report.make(term, store)
        r.stage.H = (Paint.W * size.height / size.width).rounded(); r.stage.top = 330; r.stage.bottom = r.stage.H - 250
        return r
    }
    private func film(_ size: CGSize) -> some View {
        TimelineView(.animation(paused: calm || report == nil || reel.held)) { time in // 멈췄거나 공유 화면에 가려진 동안에는 그리지 않는다
            let i = reel.i, t = reel.t, wipe = reel.wipe, way = reel.way, before = reel.before, slides = reel.slides, memos = reel.memos
            Canvas { g, _ in
                guard let stage = report?.stage, slides.indices.contains(i) else { return }
                var g = g; g.scaleBy(x: size.width / Paint.W, y: size.width / Paint.W)
                let now = { (h: GraphicsContext) in slides[i].draw(h, t, stage, memos[i]) }
                if wipe < 1, let before { stage.cross(g, wipe, way) { slides[before.i].draw($0, before.t, stage, memos[before.i]) } next: { now($0) } } else { now(g) }
            }
            .onChange(of: time.date) { _, d in reel.step(d) }
        }
        .accessibilityElement().accessibilityLabel(reel.slide.map { reel.waiting ? $0.question! : $0.say } ?? "리포트를 만드는 중")
    }
    private func bar(_ n: Int, _ ink: Color) -> some View {
        let p = n < reel.i ? 1 : n > reel.i ? 0 : reel.part
        return GeometryReader { g in ink.opacity(0.22).overlay(alignment: .leading) { ink.frame(width: g.size.width * p) } }.frame(height: 3).clipShape(Capsule())
    }
    /// 짧게 누르면 넘기고, 꾹 누르고 있으면 멈춘다
    private func turn(_ way: Int, _ name: String) -> some View {
        Color.clear.contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in if downAt == nil { downAt = .now; reel.held = true } }.onEnded { v in
                let quick = downAt.map { Date.now.timeIntervalSince($0) < 0.28 } ?? false; downAt = nil; reel.held = false
                if v.translation.height > 90 { dismiss() } else if quick { reel.go(reel.i + way) }
            })
            .accessibilityElement().accessibilityLabel(name).accessibilityAddTraits(.isButton).accessibilityAction { reel.go(reel.i + way) }
    }
    private func guess(_ p: Stage.Person) -> some View {
        Button { reel.pick(p.mine) } label: { Color.clear.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("\(p.name)일 것 같아요")
    }
    @ViewBuilder private func tools(_ ink: Color) -> some View {
        if let s = reel.slide {
            if s.id == "end" {
                let night = term.season == .autumn || term.season == .winter
                HStack(spacing: 8) {
                    WideButton(title: "사진 고르고 공유", fill: night ? .white : .on, text: night ? .on : .white) { choose() }
                    WideButton(title: "처음부터 다시", fill: .white.opacity(night ? 0.16 : 1), text: night ? .white : .on) { reel.go(0) }
                }
            } else if s.share && !reel.waiting {
                HStack(spacing: 8) {
                    pill("이 장면 공유", "square.and.arrow.up", ink, over: s.id == "pile") { send(s) }
                    if s.id == "photo" { pill("사진 바꾸기", "photo", ink) { choose() } }
                }
            }
        }
    }
    /// over 면 쌓인 말 위에 놓이므로 바탕을 채운다
    private func pill(_ name: String, _ icon: String, _ ink: Color, over: Bool = false, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack(spacing: 7) { Image(systemName: icon).font(.system(size: 15, weight: .semibold)); Text(name).type(15, .bold) }
                .foregroundStyle(over ? Color.on : ink).padding(.horizontal, 16).frame(height: 44).background(over ? Color.white : ink.opacity(0.12), in: Capsule())
        }
        .buttonStyle(Press())
    }
    private func choose() { reel.held = true; studio = true }
    private func send(_ s: Slide) {
        guard let image = report?.picture(s.id, partner: store.pair.you.name) else { return }
        reel.held = true; Share.open(image) { reel.held = false }
    }
}

/// 아이폰의 공유 창. 창 안은 아이폰이 따로 채우므로 다른 시트 안에 넣지 않고 맨 위 화면에서 직접 띄운다
@MainActor enum Share {
    static func open(_ image: UIImage, closed: @escaping () -> Void = {}) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard var top = scenes.compactMap(\.keyWindow).first?.rootViewController else { return closed() }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        let page = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        page.completionWithItemsHandler = { _, _, _, _ in closed() }
        top.present(page, animated: true)
    }
}
