import CoreImage
import ForUSCore
import SwiftUI

/// 리포트를 보내는 모양. 한 장 요약은 리포트의 마지막 장과 같다
enum Format: String, CaseIterable, Identifiable {
    case recap = "한 장 요약", ticket = "티켓", polaroid = "폴라로이드"
    var id: String { rawValue }
}
/// 넣고 뺄 수 있는 것
enum Part: String, CaseIterable, Identifiable {
    case topics = "많이 한 얘기", moments = "함께 보낸 날", stats = "메시지·사진 수", quote = "반응 받은 말"
    var id: String { rawValue }
}

extension Stage {
    private static let paper = RGB(0xFDFDFC), faint = Color(RGB(0x6D727C)), INK = Paint.ink

    func keepsake(_ g: G, _ format: Format, _ d: Recap) {
        switch format {
        case .recap: poster(g, d, 2e4)
        case .ticket: ticket(g, d)
        case .polaroid: polaroid(g, d)
        }
    }

    // MARK: 티켓. 아래쪽은 두 사람의 색으로 나뉜 보관용 반쪽이고, 가운데 도장은 두 반쪽에 걸쳐 찍힌다

    private func ticket(_ g: G, _ d: Recap) {
        let TW = 880.0, TH = 1640.0, X0 = (Paint.W - TW) / 2, Y0 = 118.0, PAD = 62.0, IN = TW - PAD * 2, STUB = 250.0, S = TH - STUB, N = 30.0
        let top = show.contains(.topics) ? d.topics.first : nil, pic = photos.first
        var y = 0.0, ops: [(G, Double) -> Void] = []
        func add(_ h: Double, _ draw: ((G, Double) -> Void)? = nil) { let at = y; if let draw { ops.append { draw($0, $1 + at) } }; y += h }

        add(54)
        if top != nil { add(50) { $0.put("\(today ? "오늘" : word + "에") 제일 많이 한 얘기", PAD, $1 + 34, 34, Self.faint, .semibold) } }
        let title = top?.label ?? "\(word) 우리", big = g.width(title, 104) <= IN ? 104.0 : 78
        for l in g.wrap(title, IN, 2, big, .heavy) { add(big * 1.16) { $0.put(l, PAD - 4, $1 + big * 0.92, big, Self.INK) } }
        if !line.isEmpty { add(8); for l in g.wrap(line, IN, 2, 40, .semibold) { add(54) { $0.put(l, PAD, $1 + 40, 40, Self.INK, .semibold) } } }
        add(38)
        var facts = [("날짜", range), ("우리", together)]
        if show.contains(.stats) { facts.append(("메시지", "\(Paint.num(d.count))개")); if d.photos.count > 0 { facts.append(("사진", "\(d.photos.count)장")) } }
        let widths = facts.map { g.width($0.1, 40, .extrabold) }, space = min(64, (IN - widths.reduce(0, +)) / Double(max(1, facts.count - 1)))
        add(88) { h, at in
            var x = PAD
            for (i, f) in facts.enumerated() { h.put(f.0, x, at + 26, 28, Self.faint, .semibold); h.put(f.1, x, at + 74, 40, Self.INK, .extrabold); x += widths[i] + space }
        }
        /// 다 들어가는 만큼만 적고 중간에서 자르지 않는다
        func list(_ xs: [String]) -> String {
            var out = xs[0]
            for x in xs.dropFirst() { if g.width(out + ", " + x, 32, .bold) > IN - 240 { break }; out += ", " + x }
            return out
        }
        var rows: [(String, String)] = []
        if show.contains(.topics) && d.topics.count > 1 { rows.append(("또 많이 한 얘기", list(d.topics.dropFirst().prefix(3).map { "\($0.label) \($0.n)" }))) }
        if show.contains(.moments) && !d.walks.isEmpty { rows.append(("함께 보낸 날", list(d.walks.map(\.label)))) }
        if show.contains(.quote), let q = d.loved { rows.append(("반응 받은 말", "“\(q.text)”")) }
        if !rows.isEmpty { add(26) }
        for r in rows {
            add(72) { h, at in
                h.fill(Path(box(PAD, at, IN, 2)), Color(Self.INK).opacity(0.12)); h.put(r.0, PAD, at + 48, 30, Self.faint, .semibold)
                h.put(h.cut(r.1, IN - 240, 32, .bold), TW - PAD, at + 48, 32, Self.INK, .bold, .right)
            }
        }
        add(44)

        // 바탕은 사진을 아주 흐리게 깐 것이다
        let whole = Path(CGRect(origin: .zero, size: size))
        if let pic {
            g.cover(pic.soft(size.height / size.width), CGRect(origin: .zero, size: size))
            g.fill(whole, with: .linearGradient(Gradient(colors: [.black.opacity(0.14), .black.opacity(0.58)]), startPoint: .zero, endPoint: pt(0, H)))
        } else { g.fill(whole, RGB(0xE9E9E6)) }

        let PH = S - y, half = TW / 2, shape = Path(roundedRect: box(0, 0, TW, TH), cornerRadius: 46).subtracting(Shapes.circle(0, S, N)).subtracting(Shapes.circle(TW, S, N))
        var h = g; h.translateBy(x: X0, y: Y0)
        var shade = h; shade.addFilter(.shadow(color: .black.opacity(0.34), radius: 35, y: 30)); shade.fill(shape, Self.paper)
        h.clip(to: shape)
        if let pic { h.cover(pic, box(0, 0, TW, PH)) } else { // 사진이 없으면 두 색이 겹친 그림을 놓는다
            let r = min(PH * 0.44, 270), c = PH / 2 + 14, a = Shapes.circle(half - r * 0.6, c, r), b = Shapes.circle(half + r * 0.6, c, r)
            h.fill(a, left.fill); h.fill(b, right.fill); h.fill(a.intersection(b), ours)
        }
        for op in ops { op(h, PH) }
        h.fill(Path(box(0, S, half, STUB)), left.fill); h.fill(Path(box(half, S, half, STUB)), right.fill)
        let dots = StrokeStyle(lineWidth: 7, lineCap: .round, dash: [0, 20])
        h.stroke(Path { p in p.move(to: pt(N + 24, S)); p.addLine(to: pt(TW - N - 20, S)); p.move(to: pt(half, S + 24)); p.addLine(to: pt(half, TH - 14)) }, with: .color(Color(Self.INK).opacity(0.5)), style: dots)
        h.fill(Shapes.circle(half, S + STUB / 2 + 4, 82), ours); h.put(together, half, S + STUB / 2 + 18, h.fit(together, 140, 38), Self.INK, .heavy, .center)
        for (p, x, side) in [(left, PAD, G.Side.left), (right, TW - PAD, G.Side.right)] {
            h.put("보관용", x, S + 96, 28, Self.INK, .semibold, side); h.put(h.cut(p.name, half - PAD - 100, 60, .heavy), x, S + 170, 60, Self.INK, .heavy, side)
        }
        g.put("ForUS", Paint.C, Y0 + TH + 76, 36, pic == nil ? Self.faint : Color.white.opacity(0.82), .bold, .center)
    }

