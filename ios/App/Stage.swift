import ForUSCore
import SwiftUI

/// 리포트의 장면이 읽는 것. 왼쪽은 상대, 오른쪽은 나
struct Stage {
    /// wash 는 어두운 글자를 얹는 넓은 바탕에 쓴다
    struct Person { var mine: Bool, name: String, fill: RGB, deep: RGB, wash: RGB }
    /// 쌓이는 그림에 쓰는 말 한마디
    struct Bit { var mine: Bool, text: String?, photo: UIImage? }

    var left: Person, right: Person, ours: RGB, together: String
    var season: Season, year: Int, range: String
    /// 앞의 것부터 크게 쓴다
    var photos: [UIImage] = []
    var bits: [Bit] = []
    /// 맨 앞 사진의 제목과 설명
    var best = "", bestNote = ""
    var H = 1920.0, top = 130.0, bottom = 1790.0
    /// 남에게 보낼 그림. 내가 부르는 이름과 대화 내용은 뺀다
    var safe = false
    /// 사진마다 약속 이름과 날짜. 직접 올린 사진은 비어 있다
    struct Note { var label = "", date = "" }
    var notes: [Note] = []
    /// 오늘 하루만 담은 것, 공유할 때 넣을 것, 직접 적은 한 줄
    var today = false, show: Set<Part> = [.topics, .moments, .stats], line = ""
    /// 가로로 넓은 배너
    var wide = false

    var word: String { today ? "오늘" : season.name }
    var people: [Person] { [left, right] }
    func person(_ mine: Bool) -> Person { mine ? right : left }
    var size: CGSize { CGSize(width: Paint.W, height: H) }

    // MARK: 계절의 빛. 색은 모두 두 사람 색에서 나온다

    /// 밝은 바탕인 봄과 여름은 어두운 글자, 가을과 겨울은 흰 글자
    var light: Bool { season == .autumn || season == .winter }
    var ink: Color { light ? .white : Color(Paint.ink) }
    var sub: Color { ink.opacity(light ? 0.72 : 0.62) }
    var bg: RGB { Self.bg(season, left.fill, right.fill, left.deep, right.deep) }
    static func bg(_ season: Season, _ left: RGB, _ right: RGB, _ leftDeep: RGB, _ rightDeep: RGB) -> RGB {
        switch season {
        case .spring: Paint.white.blend(left.blend(right, 0.5), 0.22)
        case .summer: Paint.white
        case .autumn: leftDeep.blend(rightDeep, 0.5).blend(RGB(0), 0.45)
        case .winter: Paint.night
        }
    }
}

extension Stage {
    typealias G = GraphicsContext
    private static var W: Double { Paint.W }
    private static var X: Double { Paint.X }

    func fill(_ g: G, _ c: RGB) { g.fill(Path(box(wide ? -Paint.W : 0, 0, wide ? Paint.W * 4 : Paint.W, H)), c) }

