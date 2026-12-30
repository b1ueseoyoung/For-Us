import ForUSCore
import PhotosUI
import SwiftUI

struct ChatView: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    /// 다른 화면에 가려져 있으면 온 말을 읽은 것으로 치지 않는다
    @Environment(\.covered) private var covered
    @Binding var draft: String
    /// 기억함에서 찾아온 말. 그 자리로 가서 한 번 커졌다 돌아온다
    @Binding var jump: UUID?
    var spots: Spots, hidden: UUID?, flying: UUID?, shining: UUID?, working: UUID?
    var send: (String) -> Void, landed: (UUID, CGRect) -> Void, lift: (Message) -> Void, nudge: (Nudge, Message) -> Void, enlarge: (Message) -> Void, decide: (Play.Way) -> Void
    @State private var picked: PhotosPickerItem?
    @State private var found: UUID?
    @State private var loading = false
    @State private var badPhoto = false
    @State private var restart = false

    var body: some View {
        VStack(spacing: 0) {
            if store.messages.isEmpty { hello } else { list }
            if store.pair.ended == true { ended } else { dock }
        }
        .onChange(of: covered ? nil : store.messages.first?.id, initial: true) { if !covered { store.see() } }
        .onChange(of: picked) { if let picked { Task { await add(picked) } } }
        .alert("이 파일은 사진으로 열 수 없어요", isPresented: $badPhoto) {}
        .alert("새로 연결할까요?", isPresented: $restart) {
            Button("지우고 연결하기", role: .destructive) { Task { try? await store.unlink() } }
            Button("취소", role: .cancel) {}
        } message: { Text("지금 대화와 사진, 기억함이 이 휴대폰에서 지워지고 되돌릴 수 없어요.") }
    }

    private var hello: some View {
        VStack(spacing: 6) {
            Rings().frame(width: 168).padding(.bottom, 18)
            Text("\(Remember.josa(store.partner, "과", "와")) 연결됐어요").type(22, .extrabold, -0.04)
            Text("첫 메시지를 보내 볼까요?").type(15.5).foregroundStyle(Color.sub)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 목록을 거꾸로 뒤집어 둔다. 새 말은 언제나 0 자리에 들어오므로 스크롤을 따로 맞추지 않아도 된다
    private var list: some View {
        let all = store.messages, nudges = nudges(all), lastMine = all.first { $0.mine }?.id
        return ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(all.enumerated()), id: \.element.id) { i, m in
                        let older = i + 1 < all.count ? all[i + 1] : nil, newer = i > 0 ? all[i - 1] : nil
                        MessageRow(message: m, look: Look(m, older, newer), saved: store.memory(of: m) != nil, nudge: nudges[m.id],
                                   receipt: m.id == lastMine, hidden: m.id == hidden, flying: m.id == flying, shining: m.id == shining, working: m.id == working, spots: spots, landed: landed, lift: lift, nudged: nudge, enlarge: enlarge)
                            .scaleEffect(found == m.id ? 1.05 : 1).scaleEffect(y: -1).transition(.identity)
                            .onAppear { if i == all.count - 1 && store.hasOlder { store.older() } }
                    }
                }
                .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 24)
            }
            .scaleEffect(y: -1).scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
            .onChange(of: all.first?.id) { if all.first?.mine == true, let id = all.first?.id { scroll.scrollTo(id, anchor: .top) } }
            .task(id: jump) {
                guard let id = jump else { return }
                try? await Task.sleep(for: .milliseconds(120)) // 목록이 그려진 뒤에 옮긴다
                scroll.scrollTo(id, anchor: .center)
                try? await Task.sleep(for: .milliseconds(120)); withAnimation(.out(0.18)) { found = id }
                try? await Task.sleep(for: .milliseconds(260)); withAnimation(.forus) { found = nil }
                jump = nil
            }
        }
        .clipped()
    }
    /// 제안은 가장 최근 것 하나만 보여 준다. 나머지는 꾹 눌러서 기억한다
    private func nudges(_ all: [Message]) -> [UUID: Nudge] {
        var found: [UUID: Nudge] = [:]
        if store.pair.ended == true { return found }
        if let last = all.prefix(3).first(where: { $0.game != nil }), last.played, let w = last.play?.way, w != .course { found[last.id] = .again(w) } // 방금 한 놀이는 한 번 더 할 수 있다
        if let c = all.prefix(12).first(where: { $0.play?.way == .course }), store.memory(of: c) == nil, let end = c.play?.stops?.last?.at, end > .now { found[c.id] = .book }
        for (i, m) in all.prefix(12).enumerated() {
            guard let text = m.text, m.game == nil else { continue }
            if let w = Play.asks(text) { // "내일 뭐 먹지?" 는 약속이 아니라 아직 정하지 못한 말이다
                if i < 6 && !all.prefix(i).contains(where: { $0.game != nil }) { found[m.id] = .start(w); break }
                continue
            }
            if store.memory(of: m) == nil, let k = Remember.detect(text, at: m.at), !m.mine || k == .plan { found[m.id] = .keep(k); break }
        }
        return found
    }

    /// 상대가 연결을 끊은 뒤. 지난 대화는 볼 수 있다
    private var ended: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(store.partner)님이 연결을 끊었어요. 지금까지의 대화는 이 휴대폰에 그대로 있어요.").type(15).lineSpacing(4).foregroundStyle(Color.sub)
            WideButton(title: "새로 연결하기") { restart = true }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
    }

    private var dock: some View {
        HStack(spacing: 0) {
            PhotosPicker(selection: $picked, matching: .images) {
                Group { if loading { ProgressView() } else { Image(systemName: "photo").font(.system(size: 19, weight: .medium)) } }.frame(width: 40, height: 40)
            }
            .buttonStyle(.plain).disabled(loading).accessibilityLabel(loading ? "사진 불러오는 중" : "사진 보내기")
            if blank {
                Button { decide(.wheel) } label: { Image(systemName: "dice").font(.system(size: 19, weight: .medium)).frame(width: 36, height: 40).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel("같이 정하기")
            }
            // 줄이 길어지면 다섯 줄까지 자란다. 리턴은 줄을 바꾸고, 보내기는 단추로 한다
            TextField("\(store.partner)에게", text: $draft, prompt: Text("\(store.partner)에게").foregroundStyle(Color.sub), axis: .vertical)
                .type(16.5, .medium).lineLimit(1...5).accessibilityIdentifier("field").padding(.horizontal, 5).padding(.vertical, 8)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("home")) } action: { spots.input = $0 }
                .onChange(of: draft) { if draft.count > 4000 { draft = String(draft.prefix(4000)) } } // 봉투 하나에 담기는 크기
            if !blank {
                Button("보내기", action: fire).buttonStyle(.plain).type(15, .bold).foregroundStyle(tone.myInk)
                    .padding(.horizontal, 15).frame(height: 40).background(tone.mine, in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(6).frame(minHeight: 52).background(Color.field, in: RoundedRectangle(cornerRadius: 19))
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8)
    }
    private var blank: Bool { draft.allSatisfy(\.isWhitespace) }
    private func fire() {
        guard !blank else { draft = ""; return }
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        draft = ""; send(text)
    }

    private func add(_ item: PhotosPickerItem) async {
        // 원본이 iCloud 에만 있으면 몇 초씩 걸린다. 그동안 사진 단추가 돌고, 줄이는 일은 화면을 막지 않는 곳에서 한다
        loading = true
        defer { loading = false; picked = nil }
        guard let data = try? await item.loadTransferable(type: Data.self), let small = await Task.detached(operation: { Shrink.photo(data) }).value else { badPhoto = true; return }
        Haptic.send(); withAnimation(.forus) { _ = store.send(photo: small.data, ratio: small.ratio) }
    }
}