    // MARK: 폴라로이드. 메모장 한 장에 즉석사진을 붙이고 아래에 적은 모양

    private static let RULE = 96.0

    private func polaroid(_ g: G, _ d: Recap) {
        let pics = Array(photos.prefix(3).enumerated()), X = 72.0, IN = Paint.W - X * 2, whole = Path(CGRect(origin: .zero, size: size))
        if pics.isEmpty { return }
        g.fill(whole, RGB(0xFBFAF5))
        for y in stride(from: Self.RULE, to: H, by: Self.RULE) { g.fill(Path(box(0, y, Paint.W, 2.5)), Color(RGB(0x3A4878)).opacity(0.15)) }
        g.fill(whole, with: .tiledImage(Image(uiImage: Texture.grain))); daylight(g, 0.24)

        // 반응이 많은 사진이 마지막(맨 위)에 온다. 가로 사진은 와이드, 세로 사진은 미니 필름에 넣는다
        struct Spot { var x: Double, y: Double, w: Double, h: Double, turn: Double, tape: RGB }
        let spots: [Spot] = switch pics.count {
        case 1: [Spot(x: 540, y: 836, w: 940, h: 1230, turn: -0.025, tape: ours)]
        case 2: [Spot(x: 720, y: 440, w: 640, h: 700, turn: 0.085, tape: right.fill), Spot(x: 470, y: 912, w: 930, h: 1080, turn: -0.035, tape: ours)]
        default: [Spot(x: 290, y: 416, w: 560, h: 640, turn: -0.1, tape: left.fill), Spot(x: 778, y: 400, w: 580, h: 640, turn: 0.07, tape: right.fill), Spot(x: 548, y: 912, w: 930, h: 1080, turn: -0.035, tape: ours)]
        }
        for (n, one) in pics.reversed().enumerated() {
            let s = spots[n], note = notes.indices.contains(one.offset) ? notes[one.offset] : Note()
            film(g, one.element, x: s.x, y: s.y, mw: s.w, mh: s.h, turn: s.turn, tape: s.tape, label: show.contains(.moments) ? note.label : "", date: note.date)
        }
        if show.contains(.quote), let q = d.loved { sticker(g, q.text, person(q.mine).fill, q.mine) }

        let top = show.contains(.topics) ? d.topics.first : nil
        let said = !line.isEmpty ? line : top.map { "\(today ? "오늘은" : word + "엔") \(Remember.josa($0.label, "을", "를")) 제일 많이 했다" } ?? "\(word) 우리"
        let big = max(64, g.fit(said, IN, 84, .bold)), lead = g.wrap(said, IN, 2, big, .bold)
        var facts = [range]
        if show.contains(.stats) { facts.append("메시지 \(Paint.num(d.count))개"); if d.photos.count > 0 { facts.append("사진 \(d.photos.count)장") } }
        var y = Self.RULE * (lead.count > 1 ? 16 : 17)
        for l in lead {
            if let top, line.isEmpty, let at = l.range(of: top.label) { // 제일 많이 한 얘기에 형광펜
                let x0 = X + g.width(String(l[..<at.lowerBound]), big, .bold), w = g.width(top.label, big, .bold)
                var h = g; h.blendMode = .multiply; h.opacity = 0.75
                h.fill(Path { p in p.addLines([pt(x0 - 12, y - 58), pt(x0 + w + 14, y - 64), pt(x0 + w + 8, y - 6), pt(x0 - 6, y - 2)]) }, ours)
            }
            g.put(l, X, y - 14, big, RGB(0x23262E), .bold); y += Self.RULE
        }
        g.put(facts.joined(separator: ", "), X, y - 18, 46, RGB(0x23262E), .medium)
        let foot = Color(RGB(0x6A6B74)); g.put("\(left.name) & \(right.name), \(together)", X, H - 62, 34, foot, .bold); g.put("ForUS", Paint.W - X, H - 62, 34, foot, .bold, .right)
        daylight(g, 0.08) // 사진과 글씨 위에도 같은 빛이 옅게 걸린다
    }