    /// 글자가 나타나는 법도 계절을 따른다: 봄은 돋아나고, 여름은 튀어 오르고, 가을은 흔들리며 떨어지고, 겨울은 내려앉는다
    func rise(_ g: G, _ s: String, _ x: Double, _ y: Double, _ size: Double, _ color: Color, _ p: Double, _ weight: Suite = .heavy, _ side: G.Side = .left) {
        if p <= 0 { return }
        if p >= 1 { g.put(s, x, y, size, color, weight, side); return }
        var g = g
        if season == .spring {
            g.clip(to: Path(box(0, y - size * 1.05, Self.W, size * 1.38)))
            g.put(s, x, y + (1 - Paint.out(p)) * size * 1.35, size, color, weight, side); return
        }
        let w = g.width(s, size, weight), x0 = side == .right ? x - w : side == .center ? x - w / 2 : x, lag = season == .winter ? 1.4 : 0.9, n = Double(s.count)
        var head = ""
        for (i, ch) in s.enumerated() {
            let q = Paint.clamp(p * (1 + lag) - Double(i) / n * lag), left = x0 + (head.isEmpty ? 0 : g.width(head, size, weight)), late = 1 - Paint.out(q)
            head.append(ch)
            if q == 0 || ch == " " { continue }
            let dy = season == .summer ? (1 - Paint.pop(q)) * size * 0.8 : season == .autumn ? -late * size : -late * size * 0.4
            var h = g; h.opacity *= Paint.clamp(q * (season == .winter ? 1.2 : 3))
            h.translateBy(x: left + size * 0.4, y: y + dy - size * 0.35)
            if season == .autumn { h.rotate(by: .radians(late * (i % 2 == 1 ? 0.7 : -0.7))) }
            h.put(String(ch), -size * 0.4, size * 0.35, size, color, weight)
        }
    }
    /// 먼저 크게 묻고, 답이 나올 때 위로 올라가 작아진다
    func ask(_ g: G, _ t: Double, _ lines: [String], _ color: Color, until: Double = 1500, from: Double? = nil) {
        let p = Paint.both(Paint.on(t, until, 560)), s = Paint.mix(112, 56, p), y = Paint.mix(from ?? H * 0.4, top + 44, p)
        for (i, l) in lines.enumerated() { rise(g, l, Self.X, y + Double(i) * s * 1.24, s, color, Paint.on(t, 120 + Double(i) * 130, 800)) }
    }
    func count(_ g: G, _ n: Int, of all: Int, _ y: Double, _ color: Color, _ p: Double, _ unit: String = "개") {
        let s = g.fit(Paint.num(all) + unit, Paint.IN, 260)
        rise(g, Paint.num(n), Self.X - 8, y, s, color, p); rise(g, unit, Self.X + g.width(Paint.num(n), s) + 6, y, s * 0.42, color, p)
    }
    func legend(_ g: G, _ y: Double, _ color: Color, _ alpha: Double, _ tail: String = "") {
        if alpha <= 0 { return }
        var g = g, x = Self.X; g.opacity *= alpha
        for q in people { g.fill(Shapes.circle(x + 15, y - 14, 15), q.fill); g.put(q.name, x + 42, y, 40, color, .bold); x += 82 + g.width(q.name, 40, .bold) }
        if !tail.isEmpty { g.put(tail, Self.W - Self.X, y, 34, sub, .semibold, .right) }
    }

    /// 물결이나 눈 언덕처럼 위쪽만 굽은 면
    func hill(_ y: Double, _ amp: Double, _ len: Double, _ phase: Double, _ amp2: Double = 0) -> Path {
        var p = Path(); let a = wide ? -Self.W : 0, b = wide ? Self.W * 3 : Self.W
        p.move(to: pt(a, H + 50))
        for x in stride(from: a, through: b, by: 18) { p.addLine(to: pt(x, y + sine(x / len * Paint.TAU + phase) * amp + sine(x / len * 14.3 + phase * 0.6) * amp2)) }
        p.addLine(to: pt(b, H + 50)); p.closeSubpath(); return p
    }
    /// 두 사람의 모양이 겹친 자리는 우리 색이거나, 우리 사진이다
    private func overlap(_ g: G, _ a: Path, _ b: Path, _ img: UIImage?, _ box: CGRect, _ show: Double) {
        g.fill(a, left.fill); g.fill(b, right.fill)
        var h = g; h.clip(to: a); h.clip(to: b)
        h.fill(a, ours)
        if let img, show > 0 { h.opacity *= show; h.cover(img, box) }
    }