/// 긴 쪽 1280px 로 줄인다. iOS 는 WebP 로 저장하지 못해서 어디서나 열리는 JPEG 를 쓴다
enum Shrink {
    static func photo(_ data: Data) -> (data: Data, ratio: Double)? {
        guard let image = image(data, 1280), let out = UIImage(cgImage: image).jpegData(compressionQuality: 0.75) else { return nil }
        return (out, Double(image.width) / Double(image.height)) // 다시 그린 그림이라 찍은 장소 같은 정보는 남지 않는다
    }
    static func image(_ data: Data, _ side: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: side] as CFDictionary)
    }
}

/// 앞뒤 말에 따라 달라지는 모양
struct Look: Equatable {
    var newDay, first, last, far: Bool
    init(_ m: Message, _ older: Message?, _ newer: Message?) {
        let cal = Calendar.current, gap = older.map { m.at.timeIntervalSince($0.at) } ?? 0
        newDay = older.map { !cal.isDate($0.at, inSameDayAs: m.at) } ?? true
        first = newDay || older?.mine != m.mine || gap >= 300
        far = !newDay && gap > 7200
        last = newer.map { $0.mine != m.mine || !cal.isDate($0.at, equalTo: m.at, toGranularity: .minute) } ?? true
    }
}

/// 말풍선 아래에서 권하는 것
enum Nudge: Equatable {
    case keep(Remember.Kind), start(Play.Way), again(Play.Way), book
    var title: String {
        switch self {
        case .keep(let k): k == .plan ? "약속으로 기억하기" : "메모장에 적기"
        case .start(let w): w == .wheel ? "룰렛으로 정하기" : w == .ladder ? "사다리로 정하기" : "데이트 코스 짜기"
        case .again(let w): w == .wheel ? "한 번 더 돌리기" : "한 번 더 타기"
        case .book: "두 사람 달력에 넣기"
        }
    }
    var icon: String? {
        switch self {
        case .keep: nil
        case .book: "calendar"
        case .start(.course): "map"
        case .start, .again: "dice"
        }
    }
}

