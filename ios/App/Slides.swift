import ForUSCore
import SwiftUI

/// 리포트의 한 장. 봄은 피어나고, 여름은 출렁이고, 가을은 떨어지고, 겨울은 쌓인다
struct Slide {
    /// 한 번 계산해 두고 장면이 끝날 때까지 쓰는 것과, 퀴즈에서 고른 답
    final class Memo {
        /// 고른 사람이 나인지와 고른 때
        var pick: Bool?
        var at = 0.0
        var kept: [String: Any] = [:]
        func keep<T>(_ key: String, _ make: () -> T) -> T { if let x = kept[key] as? T { return x }; let x = make(); kept[key] = x; return x }
    }
    var id: String
    var ms = 5400.0
    /// 바탕이 어두워서 단추를 희게 그린다
    var light: Bool
    /// 이 장만 따로 보낼 수 있는지. 대화 내용이 들어간 장은 보내지 않는다
    var share = true
    var question: String? = nil
    /// 화면을 읽어 주는 말
    var say: String
    var draw: (GraphicsContext, Double, Stage, Memo) -> Void
}

extension Slide {
    private static let X = Paint.X, W = Paint.W, C = Paint.C, IN = Paint.IN, INK = Paint.ink, TAU = Paint.TAU
    private static func on(_ t: Double, _ at: Double, _ ms: Double) -> Double { Paint.on(t, at, ms) }
    private static func mix(_ a: Double, _ b: Double, _ p: Double) -> Double { Paint.mix(a, b, p) }
    private static func ga(_ p: Stage.Person) -> String { Remember.josa(p.name, "이", "가") }
    private static let dark = Color(Paint.ink)

    /// 그 계절의 장면들. 셀 것이 없는 장면은 나오지 않는다
    static func all(_ d: Recap, _ e: Stage) -> [Slide] {
        var list = [cover(e)]
        func add(_ s: Slide?) { if let s { list.append(s) } }
        if d.count > 0 {
            switch e.season {
            case .spring:
                add(garden(d, e))
                add(quiz(e, ["누가 먼저", "말을 걸었을까?"], d.opener, "번", same: "번갈아 불렀나 봐요") { who, n in "\(ga(who)) \(n)번 더 먼저 불렀어요" })
                add(hello(d, e)); add(walk(d, e))
            case .summer:
                add(rays(d, e))
                if let a = d.reply.mine, let b = d.reply.yours { add(quiz(e, ["누가 답장이", "더 빨랐을까?"], Both(a, b), "분", less: true, same: "속도까지 똑같네요") { who, n in "\(ga(who)) 보통 \(n)분 더 빨라요" }) }
                add(laugh(d, e)); add(nights(d, e))
            case .autumn:
                add(pile(d, e)); add(fruits(d, e))
                add(quiz(e, ["누가 더", "길게 썼을까?"], d.chars, "자", same: "글자 수까지 맞췄네요") { who, n in "\(ga(who)) \(Paint.num(n))자 더 썼어요" })
                add(letter(d, e))
            case .winter:
                add(snow(d, e)); add(warm(d, e))
                add(quiz(e, ["누가 더 많이", "챙겨 줬을까?"], d.care, "번", same: "서로 똑같이 챙겼어요") { who, n in "\(ga(who)) \(n)번 더 챙겼어요" })
                add(heart(d, e)); add(clock(d, e))
            }
            if !e.photos.isEmpty { add(photo(e)) }
        }
        add(nickname(d, e))
        add(Slide(id: "end", ms: 0, light: e.light, say: "\(e.word) 요약") { g, t, e, _ in var e = e; if !e.safe { e.bottom -= 50 }; e.poster(g, d, t) })
        return list
    }

    // MARK: 모든 계절에 나오는 장

    private static func cover(_ e: Stage) -> Slide {
        Slide(id: "cover", ms: 4200, light: e.light, share: false, say: "\(e.word)의 우리. \(e.range)") { g, t, e, _ in
            let s = 250.0, y1 = e.top + s * 0.95, y2 = y1 + s * 1.1, cy = mix(y2, e.bottom, 0.53), r = min(400, (e.bottom - y2) * 0.44)
            e.fill(g, e.bg); if e.season == .autumn { e.air(g, t, 9) }
            e.art(g, t - 200, cy, r, e.photos.first, Paint.out(on(t, 1700, 700)))
            if e.season != .autumn { e.air(g, t, e.season == .spring ? 20 : e.season == .summer ? 9 : 46) }
            e.rise(g, e.word, X - 10, y1, s, e.ink, on(t, 250, 1000)); e.rise(g, "우리", X - 10, y2, s, e.ink, on(t, 420, 1000))
            e.rise(g, "\(e.year)년 \(e.range)", X, e.bottom, 48, e.ink, on(t, 1200, 700), .bold)
        }
    }