    /// 공기: 봄은 꽃잎이 날리고, 여름은 물방울이 오르고, 가을은 잎이 구르고, 겨울은 눈이 내린다
    func air(_ g: G, _ t: Double, _ n: Int, _ tint: Color? = nil) {
        let span = H + 300, long = [Season.spring: 9500.0, .summer: 7000, .autumn: 6500, .winter: 12000][season]!
        for i in 0..<n {
            let v = 0.65 + Paint.rnd(i, 3) * 0.7, life = (t / long * v + Paint.rnd(i)).truncatingRemainder(dividingBy: 1), base = Paint.rnd(i, 2) * Self.W, sway = sine(t / 900 * v + Double(i) * 2.1)
            let color = tint ?? Color([left.fill, right.fill, ours][i % 3]), k = Paint.rnd(i, 4)
            switch season {
            case .summer: g.stroke(Shapes.circle(base + sway * 26, H + 150 - life * span, 9 + k * 22), with: .color(tint ?? .white.opacity(0.75)), lineWidth: 5)
            case .winter: g.fill(Shapes.circle(base + sway * 46, -150 + life * span, 5 + k * 11), tint ?? .white.opacity(0.45 + Paint.rnd(i, 5) * 0.5))
            case .spring: g.fill(Shapes.set(Shapes.petal, (base + life * 420 + sway * 50 + Self.W + 80).truncatingRemainder(dividingBy: Self.W + 80) - 40, -150 + life * span, 13 + k * 13, t / 1300 * v + Double(i)), color)
            case .autumn: g.fill(Shapes.set(Shapes.leaf, base + sway * 130, -150 + life * span, 26 + k * 26, sway * 1.1 + Double(i)), color)
            }
        }
    }

    // MARK: 계절의 그림. 표지, 한마디, 요약, 배너에 함께 쓴다

    func art(_ g: G, _ t: Double, _ cy: Double, _ r: Double, _ img: UIImage?, _ show: Double = 1) {
        let p = Paint.pop(Paint.on(t, 0, 1500)), C = Paint.C
        switch season {
        case .spring: // 두 송이가 자라, 꽃잎 한 장씩이 마주 보고 겹친다
            let far = Paint.mix(700, r * 0.575, p), turn = -Double.pi / 2 + (1 - p) * 2.2 + sine(t / 2600) * 0.03, k = r * (0.25 + 0.75 * Paint.clamp(p, 0, 1.1)) * (1 + sine(t / 1100) * 0.012)
            overlap(g, Shapes.set(Shapes.blossom, C - far, cy, k, -turn), Shapes.set(Shapes.blossom, C + far, cy, k, turn), img, box(C - r * 0.52, cy - r * 0.52, r * 1.04, r * 1.04), show)
        case .summer: // 해가 두 사람 색의 수평선에 걸린다
            fill(g, left.wash)
            let sun = Paint.mix(cy - 900, cy - r * 0.18, p) + sine(t / 1500) * 8, disk = Shapes.circle(C, sun, r * 0.94)
            g.fill(Shapes.circle(C, sun, r), Paint.white); g.fill(disk, ours)
            if let img, show > 0 { var h = g; h.clip(to: disk); h.opacity *= show; h.cover(img, box(C - r, sun - r, r * 2, r * 2)) }
            var h = g; h.opacity *= 0.86; h.fill(hill(cy + r * 0.3, 26, 620, t / 700), ours); g.fill(hill(cy + r * 0.5, 30, 780, -t / 900 + 2), right.wash)
        case .autumn: // 잎 두 장이 흔들리며 내려와 포갠다
            let q = Paint.on(t, 0, 2100), k = r * 1.16
            func fall(_ s: Double, _ late: Double) -> (x: Double, y: Double, turn: Double) {
                let u = Paint.out(Paint.on(t, late, 1900))
                return (C + s * r * 0.4 + sine(u * 10) * 260 * (1 - u) * s, Paint.mix(-r * 1.4, cy, u), s * 0.5 + sine(u * 8) * 1.4 * (1 - u) + sine(t / 1400 + s) * 0.02 * q)
            }
            let a = fall(-1, 0), b = fall(1, 220)
            overlap(g, Shapes.set(Shapes.leaf, a.x, a.y, k, a.turn), Shapes.set(Shapes.leaf, b.x, b.y, k, b.turn), img, box(C - r * 0.62, cy - r * 0.95, r * 1.24, r * 2.1), show)
            for (at, who) in [(a, left), (b, right)] {
                var h = g; h.translateBy(x: at.x, y: at.y); h.rotate(by: .radians(at.turn))
                var stem = Path(); stem.move(to: pt(0, k * 0.96)); stem.addLine(to: pt(0, k * 1.16)); h.line(stem, who.fill, 20)
            }
        case .winter: // 눈덩이 둘이 굴러와 붙고, 위에 눈이 쌓인다
            let far = Paint.mix(780, r * 0.47, p), a = Shapes.circle(C - far, cy, r), b = Shapes.circle(C + far, cy, r)
            overlap(g, a, b, img, box(C - r * 0.56, cy - r, r * 1.12, r * 2), show)
            let cap = r * 0.3 * Paint.out(Paint.on(t, 1300, 5200))
            if cap > 2 {
                for (one, x) in [(a, C - far), (b, C + far)] {
                    var h = g, snow = Path(); h.clip(to: one); snow.move(to: pt(x - r, cy - r - 10))
                    for i in 0...40 { let d = Double(i); snow.addLine(to: pt(x - r + d / 20 * r, cy - r + cap + sine(d * 0.9 + x) * cap * 0.16 + sine(d * 0.37) * cap * 0.14)) }
                    snow.addLine(to: pt(x + r, cy - r - 10)); snow.closeSubpath(); h.fill(snow, Paint.white)
                }
            }
        }
    }