private struct MessageRow: View {
    @Environment(Store.self) private var store
    @Environment(\.tone) private var tone
    var message: Message, look: Look, saved: Bool, nudge: Nudge?, receipt: Bool, hidden: Bool, flying: Bool, shining: Bool, working: Bool, spots: Spots
    var landed: (UUID, CGRect) -> Void, lift: (Message) -> Void, nudged: (Nudge, Message) -> Void, enlarge: (Message) -> Void
    @State private var pressed = false

    var body: some View {
        let m = message, mine = m.mine, reacted = m.myEmoji != nil || m.yourEmoji != nil
        VStack(alignment: mine ? .trailing : .leading, spacing: 0) {
            if look.newDay { stamp }
            HStack(alignment: .bottom, spacing: 7) {
                if mine && !m.isPhoto { side }
                BubbleBody(message: m, first: look.first)
                    .overlay { if shining { Shimmer(shape: BubbleShape(mine: mine, first: look.first), color: tone.ours) } }
                    .overlay(alignment: mine ? .bottomTrailing : .bottomLeading) { if m.isPhoto { side.foregroundStyle(.white).shadow(color: .black.opacity(0.6), radius: 3, y: 1).padding(.horizontal, 14).padding(.bottom, 16) } }
                    .scaleEffect(pressed ? 0.97 : 1)
                    .opacity(hidden ? 0 : 1)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("home")) } action: { spots.bubbles[m.id] = $0; if hidden { landed(m.id, $0) } }
                    .gesture(TapGesture().onEnded { enlarge(m) }, including: m.hasPhoto ? .all : .subviews)
                    .onLongPressGesture(minimumDuration: 0.32, maximumDistance: 8) { lift(m) } onPressingChanged: { on in withAnimation(.out(on ? 0.32 : 0.15)) { pressed = on } }
                    .accessibilityElement(children: .ignore).accessibilityLabel(spoken).accessibilityAddTraits(.isButton)
                    .accessibilityAction { if m.hasPhoto { enlarge(m) } else { lift(m) } }
                    .accessibilityAction(named: "반응과 할 일") { lift(m) }
                    .overlay(alignment: mine ? .bottomLeading : .bottomTrailing) { if reacted { reactions.padding(.horizontal, 12).offset(y: 22).opacity(hidden ? 0 : 1) } }
                if !mine && !m.isPhoto { side }
            }
            .padding(.bottom, reacted ? 26 : 0)
            if let nudge {
                Button { nudged(nudge, m) } label: {
                    HStack(spacing: 6) {
                        Group { if let icon = nudge.icon { Image(systemName: icon).font(.system(size: 14, weight: .semibold)) } else { Text("✦") } }.foregroundStyle(tone.oursDeep).accessibilityHidden(true)
                        Text(working ? "정리하고 있어요" : nudge.title)
                    }
                        .type(14.5, .semibold).padding(.leading, 12).padding(.trailing, 15).frame(height: 38)
                        .overlay { Capsule().strokeBorder(tone.ours, lineWidth: 1.5) }.contentShape(Capsule())
                }
                .buttonStyle(Press()).disabled(working).padding(.top, 8).padding(.bottom, 4).transition(.opacity)
            }
            if receipt, let text = status {
                HStack(spacing: 5) {
                    if m.stage == .read { Avatar(name: store.partner, color: tone.yours, size: 18, ink: tone.yourInk) }
                    Text(text)
                }
                .type(12, .semibold).foregroundStyle(Color.sub).padding(.top, 7).padding(.horizontal, 1).opacity(flying ? 0 : 1)
            }
        }
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
        .padding(.top, look.newDay ? 0 : look.far ? 26 : look.first ? 14 : 4)
    }

    private var status: String? {
        switch message.stage {
        case .read: "읽음"
        case .got: "전달됨"
        case .sent: nil
        case .waiting: !store.online ? "연결되면 보낼게요" : message.isPhoto ? "사진 보내는 중" : nil
        }
    }
    private var stamp: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            let n = store.pair.start.map { Dates.count(from: $0, to: message.at) } ?? 0
            if n > 0 { Text("\(n)일째").type(21, .heavy, -0.045).foregroundStyle(Color.ink) }
            Text(Say.title(message.at)).type(13.5)
        }
        .monospacedDigit().foregroundStyle(Color.sub).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 34).padding(.bottom, 14)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
    @ViewBuilder private var side: some View {
        if saved || look.last {
            HStack(spacing: 3) {
                if saved { Text("✦").font(.system(size: 13)).foregroundStyle(message.isPhoto ? .white : tone.oursDeep) }
                if look.last { Text(Say.clock(message.at)).type(11.5).monospacedDigit() }
            }
            .foregroundStyle(message.isPhoto ? .white : Color.sub).fixedSize().padding(.bottom, 5).opacity(flying ? 0 : 1).accessibilityHidden(true)
        }
    }
    private var reactions: some View {
        HStack(spacing: 0) {
            ForEach([(message.myEmoji, tone.mine), (message.yourEmoji, tone.yours)].compactMap { e, c in e.map { (emoji: $0, color: c) } }, id: \.color) { Text($0.emoji).font(.system(size: 14.5)).padding(.horizontal, 8).frame(height: 27).background($0.color) }
        }
        .clipShape(Capsule()).padding(2.5).background(Color.canvas, in: Capsule()).accessibilityHidden(true)
    }
    private var spoken: String {
        let m = message, who = m.mine ? "나" : store.partner
        return [who, m.text ?? "사진", m.played ? store.result(m)?.oneLine : nil, Say.clock(m.at), m.myEmoji.map { "내 반응 \($0)" }, m.yourEmoji.map { "\(store.partner) 반응 \($0)" }, saved ? "기억함에 있음" : nil].compactMap { $0 }.joined(separator: ", ")
    }
}