    /// 계절마다 묻는 것과 경계의 움직임이 다르다. less 면 작은 쪽이 이긴다
    private static func quiz(_ e: Stage, _ lines: [String], _ val: Both<Int>, _ unit: String, less: Bool = false, same: String, tell: @escaping (Stage.Person, Int) -> String) -> Slide? {
        let a = val.yours, b = val.mine; if a <= 0 || b <= 0 { return nil }
        let f = Paint.clamp(Double(less ? a : b) / Double(a + b), 0.3, 0.7), winner: Bool? = a == b ? nil : (b > a) != less, deep = e.season == .autumn, ink: Color = deep ? .white : dark
        return Slide(id: "quiz", ms: 3800, light: deep, question: lines.joined(separator: " "), say: "\(lines.joined(separator: " ")) \(e.left.name) \(Paint.num(a))\(unit), \(e.right.name) \(Paint.num(b))\(unit)") { g, t, e, st in
            let known = st.pick != nil || e.safe, q = e.safe ? 9e3 : known ? t - st.at : 0, go = known ? Paint.pop(on(q, 250, 1200)) : 0, half = e.H * 0.54, edge = mix(half, e.H * mix(0.75, 0.33, (f - 0.3) / 0.4), go)
            let low = deep ? e.right.deep : e.right.fill
            e.fill(g, deep ? e.left.deep : e.left.fill)
            switch e.season {
            case .spring: g.fill(Shapes.circle(C, edge + 1700 + sine(t / 700) * 10, 1700), low)
            case .summer: g.fill(e.hill(edge + 24, 24 * (known ? 1 + 2.2 * (1 - on(q, 300, 1500)) : 1), 700, t / 420), low)
            case .autumn:
                let lean = winner.map { $0 ? -90.0 : 90.0 } ?? 0, tilt = known ? lean * fade(-q / 900) * cosine(q / 170) : sine(t / 800) * 26
                g.fill(Path { p in p.addLines([pt(0, edge + 20 - tilt), pt(W, edge + 20 + tilt), pt(W, e.H + 60), pt(0, e.H + 60)]) }, low)
            case .winter: g.fill(e.hill(edge + 20, 20, 900, 1.2, 12), low)
            }
            if e.season != .summer { e.air(g, t, e.season == .winter ? 34 : 7, Color.white.opacity(e.season == .winter ? 0.85 : deep ? 0.16 : 0.4)) }
            e.ask(g, known ? q + 1500 : min(t, 1400), lines, ink, from: e.top + 100)
            let p = known ? Paint.out(on(q, 0, 400)) : 0, up = max(edge - 80, e.top + 330)
            func side(_ who: Stage.Person, _ n: Int, _ y: Double, _ at: Double) {
                e.rise(g, who.name, X, y, g.fit(who.name, 400, mix(150, 96, p)), ink, on(t, at, 700))
                if !known { return }
                let now = Int((Double(n) * Paint.out(on(q, 350, 1000))).rounded()), s = g.fit(Paint.num(n) + unit, 500, 210)
                g.put(unit, W - X, y, s * 0.42, ink, .heavy, .right); g.put(Paint.num(now), W - X - g.width(unit, s * 0.42) - 8, y, s, ink, .heavy, .right)
            }
            side(e.left, a, up, 500); side(e.right, b, min(edge + 290, e.bottom - (known ? 200 : 110)), 620)
            if !known { e.rise(g, "누구일지 눌러 보세요", X, e.bottom, 46, ink, on(t, 1000, 700), .semibold); return }
            let gap = abs(a - b), one = winner.map { tell(e.person($0), gap) } ?? "둘이 똑같아요"
            let two = winner == nil ? same : Double(gap) <= Double(a + b) * 0.06 ? "거의 무승부예요" : e.safe ? "" : st.pick == winner ? "바로 맞혔어요" : "생각이랑 달랐죠?"
            e.rise(g, one, X, e.bottom - (two.isEmpty ? 0 : 74), g.fit(one, IN, 62), ink, on(q, 1300, 700)); if !two.isEmpty { e.rise(g, two, X, e.bottom, 46, ink, on(q, 1450, 700), .semibold) }
        }
    }