    /// 달력 위에 뜨는 가로 배너. 왼쪽에 그 계절의 모양이 움직이고, 오른쪽은 글자 자리로 비워 둔다
    func banner(_ g: G, _ t: Double) {
        let k = 0.36, z = 0.4, r = [Season.spring: 390.0, .summer: 360, .autumn: 400, .winter: 360][season]!
        fill(g, bg)
        var e = self, h = g; e.H = H / k; e.wide = true
        h.translateBy(x: 215 - Paint.C * k, y: 0); h.scaleBy(x: k, y: k); e.art(h, t - 150, e.H * 0.5, r, photos.first, Paint.out(Paint.on(t, 1300, 700)))
        h = g; e.H = H / z; h.scaleBy(x: z, y: z); e.air(h, t, [Season.spring: 9, .summer: 6, .autumn: 5, .winter: 16][season]!)
    }

    /// 장면 사이: 꽃이 열리고, 물이 차고, 낙엽처럼 떨어지고, 눈이 덮는다
    func cross(_ g: G, _ p: Double, _ way: Double, old: (G) -> Void, next: (G) -> Void) {
        let C = Paint.C, both = Paint.both(p); var h = g
        if season == .autumn {
            next(g); h.translateBy(x: C + sine(p * 5) * 160 * way, y: H / 2 + p * p * H * 1.3); h.rotate(by: .radians(p * 0.55 * way)); h.translateBy(x: -C, y: -H / 2)
            h.clip(to: Path(CGRect(origin: .zero, size: size))); old(h); return
        }
        old(g) // 앞서 지나가는 테두리가 있어야 바탕색이 같은 두 장면 사이에서도 움직임이 보인다
        switch season {
        case .spring:
            let k = both * 3400, turn = (1 - p) * 1.6 * way
            g.fill(Shapes.set(Shapes.blossom, C, H * 0.54, k * 1.16, turn), ours); h.clip(to: Shapes.set(Shapes.blossom, C, H * 0.54, k, turn))
        case .summer:
            let y = Paint.mix(H + 230, -140, both)
            g.fill(hill(y - 110, 50, 860, p * 7 * way + 1), ours); h.clip(to: hill(y, 58, 720, p * 9 * way))
        default:
            let s = Self.W / 6
            func snow(_ late: Double) -> Path {
                var all = Path(), y = 0.0, r = 0
                while y < H + s {
                    for x in 0...6 { let q = Paint.out(Paint.clamp(p * 2.4 - late - y / H * 0.8 - Paint.rnd(x + r * 9, 4) * 0.28)); if q > 0 { all.addPath(Shapes.circle((Double(x) + Double(r % 2) / 2) * s, y, q * s * 0.78)) } }
                    y += s * 0.86; r += 1
                }
                return all
            }
            g.fill(snow(0), Paint.white); h.clip(to: snow(0.3))
        }
        next(h)
    }

    // MARK: 마지막 장. 그대로 공유 이미지가 된다

