import ForUSCore
import SwiftUI

/// 리포트 하나를 그리는 데 필요한 것. 세는 일은 화면 밖에서 한다
struct Report {
    var recap: Recap, stage: Stage

    /// side 는 사진을 읽는 크기, few 는 쓸 사진 수
    @MainActor static func make(_ term: Term, _ store: Store, few: Int = 5, side: Int = 1280) async -> Report {
        let found = store.messages(in: term), me = store.pair.me, you = store.pair.you
        let talks = found.map { Talk(id: $0.id, mine: $0.mine, at: $0.at, text: $0.text, emoji: [$0.myEmoji, $0.yourEmoji].compactMap { $0 }) }, walks = store.walks
        let recap = await Task.detached { Recap(talks, plans: walks, term: term) }.value
        let picked = recap.photos.prefix(few).compactMap { id in found.first { $0.id == id && $0.photo != nil } }, files = picked.compactMap(\.photo)
        let pictures = await Task.detached { files.map { Shrink.image($0, side).map { UIImage(cgImage: $0) } } }.value
        let shown = Dictionary(zip(picked.map(\.id), pictures).compactMap { k, v in v.map { (k, $0) } }) { a, _ in a }

        func person(_ mine: Bool) -> Stage.Person { let c = mine ? me : you; return .init(mine: mine, name: mine ? c.name : store.partner, fill: c.tint.fill, deep: c.tint.deep) }
        var s = Stage(left: person(false), right: person(true), ours: Tint.ours(me.tint, you.tint).fill, together: "\(store.dayNumber)일째", season: term.season, year: term.year, range: term.range)
        s.photos = pictures.compactMap { $0 }
        s.bits = found.map { .init(mine: $0.mine, text: $0.text, photo: shown[$0.id]) }
        if let first = picked.first {
            let hearts = [first.myEmoji, first.yourEmoji].compactMap { $0 }.count
            s.best = recap.walks.first { Calendar.current.isDate($0.at, inSameDayAs: first.at) }?.label ?? "이 장면"
            s.bestNote = Say.short(first.at) + (hearts > 0 ? ", 반응 \(hearts)개" : "")
        }
        return Report(recap: recap, stage: s)
    }

    /// 공유할 그림. 내가 부르는 이름 대신 본명을 쓴다
    @MainActor func picture(_ id: String, partner: String) -> UIImage? {
        var s = stage; s.safe = true; s.left.name = partner; s.H = 1920; s.top = 130; s.bottom = 1790
        guard let slide = Slide.all(recap, s).first(where: { $0.id == id }) else { return nil }
        let r = ImageRenderer(content: Canvas { g, size in var g = g; g.scaleBy(x: size.width / Paint.W, y: size.width / Paint.W); slide.draw(g, 2e4, s, .init()) }.frame(width: 360, height: 640))
        r.scale = 3; r.isOpaque = true
        return r.uiImage
    }
}

extension Term {
    private var last: Date { to.addingTimeInterval(-1) }
    /// "9.1 - 11.30"
    var range: String {
        let cal = Calendar.current
        func dot(_ d: Date) -> String { "\(cal.component(.month, from: d)).\(cal.component(.day, from: d))" }
        return "\(dot(from)) - \(dot(last))"
    }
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
            .foregroundStyle(dark ? Color.white : .on).background { picture }.background(dark ? Color.on : .field)
            .frame(height: 128).clipShape(RoundedRectangle(cornerRadius: 26)).contentShape(RoundedRectangle(cornerRadius: 26))
        }
        .buttonStyle(Press())
        .task(id: "\(term.id) \(n.all) \(store.pair.me.tint) \(store.pair.you.tint)") { stage = await Report.make(term, store, few: 1, side: 480).stage; born = .now }
    }
    @ViewBuilder private var picture: some View {
        if let stage {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: calm || still)) { time in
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
    var waiting: Bool { slide?.question != nil && memos[i].pick == nil }
    /// 지금 장이 얼마나 지났는지
    var part: Double {
        guard let s = slide, s.ms > 0 else { return 1 }
        if s.question != nil { return memos[i].pick == nil ? min(0.4, t / 9e3) : min(1, 0.4 + 0.6 * (t - memos[i].at) / s.ms) }
        return min(1, t / s.ms)
    }
    func start(_ s: [Slide]) { slides = s; memos = s.map { _ in .init() }; i = 0; t = calm ? 2e4 : 0; wipe = 1 }
    func go(_ n: Int) {
        guard slides.indices.contains(n) else { return }
        before = (i, t); way = n < i ? -1 : 1; i = n; t = calm ? 2e4 : 0; wipe = calm ? 1 : 0
        if slides[n].question != nil { memos[n].pick = nil }
    }
    func pick(_ mine: Bool) {
        guard waiting else { return }
        memos[i].at = calm ? t - 2e4 : t; memos[i].pick = mine; t += 0.001 // 골랐다는 것을 화면에 알린다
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
    @State private var sending: Sending?
    struct Sending: Identifiable { let id = UUID(); var image: UIImage }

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
                let made = await Report.make(term, store); var r = made
                r.stage.H = (Paint.W * geo.size.height / geo.size.width).rounded(); r.stage.top = 330; r.stage.bottom = r.stage.H - 250
                report = r; reel.calm = calm; reel.start(Slide.all(r.recap, r.stage))
            }
        }
        .ignoresSafeArea().background(Color.on.ignoresSafeArea())
        .sheet(item: $sending, onDismiss: { reel.held = false }) { ShareSheet(image: $0.image).presentationDetents([.medium, .large]).ignoresSafeArea() }
        .onChange(of: reel.i) { if let s = reel.slide { AccessibilityNotification.Announcement(s.question ?? s.say).post() } }
    }

    private func film(_ size: CGSize) -> some View {
        TimelineView(.animation(paused: calm || report == nil)) { time in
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
                HStack(spacing: 8) {
                    WideButton(title: "이미지로 공유", fill: .on, text: .white, line: term.season == .autumn || term.season == .winter) { send(s) }
                    WideButton(title: "처음부터 다시", fill: .white, text: .on) { reel.go(0) }
                }
            } else if s.share && !reel.waiting {
                Button { send(s) } label: {
                    HStack(spacing: 7) { Image(systemName: "square.and.arrow.up").font(.system(size: 15, weight: .semibold)); Text("이 장면 공유").type(15, .bold) }
                        .padding(.horizontal, 16).frame(height: 44).background(ink.opacity(0.12), in: Capsule())
                }
                .buttonStyle(Press())
            }
        }
    }
    private func send(_ s: Slide) {
        reel.held = true
        if let image = report?.picture(s.id, partner: store.pair.you.name) { sending = Sending(image: image) } else { reel.held = false }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    var image: UIImage
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [image], applicationActivities: nil) }
    func updateUIViewController(_ page: UIActivityViewController, context: Context) {}
}