    /// 봄은 꽃 모양으로 열리고, 여름은 물결이 걷히고, 가을은 한 장씩 쌓이고, 겨울은 김 서린 창을 닦는다
    private static func photo(_ e: Stage) -> Slide {
        Slide(id: "photo", ms: 6000, light: true, say: "\(e.word)에 남긴 사진 \(e.photos.count)장") { g, t, e, st in
            let pics = e.photos, order = Array(pics.dropFirst()) + [pics[0]], step = 900.0, last = 1500 + Double(pics.count - 1) * step
            func full(_ g: GraphicsContext, _ i: UIImage, _ z: Double = 0) { g.cover(i, box(-W * z / 2, -e.H * z / 2, W * (1 + z), e.H * (1 + z))) }
            func shade(_ a: Double) {
                g.fill(Path(CGRect(origin: .zero, size: e.size)), with: .linearGradient(Gradient(stops: [.init(color: .black.opacity(0.5 * a), location: 0), .init(color: .black.opacity(0), location: 0.3), .init(color: .black.opacity(0), location: 0.6), .init(color: .black.opacity(0.76 * a), location: 1)]), startPoint: .zero, endPoint: pt(0, e.H)))
            }
            var ink = Color.white
            switch e.season {
            case .spring, .summer:
                e.fill(g, e.season == .spring ? e.left.fill : e.right.fill)
                for (i, im) in order.enumerated() {
                    let p = on(t, 1500 + Double(i) * step, 1100); if p == 0 || (i < order.count - 1 && on(t, 1500 + Double(i + 1) * step, 1100) == 1) { continue } // 다음 사진에 다 가린 것은 그리지 않는다
                    var h = g
                    h.clip(to: e.season == .spring ? Shapes.set(Shapes.blossom, C, e.H * 0.52, Paint.both(p) * 3400, (1 - p) * 2) : e.hill(mix(e.H + 90, -120, Paint.both(p)), 60, 760, t / 260))
                    full(h, im, 0.12 * (1 - Paint.out(p)))
                }
                ink = t > 1900 ? .white : dark; shade(on(t, 1700, 700))
            case .autumn:
                e.fill(g, e.bg); e.air(g, t, 6)
                let w = 800.0, hh = min(1000, e.bottom - e.top - 480), cy = e.top + 190 + hh / 2, card = box(-w / 2, -hh / 2, w, hh)
                for (i, im) in order.enumerated() {
                    let u = Paint.out(on(t, 1500 + Double(i) * step, 1000)); if u == 0 { continue }
                    var h = g; h.translateBy(x: C + sine(u * 7) * 190 * (1 - u), y: mix(-hh, cy, u)); h.rotate(by: .radians((i == order.count - 1 ? -0.02 : (Paint.rnd(i, 8) - 0.5) * 0.26) + sine(u * 6) * 0.7 * (1 - u)))
                    var s = h; s.addFilter(.shadow(color: .black.opacity(0.35), radius: 20, y: 16)); s.fill(Path(roundedRect: card, cornerRadius: 44), Color.white)
                    h.clip(to: Path(roundedRect: card, cornerRadius: 44)); h.cover(im, card)
                }
            case .winter:
                let im = pics[0], clear = on(t, 4100, 900)
                if clear < 1 {
                    let fog = st.keep("fog") { fogged(im, e.H) }, q = Paint.both(on(t, 1700, 2300)); full(g, fog)
                    if q > 0 { // 손으로 닦은 자리
                        var wipe = Path(), h = g
                        for i in 0...Int(70 * q) { let u = Double(i) / 70; wipe.addPath(Shapes.circle(C + sine(u * 15.7) * 400, mix(e.H * 0.27, e.H * 0.72, u), 150 + Paint.rnd(i, 6) * 40)) }
                        h.clip(to: wipe); full(h, im)
                    }
                }
                if clear > 0 { var h = g; h.opacity *= clear; full(h, im) }
                shade(0.35 + 0.65 * clear); e.air(g, t, 26)
            }
            e.ask(g, t, ["\(e.word)에", "남긴 장면"], ink, until: 1400)
            let at = e.season == .winter ? 3600 : last + 700
            e.rise(g, e.best, X - 4, e.bottom - 76, g.fit(e.best, IN, 150), .white, on(t, at, 900)); e.rise(g, e.bestNote, X, e.bottom, 46, .white, on(t, at + 250, 700), .semibold)
        }
    }
    /// 아주 작게 줄였다가 늘려서 흐리게 만들고 김을 얹는다
    private static func fogged(_ im: UIImage, _ H: Double) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        func draw(_ size: CGSize, _ i: UIImage, _ mist: Bool) -> UIImage {
            UIGraphicsImageRenderer(size: size, format: f).image { r in
                let k = max(size.width / i.size.width, size.height / i.size.height), w = i.size.width * k, h = i.size.height * k
                r.cgContext.interpolationQuality = .high; i.draw(in: box((size.width - w) / 2, (size.height - h) / 2, w, h))
                if mist { UIColor(red: 0.89, green: 0.91, blue: 0.94, alpha: 0.44).setFill(); r.fill(CGRect(origin: .zero, size: size), blendMode: .normal) }
            }
        }
        return draw(CGSize(width: 270, height: (270 * H / W).rounded()), draw(CGSize(width: 36, height: 78), im, false), true)
    }

    private static func nickname(_ d: Recap, _ e: Stage) -> Slide {
        Slide(id: "type", ms: 6200, light: e.light, say: "\(e.word)의 우리는 \(d.persona.name). \(d.persona.line)") { g, t, e, _ in
            let cy = e.top + (e.bottom - e.top) * 0.42; e.fill(g, e.season == .summer ? e.left.fill : e.bg)
            if t > 1400 { e.art(g, t - 1400, cy, e.season == .summer ? 330 : 360, nil) }
            e.air(g, t, [Season.spring: 16, .summer: 8, .autumn: 7, .winter: 40][e.season]!); e.ask(g, t, ["\(e.word)의 우리를", "한마디로 하면"], e.ink)
            e.rise(g, d.persona.name, X - 4, e.bottom - 96, g.fit(d.persona.name, IN, 168), e.ink, on(t, 2900, 1000)); e.rise(g, d.persona.line, X, e.bottom, g.fit(d.persona.line, IN, 50, .semibold), e.ink, on(t, 3300, 800), .semibold)
        }
    }

    // MARK: 봄, 시작하는 계절 — 자란 대화, 먼저 말 건 사람, 첫마디, 함께 간 곳

    private static func garden(_ d: Recap, _ e: Stage) -> Slide {
        let weeks = Array(d.weeks.drop(while: { $0.n.sum == 0 })), best = weeks.max { ($0.n.sum, $1.at) < ($1.n.sum, $0.at) }!, top = Double(max(1, best.n.sum)), cal = Calendar.current
        return Slide(id: "garden", ms: 7000, light: false, say: "주고받은 말 \(Paint.num(d.count))개. \(Say.short(best.at))부터 한 주가 제일 많았다") { g, t, e, _ in
            e.fill(g, e.bg); let base = e.bottom - 150, room = base - e.top - 620, gap = IN / Double(max(6, weeks.count)); var grown = 0.0, was = -1
            for (i, w) in weeks.enumerated() {
                let k = Double(i), n = Double(w.n.sum), x = X + gap * (k + 0.5), q = Paint.both(on(t, 1500 + k * 130, 1200)), tall = (70 + room * n / top) * q, x1 = x + sine(t / 900 + k * 1.3) * 16 * (tall / room), y1 = base - tall
                let month = cal.component(.month, from: w.at)
                if month != was && (was > 0 || cal.component(.day, from: w.at) < 25) { e.rise(g, "\(month)월", x, base + 56, 36, e.sub, on(t, 1700 + k * 130, 600), .semibold, .center) }
                was = month; grown += n * q; if n == 0 || q == 0 { continue }
                g.line(Path { p in p.move(to: pt(x, base)); p.addQuadCurve(to: pt(x1, y1), control: pt(x, base - tall * 0.5)) }, INK, 7)
                let s = i % 2 == 1 ? 1.0 : -1; if tall > 130 { g.fill(Shapes.set(Shapes.petal, x + s * 20, base - tall * 0.42, 19 * q, s * 0.9), INK) }
                let r = min(gap * 0.74, 78) * Paint.pop(on(t, 2450 + k * 130, 560)); if r <= 0 { continue }
                g.fill(Shapes.set(Shapes.blossom, x1, y1, r, k + t / 6000), w.n.mine == w.n.yours ? e.ours : e.person(w.n.mine > w.n.yours).fill); g.fill(Shapes.circle(x1, y1, r * 0.2), Paint.white)
            }
            g.fill(Path(box(X - 20, base, (IN + 40) * Paint.out(on(t, 1300, 700)), 7)), INK)
            e.air(g, t, 9); e.ask(g, t, ["봄 내내", "자라난 말"], e.ink); if grown > 0 { e.count(g, Int(grown.rounded()), of: d.count, e.top + 370, e.ink, on(t, 1700, 700)) }
            e.legend(g, e.top + 460, e.ink, on(t, 3000, 600), "그 주에 더 말한 사람의 색"); e.rise(g, "\(Say.short(best.at))부터 한 주가 제일 활짝 폈어요", X, e.bottom, 46, e.ink, on(t, 4300, 800), .bold)
        }
    }

    private static func hello(_ d: Recap, _ e: Stage) -> Slide? {
        guard let said = d.hello else { return nil }
        return Slide(id: "hello", light: false, share: false, say: "봄의 첫마디: \(said.text)") { g, t, e, st in
            let who = e.person(said.mine), mine = said.mine, f = said.length < 9 ? 124.0 : 96, lh = f * 1.3; e.fill(g, Paint.white.blend(who.fill, 0.5))
            let lines = st.keep("lines") { g.wrap(said.text, IN - 150, 4, f, .extrabold) }, w = lines.map { g.width($0, f, .extrabold) }.max()! + f * 1.4, bh = Double(lines.count) * lh + f * 1.05, x = mine ? W - X - w : X, y = e.top + (e.bottom - e.top) * 0.44 - bh / 2
            let root = x + w / 2, q = Paint.both(on(t, 1400, 1100)), y0 = e.H + 20, y1 = mix(y0, y + bh - 30, q) // 땅에서 줄기가 올라와 말풍선이 핀다
            if q > 0 {
                g.line(Path { p in p.move(to: pt(root, y0)); p.addQuadCurve(to: pt(root, y1), control: pt(root + 70, (y0 + y1) / 2)) }, INK, 12)
                for (k, s) in [(0.36, 1.0), (0.6, -1.0)] { let u = Paint.pop(on(q, k, 0.3)); if u > 0 { g.fill(Shapes.set(Shapes.petal, root + 34 + s * 52, mix(y0, y + bh, k), 58 * u, s * 0.95), INK) } }
            }
            let p = Paint.pop(on(t, 2350, 620))
            if p > 0 {
                var h = g; h.translateBy(x: root, y: y + bh); h.scaleBy(x: p, y: p); h.translateBy(x: -root, y: -y - bh)
                h.fill(Shapes.bubble(box(x, y, w, bh), mine: mine, 72), who.fill); for (i, l) in lines.enumerated() { h.put(l, x + f * 0.7, y + f * 1.41 + Double(i) * lh, f, INK, .extrabold) }
            }
            e.air(g, t, 12, Color.white); e.ask(g, t, ["우리 봄의", "첫마디"], dark); e.rise(g, "\(Say.short(said.at)), \(ga(who)) 먼저", mine ? W - X : X, y - 44, 50, dark, on(t, 3000, 700), .bold, mine ? .right : .left)
        }
    }

    private static func walk(_ d: Recap, _ e: Stage) -> Slide? {
        let stops = Array(d.walks.prefix(6)), n = stops.count; if n < 2 { return nil }
        return Slide(id: "walk", ms: 3200 + Double(n) * 750, light: false, say: "봄에 함께한 날: " + stops.map { "\(Say.short($0.at)) \($0.label)" }.joined(separator: ", ")) { g, t, e, _ in
            e.fill(g, e.bg); let y0 = e.top + 270, dy = (e.bottom - 40 - y0) / (Double(n) - 0.4), pts = (0..<n).map { (x: $0 % 2 == 1 ? W * 0.68 : W * 0.2, y: y0 + dy * (Double($0) + 0.35)) }, far = on(t, 1500, Double(n) * 750) * Double(n - 1)
            for i in 0..<(n - 1) { for k in 1..<13 { let u = Double(k) / 13; if Double(i) + u > far { break }; let a = pts[i], b = pts[i + 1]; g.fill(Shapes.circle(mix(a.x, b.x, u * u * (3 - 2 * u)) + (k % 2 == 1 ? 9 : -9), mix(a.y, b.y, u), 7), INK) } }
            for (i, s) in stops.enumerated() {
                let at = Double(i) * 750, p = far >= Double(i) ? Paint.pop(on(t, 1500 + at, 520)) : 0; if p <= 0 { continue }
                let (x, y) = pts[i], right = i % 2 == 1, tx = right ? x - 112 : x + 112, q = on(t, 1650 + at, 600), side: GraphicsContext.Side = right ? .right : .left
                g.fill(Shapes.set(Shapes.blossom, x, y, 84 * p, t / 5000 + Double(i)), right ? e.right.fill : e.left.fill); g.fill(Shapes.circle(x, y, 17 * p), Paint.white)
                e.rise(g, s.label, tx, y + 8, g.fit(s.label, 560, 68), e.ink, q, .heavy, side); e.rise(g, Say.short(s.at), tx, y + 60, 36, e.sub, q, .semibold, side)
            }
            e.air(g, t, 9); e.ask(g, t, ["봄에 함께", "걸은 길"], e.ink, until: 1200)
        }
    }

    // MARK: 여름, 뜨거운 계절 — 제일 뜨거웠던 날, 답장 속도, 웃음, 자정을 넘긴 밤

    /// 고리 위에 두 사람의 몫을 이어 쌓는다. 유난히 많은 때가 있어도 나머지가 묻히지 않게 제곱근으로 줄인다
    private static func spoke(_ g: GraphicsContext, _ e: Stage, _ cy: Double, _ r0: Double, _ tall: Double, _ n: Both<Int>, _ a: Double, _ half: Double, _ gap: Double) {
        var r = r0; if n.sum == 0 { return }
        for p in e.people { let len = tall * Double(n[p.mine]) / Double(n.sum); if len < 1 { continue }; g.fill(Shapes.slice(C, cy, r, r + len, a, half), p.fill); r += len + gap }
    }

    private static func rays(_ d: Recap, _ e: Stage) -> Slide? {
        guard d.count > 9, let hot = d.hot else { return nil }
        let cal = Calendar.current, much = Double(hot.n.sum), all = Double(d.daily.count)
        return Slide(id: "rays", ms: 6400, light: false, say: "제일 뜨거웠던 날은 \(Say.short(hot.at)), 하루에 \(hot.n.sum)개. 여름 내내 주고받은 말 \(Paint.num(d.count))개") { g, t, e, _ in
            e.fill(g, e.bg); let cy = e.top + (e.bottom - e.top) * 0.45, r0 = 214.0, r1 = 456.0, slot = TAU / max(60, all), sweep = Paint.both(on(t, 1500, 2300)) * all, heat = 1 + sine(t / 420) * 0.012
            for (i, x) in d.daily.enumerated() {
                let k = Double(i), a = k * slot - .pi / 2; var h = g; if t > 3900 && x.at != hot.at { h.opacity *= mix(1, 0.5, on(t, 3900, 500)) }
                spoke(h, e, cy, r0 * heat, (r1 - r0) * root(Double(x.n.sum) / much) * Paint.pop(Paint.clamp(sweep - k)), x.n, a, slot * 0.37, 3)
                if cal.component(.day, from: x.at) == 1 { h = g; h.opacity *= on(t, 1800, 500); h.put("\(cal.component(.month, from: x.at))월", C + cosine(a) * (r1 + 50), cy + sine(a) * (r1 + 44) + 12, 34, e.sub, .bold, .center) }
            }
            g.fill(Shapes.circle(C, cy, (r0 - 14) * heat * Paint.pop(on(t, 1300, 600))), e.ours); let p = on(t, 1500, 500)
            if p > 0 { e.rise(g, "여름 내내", C, cy - 42, 42, dark, p, .bold, .center); g.put("\(Paint.num(Int((Double(d.count) * Paint.clamp(sweep / all)).rounded())))개", C, cy + 54, g.fit("\(Paint.num(d.count))개", 330, 112), INK, .heavy, .center) }
            e.ask(g, t, ["여름에 제일", "뜨거웠던 날"], dark); e.rise(g, Say.short(hot.at), X - 6, e.bottom - 80, 156, dark, on(t, 4000, 900)); e.legend(g, e.top + 170, dark, on(t, 2200, 500)); e.rise(g, "하루에 \(hot.n.sum)개를 주고받았어요", X, e.bottom, 46, dark, on(t, 4300, 700), .bold)
        }
    }

    private static func laugh(_ d: Recap, _ e: Stage) -> Slide? {
        let total = d.giggle.count; if total < 3 { return nil }
        let all = d.giggle.prefix(220).map(String.init)
        return Slide(id: "laugh", light: false, say: "\(d.laughs) \(Paint.num(total))개") { g, t, e, _ in
            let who = d.funny.map { e.person(!$0) } ?? e.right; e.fill(g, who.fill); e.air(g, t, 8)
            let top = e.top + 190, room = e.bottom - 430 - top; var c = 4; while (Double(all.count) / Double(c)).rounded(.up) * (IN / Double(c)) * 1.02 > room { c += 1 }
            let cell = IN / Double(c), step = min(120, 1900 / Double(all.count)) // 탄산처럼 아래에서 솟아 물 위에 떠 있는다
            for (i, ch) in all.enumerated() {
                let q = on(t, 1500 + Double(i) * step, 620); if q == 0 { break }
                let col = Double(i % c), row = Double(i / c), bob = sine(t / 380 + col * 0.8 + row * 0.5) * cell * 0.09
                var h = g; h.translateBy(x: X + (col + 0.5) * cell, y: mix(e.H + 90, top + (row + 0.5) * cell * 1.02, Paint.pop(q)) + bob); h.rotate(by: .radians(bob * 0.012)); h.put(ch, 0, cell * 0.36, cell * 1.02, INK, .heavy, .center)
            }
            e.ask(g, t, ["여름에 친", "\(d.laughs)만 모으면"], dark)
            let n = Paint.clamp(((t - 1500) / step).rounded(.down) + 1, 0, Double(all.count)), y = e.bottom - (d.funny == nil ? 20 : 150)
            if n > 0 { g.put("\(Paint.num(Int((n / Double(all.count) * Double(total)).rounded())))개", X - 6, y, g.fit("\(Paint.num(total))개", IN, 230), INK) }
            if let funny = d.funny { e.rise(g, "\(ga(e.person(funny))) 웃기면", X, e.bottom - 56, 50, dark, on(t, 3700, 600), .bold); e.rise(g, "\(Remember.josa(who.name, "은", "는")) 못 참아요", X, e.bottom + 8, 50, dark, on(t, 3820, 600), .bold) }
        }
    }

    private static func nights(_ d: Recap, _ e: Stage) -> Slide? {
        if d.nights < 2 { return nil }
        return Slide(id: "nights", ms: 6600, light: true, say: "자정을 넘긴 밤 \(d.nights)번") { g, t, e, _ in
            e.fill(g, Paint.night); let n = min(26, d.nights), gap = min(260, 3000 / Double(n)), y0 = e.top + 470, y1 = e.bottom - 240; var seen = 0
            for i in 0..<n { // 밤 하나가 불꽃 하나
                let k = Double(i), at = 1500 + k * gap, x = 130 + (0.5 + k * 0.7549).truncatingRemainder(dividingBy: 1) * (W - 260), y = mix(y0, y1, (0.3 + k * 0.5698).truncatingRemainder(dividingBy: 1)), up = on(t, at, 420), b = on(t, at + 420, 900)
                let r = (74 + Paint.rnd(i, 4) * 96) * Paint.out(b), color = e.people[i % 2].fill
                if up > 0 && b == 0 { let y = mix(e.H, y, Paint.out(up)); g.line(Path { p in p.move(to: pt(x, y + 90 * (1 - up))); p.addLine(to: pt(x, y)) }, color, 7) }
                if b == 0 { continue }; seen += 1
                var h = g, long = Path(), short = Path(); let rays = 12 + i % 3 * 3; h.opacity *= Paint.clamp(0.55 + 0.45 * (1 - on(t, at + 1300, 900)) + 0.12 * sine(t / 240 + k))
                for j in 0..<rays {
                    let a = Double(j) / Double(rays) * TAU + k, r2 = r * (j % 2 == 1 ? 0.74 : 1), ra = r2 * mix(0.05, 0.62, b), from = pt(x + cosine(a) * ra, y + sine(a) * ra + 22 * b), to = pt(x + cosine(a) * r2, y + sine(a) * r2 + 22 * b)
                    if j % 2 == 1 { short.move(to: from); short.addLine(to: to) } else { long.move(to: from); long.addLine(to: to) }
                }
                h.line(long, color, mix(11, 7, b)); h.line(short, i % 3 == 0 ? e.ours : color, mix(11, 7, b))
            }
            e.ask(g, t, ["잠들기 아까워", "자정을 넘긴 밤"], .white); if seen > 0 { e.count(g, Int((Double(seen) / Double(n) * Double(d.nights)).rounded()), of: d.nights, e.top + 370, .white, on(t, 1900, 600), "번") }
            if let late = d.latest { let c = Calendar.current.dateComponents([.hour, .minute], from: late), h = c.hour!; e.rise(g, "제일 늦은 말은 \(h < 5 ? "새벽" : "밤") \(h % 12 == 0 ? 12 : h % 12)시 \(c.minute!)분", X, e.bottom, 46, .white, on(t, 4700, 700), .bold) }
        }
    }

    // MARK: 가을, 거두는 계절 — 쌓인 말, 많이 거둔 얘기, 글자 수, 제일 긴 말

    private struct Piece { var bit: Stage.Bit, text: String, x: Double, y: Double, w: Double, h: Double, size: Double }
    /// 오래된 말이 맨 아래에 깔린다. 많으면 고르게 덜어 글자가 읽히게 한다
    private static func pack(_ g: GraphicsContext, _ e: Stage, _ room: Double) -> [Piece] {
        let bits = e.bits.count > 64 ? (0..<64).map { e.bits[$0 * e.bits.count / 64] } : e.bits, full = W - 48, wide = bits.map { $0.text.map { g.width($0.replacingOccurrences(of: "\n", with: " "), 40, .semibold) } ?? 0 }
        var s = 1.5
        while true {
            let h = 92 * s, gap = 11 * s; var rows: [[(Int, Double)]] = [[]], x = 0.0
            for (i, b) in bits.enumerated() {
                let w = b.text == nil ? h * 1.5 : Paint.clamp((wide[i] + 62) * s, h * 1.15, full * 0.72)
                if x + w > full && !rows[rows.count - 1].isEmpty { rows.append([]); x = 0 }
                rows[rows.count - 1].append((i, w)); x += w + gap
            }
            if Double(rows.count) * (h + gap) > room && s > 0.3 { s *= 0.94; continue }
            var out: [Piece] = []
            for (r, row) in rows.enumerated() {
                let used = row.reduce(-gap) { $0 + $1.1 + gap }, extra = r < rows.count - 1 ? (full - used) / Double(row.count) : 0; var at = 24.0
                for (i, w) in row {
                    let text = bits[i].text.map { g.cut($0.replacingOccurrences(of: "\n", with: " "), w + extra - 40 * s, 40 * s, .semibold) } ?? ""
                    out.append(Piece(bit: bits[i], text: text, x: at, y: e.H - 24 - Double(r + 1) * (h + gap) + gap, w: w + extra, h: h, size: 40 * s)); at += w + extra + gap
                }
            }
            return out
        }
    }

    private static func pile(_ d: Recap, _ e: Stage) -> Slide {
        Slide(id: "pile", ms: 6400, light: true, say: "쌓인 말 \(Paint.num(d.count))개") { g, t, e, st in
            e.fill(g, e.bg); let items = st.keep("pack") { pack(g, e, (e.H - e.top) * 0.54) }, n = Double(items.count), span = min(3000, n * 90); var landed = 0
            for (i, q) in items.enumerated() {
                let p = on(t, 1500 + Double(i) / n * span, 1050); if p > 0.8 { landed += 1 }; if p == 0 { continue }
                let loose = (1 - p) * (1 - p), k = Double(i), card = box(-q.w / 2, -q.h / 2, q.w, q.h), shape = Shapes.bubble(card, mine: q.bit.mine) // 낙엽처럼 좌우로 흔들리며 내려앉는다
                var h = g; h.translateBy(x: q.x + q.w / 2 + sine(p * 9 + k) * 190 * loose, y: mix(-q.h, q.y, 1 - loose) + q.h / 2); h.rotate(by: .radians(sine(p * 8 + k * 2) * 0.85 * loose))
                h.fill(shape, e.person(q.bit.mine).fill)
                if let pic = q.bit.photo { h.clip(to: Path(roundedRect: card, cornerRadius: q.h * 0.42)); h.cover(pic, card) } else if !e.safe && !q.text.isEmpty { h.put(q.text, 0, q.size * 0.35, q.size, INK, .semibold, .center) }
            }
            e.ask(g, t, ["낙엽처럼", "쌓인 말"], e.ink); if landed > 0 { e.count(g, Int((Double(landed) / n * Double(d.count)).rounded()), of: d.count, e.top + 370, e.ink, on(t, 1900, 700)) }
        }
    }

    private struct Ball {
        var topic: Int?
        var word = ""
        var r: Double, at: Int, x: Double
        var y = 0.0, vx = 0.0, vy = 0.0
    }
    /// 열매가 떨어져 서로 밀어내며 자리 잡는 움직임을 미리 계산해 둔다
    private static func tumble(_ start: [Ball], _ floor: Double) -> [[CGPoint]] {
        var b = start, all: [[CGPoint]] = []
        for f in 0..<330 {
            let live = b.indices.filter { f >= b[$0].at }
            for _ in 0..<3 {
                for i in live {
                    b[i].vy += 5200.0 / 180 / 180; b[i].vx *= 0.996; b[i].x += b[i].vx; b[i].y += b[i].vy; let r = b[i].r
                    if b[i].y > floor - r { b[i].y = floor - r; b[i].vy *= -0.28; b[i].vx *= 0.97 }
                    if b[i].x < r + 20 { b[i].x = r + 20; b[i].vx = abs(b[i].vx) * 0.4 }
                    if b[i].x > W - 20 - r { b[i].x = W - 20 - r; b[i].vx = -abs(b[i].vx) * 0.4 }
                }
                for (n, i) in live.enumerated() { for j in live.dropFirst(n + 1) {
                    let dx = b[j].x - b[i].x, dy = b[j].y - b[i].y, len = max(root(dx * dx + dy * dy), 0.001), over = b[i].r + b[j].r + 6 - len; if over <= 0 { continue }
                    let nx = dx / len, ny = dy / len, ri = b[i].r * b[i].r, rj = b[j].r * b[j].r, mi = rj / (ri + rj), mj = 1 - mi, v = (b[j].vx - b[i].vx) * nx + (b[j].vy - b[i].vy) * ny
                    b[i].x -= nx * over * mi; b[i].y -= ny * over * mi; b[j].x += nx * over * mj; b[j].y += ny * over * mj
                    if v < 0 { b[i].vx += v * nx * mi * 1.25; b[i].vy += v * ny * mi * 1.25; b[j].vx -= v * nx * mj * 1.25; b[j].vy -= v * ny * mj * 1.25 }
                } }
            }
            all.append(b.map { pt($0.x, min($0.y, floor - $0.r)) })
        }
        return all
    }

    private static func fruits(_ d: Recap, _ e: Stage) -> Slide? {
        guard let win = d.topics.first else { return nil }
        var made: [Ball] = []; let count = d.topics.count, spots = [300.0, 800, 420, 700, 540]
        for i in 0..<count { let k = count - 1 - i; made.append(Ball(topic: k, r: mix(104, 252, root(Double(d.topics[k].n) / Double(win.n))), at: 14 + i * 26 + (k == 0 ? 22 : 0), x: spots[(i + 5 - count) % 5])) } // 제일 큰 열매가 맨 나중에 떨어진다
        for (i, w) in d.words.prefix(7).enumerated() { made.append(Ball(topic: nil, word: w, r: 74, at: 150 + i * 13, x: 200 + Paint.rnd(i, 9) * 680)) }
        for i in made.indices { made[i].y = -made[i].r - 60; made[i].vx = (Paint.rnd(Int(made[i].r), 3) - 0.5) * 2 }
        let balls = made
        return Slide(id: "fruits", ms: 7600, light: true, say: "제일 많이 거둔 얘기: " + d.topics.map { "\($0.label) \($0.n)번" }.joined(separator: ", ")) { g, t, e, st in
            e.fill(g, e.bg); let floor = e.bottom - 20, path = st.keep("path") { tumble(balls, floor) }, f = Paint.clamp((t - 1300) / 16.67, 0, Double(path.count - 1)), a = path[Int(f)], b = path[Int(f.rounded(.up))], k = f - f.rounded(.down)
            g.fill(Path(box(20, floor + 6, W - 40, 6)), Color.white.opacity(0.2))
            let colors = [e.ours, e.left.fill, e.right.fill, e.left.fill.blend(Paint.white, 0.4), e.right.fill.blend(Paint.white, 0.4)]
            for (i, ball) in balls.enumerated() where f >= Double(ball.at) {
                let x = mix(a[i].x, b[i].x, k), y = mix(a[i].y, b[i].y, k), r = ball.r, color = ball.topic.map { colors[$0] } ?? Paint.white
                g.fill(Shapes.circle(x, y, r), color); g.line(Path { p in p.move(to: pt(x, y - r * 0.94)); p.addQuadCurve(to: pt(x + r * 0.2, y - r * 1.17), control: pt(x + r * 0.05, y - r * 1.12)) }, color, r * 0.09)
                guard let n = ball.topic else { g.put(ball.word, x, y + 16, g.fit(ball.word, r * 1.55, 46), INK, .extrabold, .center); continue }
                g.put(d.topics[n].label, x, y + r * 0.02, g.fit(d.topics[n].label, r * 1.62, r * 0.42), INK, .heavy, .center); g.put("\(d.topics[n].n)번", x, y + r * 0.36, r * 0.24, INK, .bold, .center)
            }
            e.ask(g, t, ["가을에 제일 많이", "거둔 얘기"], e.ink, until: 1200); e.rise(g, win.label, X - 6, e.top + 330, g.fit(win.label, IN, 200), e.ink, on(t, 4300, 1000)); e.rise(g, "\(Paint.num(win.n))번이나 나왔어요", X, e.top + 410, 48, e.ink, on(t, 4700, 700), .bold)
        }
    }

    private static func letter(_ d: Recap, _ e: Stage) -> Slide? {
        guard let said = d.long, said.length > 11 else { return nil }
        return Slide(id: "letter", ms: 5200 + Double(said.length) * 45, light: true, share: false, say: "제일 길게 써 준 말: \(said.text)") { g, t, e, st in
            let who = e.person(said.mine), top = e.top + 200, w = IN + 40, room = e.bottom - 130 - top, u = Paint.out(on(t, 1400, 1300)); e.fill(g, e.bg); e.air(g, t, 6)
            if u > 0 {
                let (f, lines) = st.keep("lines") { () -> (Double, [String]) in
                    var f = 84.0, lines = g.wrap(said.text, w - 130, 30, f, .semibold)
                    while f > 44 && Double(lines.count) * f * 1.5 > room - 170 { f -= 4; lines = g.wrap(said.text, w - 130, 30, f, .semibold) }
                    return (f, lines)
                }
                let lh = f * 1.5, hh = max(420, Double(lines.count) * lh + 170); var left = Int((t - 2600) / 45) // 편지지 한 장이 내려앉고 글씨가 적힌다
                var h = g; h.translateBy(x: C + sine(u * 7) * 200 * (1 - u), y: mix(-hh, top + hh / 2, u)); h.rotate(by: .radians(-0.018 + sine(u * 6) * 0.5 * (1 - u))); h.translateBy(x: -w / 2, y: -hh / 2)
                h.fill(Path(roundedRect: box(0, 0, w, hh), cornerRadius: 36), RGB(0xFDFDFB))
                for y in stride(from: 84 + lh, to: hh - 40, by: lh) { h.fill(Path(box(56, y + 6, w - 112, 3)), dark.opacity(0.1)) }
                h.fill(Shapes.circle(w - 74, 62, 22), who.fill)
                for (i, l) in lines.enumerated() { if left > 0 { h.put(String(l.prefix(left)), 65, 84 + lh * Double(i + 1) - f * 0.2, f, INK, .semibold) }; left -= l.count }
            }
            e.ask(g, t, ["제일 길게", "써 준 말"], e.ink); e.rise(g, "\(Say.short(said.at)), \(ga(who)) 쓴 \(said.length)자", X, e.bottom, 50, e.ink, on(t, 2700, 800), .bold)
        }
    }

    // MARK: 겨울, 붙어 있는 계절 — 쌓인 말, 챙긴 말, 마음 받은 말, 오래 깨어 있던 시간

    private static func snow(_ d: Recap, _ e: Stage) -> Slide {
        let per = max(1, Int((Double(d.count) / 640).rounded(.up)))
        return Slide(id: "snow", ms: 6800, light: true, say: "눈처럼 쌓인 말 \(Paint.num(d.count))개") { g, t, e, st in
            let (dots, r) = st.keep("dots") { () -> ([(x: Double, y: Double, mine: Bool)], Double) in
                let seq = e.bits.enumerated().filter { $0.offset % per == 0 }.map(\.element.mine), cols = Int(W / min(104, root(W * (e.H - e.top) * 0.46 / (Double(max(1, seq.count)) * 0.87)))), step = W / Double(cols)
                var dots: [(x: Double, y: Double, mine: Bool)] = [], row = 0
                while dots.count < seq.count {
                    for c in (0..<(cols - row % 2)).sorted(by: { Paint.rnd($0 + row * 31, 5) < Paint.rnd($1 + row * 31, 5) }) where dots.count < seq.count { dots.append(((Double(c) + 0.5 + Double(row % 2) / 2) * step, e.H - step * 0.5 - Double(row) * step * 0.87, seq[dots.count])) }
                    row += 1
                }
                return (dots, step * 0.47)
            }
            e.fill(g, e.bg); e.air(g, t, 30, Color.white.opacity(0.35)); let all = Double(max(1, dots.count)), span = min(3200, all * 60); var n = 0, piles = Both(Path(), Path())
            for (i, q) in dots.enumerated() {
                let p = on(t, 1500 + Double(i) / all * span, 1300); if p == 0 { break }; if p > 0.95 { n += 1 }
                let u = p * (2 - p); piles[q.mine].addPath(Shapes.circle(q.x + sine(p * 7 + Double(i)) * 60 * (1 - u), mix(-r * 2, q.y, u), r))
            }
            g.fill(piles.yours, e.left.fill); g.fill(piles.mine, e.right.fill)
            e.ask(g, t, ["눈처럼", "쌓인 말"], e.ink); if n > 0 { e.count(g, Int((Double(n) / all * Double(d.count)).rounded()), of: d.count, e.top + 370, e.ink, on(t, 2300, 800)) }
            e.legend(g, e.top + 460, e.ink, on(t, 2800, 600), per > 1 ? "눈송이 하나에 \(per)마디" : "눈송이 하나에 한마디")
        }
    }

    private static func warm(_ d: Recap, _ e: Stage) -> Slide? {
        let all = d.care.sum; if all < 3 { return nil }
        return Slide(id: "warm", ms: 6200, light: true, say: "서로 챙긴 말 \(all)번: " + d.warm.joined(separator: ", ")) { g, t, e, _ in
            let heat = on(t, 2700, 2000), s = 92.0, bh = s * 1.92; e.fill(g, e.bg); var h = g; h.opacity = 0.34 * heat; h.glow(C, e.bottom - 200, 1100, e.right.fill, e.size)
            e.air(g, t, Int(34 * (1 - heat * 0.7))); var x = X, y = e.top + 500 // 얼어 있던 말이 아래에서부터 두 사람 색으로 녹는다
            for (i, w) in d.warm.prefix(11).enumerated() {
                let bw = g.width(w, s, .extrabold) + 100; if x + bw > W - X { x = X; y += bh + 20 }; if y + bh > e.bottom - 90 { break }
                let p = Paint.out(on(t, 1500 + Double(i) * 110, 800)), melt = on(t, 2700 + (1 - (y - e.top) / (e.bottom - e.top)) * 1500, 700), mine = i % 2 == 0, y0 = y - (1 - p) * 60
                h = g; h.opacity = p; h.fill(Shapes.bubble(box(x, y0, bw, bh), mine: mine), RGB(0x3B3F4A).blend(e.person(mine).fill, melt)); h.put(w, x + bw / 2, y0 + bh * 0.62, s, RGB(0xB9C0CC).blend(INK, melt), .extrabold, .center)
                x += bw + 18
            }
            e.ask(g, t, ["추울 때 건넨", "따뜻한 말"], e.ink); e.count(g, Int((Double(all) * Paint.out(on(t, 1700, 1400))).rounded()), of: all, e.top + 370, e.ink, on(t, 1700, 700), "번"); e.rise(g, "한마디씩 온도가 올라갔어요", X, e.bottom, 50, e.ink, on(t, 4300, 800), .bold)
        }
    }

    private static func heart(_ d: Recap, _ e: Stage) -> Slide? {
        guard let said = d.loved else { return nil }
        return Slide(id: "heart", light: true, share: false, say: "반응을 제일 많이 받은 말: \(said.text)") { g, t, e, st in
            let mine = said.mine, who = e.person(mine), n = said.text.count, f = n < 11 ? 124.0 : n < 24 ? 100 : 82, lh = f * 1.3, pad = f * 0.72; e.fill(g, e.bg)
            let lines = st.keep("lines") { g.wrap(said.text, IN - pad * 2, 5, f, .extrabold) }, w = lines.map { g.width($0, f, .extrabold) }.max()! + pad * 2, bh = Double(lines.count) * lh + f * 1.05, x = mine ? W - X - w : X, y = e.top + (e.bottom - e.top) * 0.5 - bh / 2
            let p = Paint.out(on(t, 1600, 1000)), k = Paint.pop(on(t, 2700, 460)); var h = g
            if k > 0 { h.opacity = Paint.clamp(k) * (0.42 + 0.07 * sine(t / 500)); h.glow(x + w / 2, y + bh / 2, 900, who.fill, e.size) }
            e.air(g, t, 30)
            if p > 0 { h = g; h.opacity = p; h.translateBy(x: 0, y: -(1 - p) * 90); h.fill(Shapes.bubble(box(x, y, w, bh), mine: mine, 72), who.fill); for (i, l) in lines.enumerated() { h.put(l, x + pad, y + f * 1.41 + Double(i) * lh, f, INK, .extrabold) } }
            if k > 0, let emoji = said.emoji { h = g; h.translateBy(x: mine ? x + 30 : x + w - 30, y: y + bh + 6); h.scaleBy(x: k, y: k); h.fill(Shapes.circle(0, 0, 78), Paint.white); h.put(emoji, 0, 31, 84, INK, .medium, .center) }
            e.ask(g, t, ["마음을 제일", "많이 받은 말"], e.ink); e.rise(g, "\(ga(who)) 한 말", X, e.bottom, 50, e.ink, on(t, 2900, 700), .bold)
        }
    }

    private static func clock(_ d: Recap, _ e: Stage) -> Slide? {
        guard d.count > 4, let peak = d.peak else { return nil }
        let words = peak.split(separator: " ").map(String.init), top = Double(max(1, d.hours.map(\.sum).max()!))
        return Slide(id: "clock", ms: 6000, light: true, say: "제일 많이 얘기한 시간 \(peak)") { g, t, e, _ in
            e.fill(g, Paint.night); e.air(g, t, 18, Color.white.opacity(0.3)); let cy = e.top + (e.bottom - e.top) * 0.53, r0 = 232.0, r1 = 446.0, slot = TAU / 24, sweep = Paint.both(on(t, 1500, 2100)) * 24, seen = on(t, 1400, 500)
            e.ask(g, t, ["긴 겨울밤", "제일 잘 통하는 시간"], .white); var h = g; h.opacity = seen; h.stroke(Shapes.circle(C, cy, r0 - 14), with: .color(.white.opacity(0.16)), lineWidth: 3)
            for (at, name) in [(0.0, "자정"), (6, "6시"), (12, "정오"), (18, "18시")] { let a = at * slot - .pi / 2; h.put(name, C + cosine(a) * 172, cy + sine(a) * 180 + 12, 33, e.sub, .semibold, .center) }
            for (i, n) in d.hours.enumerated() {
                h = g; if t > 3700 && i != d.peakHour { h.opacity = mix(1, 0.42, on(t, 3700, 400)) }
                spoke(h, e, cy, r0, (r1 - r0) * root(Double(n.sum) / top) * Paint.pop(Paint.clamp(sweep - Double(i))), n, Double(i) * slot - .pi / 2, slot * 0.36, 5)
            }
            let p = on(t, 3700, 700); e.rise(g, words[0], C, cy - 40, 46, .white, p, .bold, .center); e.rise(g, words[1], C, cy + 72, 112, .white, p, .heavy, .center); e.legend(g, e.bottom, .white, seen)
        }
    }
}