/// 말하는 쪽 위 모서리만 뾰족하다
struct BubbleShape: Shape {
    var mine: Bool, first: Bool, radius: CGFloat = 20
    func path(in r: CGRect) -> Path {
        UnevenRoundedRectangle(topLeadingRadius: first && !mine ? 5 : radius, bottomLeadingRadius: radius, bottomTrailingRadius: radius, topTrailingRadius: first && mine ? 5 : radius).path(in: r)
    }
}
struct BubbleText: View {
    @Environment(\.tone) private var tone
    var text: String, mine: Bool
    var body: some View {
        Text(text).type(16.5, .medium).lineSpacing(3).foregroundStyle(mine ? tone.myInk : tone.yourInk).padding(.horizontal, 15).padding(.top, 10).padding(.bottom, 11).fixedSize(horizontal: false, vertical: true)
    }
}
struct BubbleBody: View {
    @Environment(\.tone) private var tone
    var message: Message, first: Bool
    var body: some View {
        if message.isPhoto {
            Slot(ratio: message.ratio) {
                if let data = message.photo { PhotoView(id: message.id, data: data) } else {
                    ZStack { Color.field; if !message.lost { ProgressView() } else { Text("받기 전에 지워진 사진이에요").type(14.5).foregroundStyle(Color.sub) } }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 24))
        } else if let play = message.play {
            PlayCard(message: message, play: play)
        } else {
            Cap(width: 268) { BubbleText(text: message.text ?? "", mine: message.mine) }.background(tone.bubble(message.mine), in: BubbleShape(mine: message.mine, first: first))
        }
    }
}
struct PhotoView: View {
    var id: UUID, data: Data, side = 1280
    @State private var image: UIImage?
    private static let cache = NSCache<NSString, UIImage>()
    var body: some View {
        ZStack { Color.field; if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .task(id: id) {
                let key = "\(id) \(side)" as NSString
                if let hit = Self.cache.object(forKey: key) { image = hit; return }
                let data = data, side = side, made = await Task.detached { Shrink.image(data, side).map { UIImage(cgImage: $0) } }.value
                if let made { Self.cache.setObject(made, forKey: key) }
                image = made
            }
    }
}
/// 내용만큼만 차지하되 정한 너비를 넘지 않는다
private struct Cap: Layout {
    var width: CGFloat
    func sizeThatFits(proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) -> CGSize {
        s.first?.sizeThatFits(ProposedViewSize(width: min(p.width ?? width, width), height: nil)) ?? .zero
    }
    func placeSubviews(in r: CGRect, proposal: ProposedViewSize, subviews s: Subviews, cache: inout ()) {
        s.first?.place(at: r.origin, proposal: ProposedViewSize(r.size))
    }
}

/// 사진 자리. 너비는 300 까지이고, 화면이 좁으면 화면에 맞춘다
private struct Slot: Layout {
    var ratio: Double
    func sizeThatFits(proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) -> CGSize { let w = min(p.width ?? 300, 300); return CGSize(width: w, height: min(380, w / ratio)) }
    func placeSubviews(in r: CGRect, proposal: ProposedViewSize, subviews s: Subviews, cache: inout ()) { for v in s { v.place(at: r.origin, proposal: ProposedViewSize(r.size)) } }
}

/// 말풍선 테두리를 따라 우리 색 빛이 0.3초 동안 지나간다
private struct Shimmer: View {
    var shape: BubbleShape, color: Color
    @State private var at: CGFloat = -0.4
    var body: some View {
        shape.stroke(LinearGradient(colors: [color.opacity(0), color, color.opacity(0)], startPoint: UnitPoint(x: at, y: 0.35), endPoint: UnitPoint(x: at + 0.4, y: 0.65)), lineWidth: 3)
            .padding(-2.5).onAppear { withAnimation(.linear(duration: 0.3).speed(Launch.speed)) { at = 1 } }
    }
}