    /// 창으로 들어온 빛
    private func daylight(_ g: G, _ alpha: Double) {
        var h = g; h.blendMode = .multiply; h.opacity = alpha
        h.draw(Image(uiImage: Texture.window), in: box(-40, -40, Paint.W + 80, H + 80))
    }
    private func film(_ g: G, _ img: UIImage, x: Double, y: Double, mw: Double, mh: Double, turn: Double, tape: RGB, label: String, date: String) {
        let wide = img.size.width > img.size.height * 1.12, fw = wide ? 108.0 : 54, fx = wide ? 4.5 : 4, fi = wide ? 99.0 : 46 // 실제 필름 치수(mm)
        let k = min(mw / fw, mh / 86), w = fw * k, h = 86 * k, px = fx * k, py = 7 * k, pw = fi * k, ph = 62 * k, pic = box(px, py, pw, ph)
        let card = Path(roundedRect: box(0, 0, w, h), cornerRadius: k * 1.1), glass = Path(roundedRect: pic, cornerRadius: k * 0.5)
        var c = g; c.translateBy(x: x, y: y); c.rotate(by: .radians(turn)); c.translateBy(x: -w / 2, y: -h / 2)
        var shade = c; shade.addFilter(.shadow(color: Color(RGB(0x30241C)).opacity(0.34), radius: 32, x: 20, y: 38)); shade.fill(card, RGB(0xF6F4EE))
        shade = c; shade.addFilter(.shadow(color: Color(RGB(0x30241C)).opacity(0.3), radius: 5, x: 2, y: 4)); shade.fill(card, RGB(0xF6F4EE))
        c.fill(card, with: .linearGradient(Gradient(colors: [Color(RGB(0xFFFEFB)), Color(RGB(0xF1EEE6))]), startPoint: .zero, endPoint: pt(w, h))); c.fill(card, with: .tiledImage(Image(uiImage: Texture.grain)))

        // 검정이 살짝 뜨고 밝은 곳이 따뜻한 즉석필름의 색
        var p = c; p.clip(to: glass); p.cover(img, pic)
        func wash(_ mode: G.BlendMode, _ s: G.Shading) { var q = p; q.blendMode = mode; q.fill(glass, with: s) }
        let far = root(pw * pw + ph * ph), warm = Color(RGB(0xFFFAF0)), dim = Color(RGB(0x281E32))
        wash(.lighten, .color(Color(RGB(0x222A3A)))); wash(.multiply, .color(Color(RGB(0xFFF5E6))))
        wash(.screen, .radialGradient(Gradient(colors: [warm.opacity(0.2), warm.opacity(0)]), center: pt(px + pw * 0.45, py + ph * 0.4), startRadius: 0, endRadius: far * 0.34))
        wash(.multiply, .radialGradient(Gradient(colors: [dim.opacity(0), dim.opacity(0.36)]), center: pt(px + pw / 2, py + ph / 2), startRadius: min(pw, ph) * 0.4, endRadius: far * 0.55))
        c.stroke(glass, with: .color(Color(RGB(0x14121A)).opacity(0.36)), lineWidth: 3)

        let size = min(k * 5, 60), low = py + ph + (h - py - ph) * 0.62, ink = RGB(0x23262E), dw = date.isEmpty ? 0 : c.width(date, size * 0.74, .medium)
        if !date.isEmpty { c.put(date, px + pw - 6, low, size * 0.74, ink, .medium, .right) }
        if !label.isEmpty { c.put(c.cut(label, pw - dw - 30, size, .bold), px + 6, low, size, ink, .bold) }

        // 종이테이프
        let tw = max(150, min(w * 0.34, 230)), th = 58.0
        var t = g; t.translateBy(x: x + sine(turn) * (h / 2 - 8), y: y - cosine(turn) * (h / 2 - 8)); t.rotate(by: .radians(turn - 0.07))
        let strip = Path { p in
            p.move(to: pt(-tw / 2, -th / 2)); p.addLine(to: pt(tw / 2, -th / 2))
            for i in 1...8 { p.addLine(to: pt(tw / 2 - (i % 2 == 1 ? 7 : 0), -th / 2 + th * Double(i) / 8)) }
            for i in stride(from: 8, through: 0, by: -1) { p.addLine(to: pt(-tw / 2 + (i % 2 == 1 ? 7 : 0), -th / 2 + th * Double(i) / 8)) }
        }
        t.opacity = 0.84; var ts = t; ts.addFilter(.shadow(color: Color(RGB(0x282018)).opacity(0.22), radius: 4, y: 3)); ts.fill(strip, tape)
        t.opacity = 0.3; t.fill(Path(box(-tw / 2 + 8, -th / 2, tw - 16, 9)), Paint.white)
    }
    /// 반응 받은 말: 그 사람 색의 말풍선 스티커
    private func sticker(_ g: G, _ text: String, _ color: RGB, _ mine: Bool) {
        let lines = g.wrap(text, 520, 2, 46, .bold), w = lines.map { g.width($0, 46, .bold) }.max()! + 72, h = Double(lines.count) * 62 + 44, x = mine ? -w : 0
        var c = g; c.translateBy(x: mine ? 1000 : 80, y: 1130); c.rotate(by: .radians(mine ? 0.05 : -0.05))
        var shade = c; shade.addFilter(.shadow(color: Color(RGB(0x30241C)).opacity(0.36), radius: 10, y: 8)); shade.fill(Shapes.bubble(box(x - 11, -11, w + 22, h + 22), mine: mine, 48), Paint.white)
        c.fill(Shapes.bubble(box(x, 0, w, h), mine: mine, 38), color)
        for (n, l) in lines.enumerated() { c.put(l, x + 36, 68 + Double(n) * 62, 46, Self.INK, .bold) }
    }
}