    func poster(_ g: G, _ d: Recap, _ t: Double) {
        let X = Self.X, W = Self.W, C = Paint.C, IN = Paint.IN
        let first = d.opener.mine == d.opener.yours ? "똑같이" : person(d.opener.mine > d.opener.yours).name, sea = season == .summer
        var facts: [(String, String)] = []
        func add(_ k: String, _ v: String?, _ part: Part = .stats) { if let v, show.contains(part), facts.count < 4, !facts.contains(where: { $0.0 == k }) { facts.append((k, v)) } }
        let days = d.days > 0 ? "\(d.days)일" : nil, peak = d.count > 4 ? d.peak : nil, top1 = d.topics.first?.label
        if !today { switch season {
        case .spring: add("먼저 말 건 사람", first); add("함께 보낸 날", days, .moments)
        case .summer: add("제일 뜨거웠던 날", d.hot.map { Say.short($0.at) }); add("자정을 넘긴 밤", d.nights > 0 ? "\(d.nights)번" : nil); add("같이 친 \(d.laughs)", d.giggle.count > 2 ? "\(Paint.num(d.giggle.count))개" : nil)
        case .autumn: add("많이 거둔 얘기", top1, .topics); add("함께 쓴 글자", "\(Paint.num(d.chars.sum))자"); add("함께 보낸 날", days, .moments)
        case .winter: add("따뜻한 말", d.care.sum > 0 ? "\(d.care.sum)번" : nil); add("잘 통하는 시간", peak)
        } }
        add("주고받은 말", "\(Paint.num(d.count))개"); if today || season != .autumn { add("제일 많이 한 얘기", top1, .topics) }; add("함께 보낸 날", days, .moments); add("잘 통하는 시간", peak)
        let said = !line.isEmpty ? line : show.contains(.quote) ? d.loved.map { "“\($0.text)”" } ?? "" : ""

        let rows = Double((facts.count + 1) / 2), low = bottom - 96 - rows * 158, y0 = top + 262 + (said.isEmpty ? 0 : 70), cy = (y0 + low) / 2, r = min(352, (low - y0) / 2 - 34)
        var h = g; fill(g, bg); if season == .autumn { h.opacity = 0.28; air(h, t, 6) }
        art(g, t - 150, sea ? cy - r * 0.06 : cy, sea ? r * 0.92 : r, photos.first, Paint.out(Paint.on(t, 1300, 700)))
        if season != .autumn { h.opacity = 0.6; air(h, t, season == .spring ? 10 : sea ? 6 : 34) }
        rise(g, today ? "오늘 우리는" : "\(word)의 우리는", X, top + 40, 48, ink, Paint.on(t, 80, 600), .bold); rise(g, d.persona.name, X - 4, top + 196, g.fit(d.persona.name, IN, 150), ink, Paint.on(t, 180, 900))
        if !said.isEmpty { rise(g, g.cut(said, IN, 46, .semibold), X, top + 278, 46, ink, Paint.on(t, 400, 600), .semibold) }
        h.opacity = Paint.on(t, 1200, 500)
        func tag(_ p: Person, _ x: Double, _ y: Double, _ side: G.Side) { h.put(p.name, x, y, g.fit(p.name, r * 0.72, 54), sea ? Paint.ink : p.fill.ink, .heavy, side) }
        if sea { tag(left, X, cy + r * 0.12, .left); tag(right, W - X, cy + r * 0.66, .right) } else {
            let far = season == .autumn ? 0.72 : 0.98, dy = season == .autumn ? -r * 0.12 : 18
            tag(left, C - r * far, cy + dy, .center); tag(right, C + r * far, cy + dy, .center)
        }
        for (i, f) in facts.enumerated() {
            let x = X + Double(i % 2) * (IN / 2 + 10), y = low + 62 + Double(i / 2) * 158, p = Paint.on(t, 900 + Double(i) * 130, 700)
            rise(g, f.0, x, y, 36, sub, p, .semibold); rise(g, f.1, x - 2, y + 74, g.fit(f.1, IN / 2 - 20, 66), ink, p)
        }
        g.put("\(left.name) & \(right.name), \(together)", X, bottom, 36, sub, .bold); g.put("ForUS", W - X, bottom, 36, sub, .extrabold, .right)
    }
}

extension Recap {
    /// 이 계절에 친 웃음소리의 종류
    var laughs: String { giggle.contains("ㅎ") ? (giggle.contains("ㅋ") ? "ㅋㅎ" : "ㅎ") : "ㅋ" }
}