/// 한 번 만들어 두고 쓰는 무늬
enum Texture {
    private static func make(_ w: Double, _ h: Double, _ draw: (CGContext) -> Void) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: f).image { $0.cgContext.interpolationQuality = .high; draw($0.cgContext) }
    }
    /// 종이 결
    static let grain = make(160, 160) { c in
        for i in 0..<25600 { c.setFillColor(gray: Paint.rnd(i, 11), alpha: 0.05); c.fill(CGRect(x: i % 160, y: i / 160, width: 1, height: 1)) }
    }
    /// 창살 사이로 들어온 빛. 아주 작게 그린 뒤 키워서 부드럽게 번지게 한다
    static let window: UIImage = {
        var t = make(54, 96) { c in
            c.setFillColor(red: 0.42, green: 0.353, blue: 0.322, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: 54, height: 96)); c.setBlendMode(.clear)
            let panes: [(Double, Double)] = [(6, 2), (27, -3), (1, 37), (22, 32), (-4, 72), (17, 67)]
            for (x, y) in panes { c.addLines(between: [pt(x, y + 5), pt(x + 18, y), pt(x + 14, y + 30), pt(x - 4, y + 35)]); c.fillPath() }
        }
        for _ in 0..<2 { let small = t, w = Double(t.size.width) * 3, h = Double(t.size.height) * 3; t = make(w, h) { _ in small.draw(in: box(0, 0, w, h)) } }
        return t
    }()
}

extension UIImage {
    private static let lens = CIContext()
    /// 화면 비율에 맞춰 잘라 흐리게 만든다
    func soft(_ tall: Double) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        let w = 270.0, h = (w * tall).rounded(), k = max(w / Double(size.width), h / Double(size.height)), iw = Double(size.width) * k, ih = Double(size.height) * k
        let small = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: f).image { _ in draw(in: box((w - iw) / 2, (h - ih) / 2, iw, ih)) }
        guard let sharp = CIImage(image: small), let out = Self.lens.createCGImage(sharp.clampedToExtent().applyingGaussianBlur(sigma: 11), from: sharp.extent) else { return small }
        return UIImage(cgImage: out)
    }
}
