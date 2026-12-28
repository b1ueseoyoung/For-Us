import ForUSCore
import SwiftUI

/// 계절 리포트를 그리는 도구. 가로는 늘 1080 이고 세로만 화면을 따른다.
/// 그림은 시각 t(밀리초)만으로 정해지므로 화면과 공유할 이미지가 같은 코드를 쓴다
enum Paint {
    static let W = 1080.0, X = 84.0, IN = 912.0, C = 540.0, TAU = Double.pi * 2
    static let ink = RGB(0x15161A), night = RGB(0x111216), white = RGB(0xFFFFFF)

    static func clamp(_ v: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(b, max(a, v)) }
    static func mix(_ a: Double, _ b: Double, _ p: Double) -> Double { a + (b - a) * p }
    static func on(_ t: Double, _ at: Double, _ ms: Double) -> Double { clamp((t - at) / ms) }
    static func out(_ p: Double) -> Double { 1 - pow(1 - p, 4) }
    static func both(_ p: Double) -> Double { p < 0.5 ? 8 * pow(p, 4) : 1 - pow(2 - 2 * p, 4) / 2 }
    static func pop(_ p: Double) -> Double { p <= 0 ? 0 : 1 + 2.7 * pow(p - 1, 3) + 1.7 * pow(p - 1, 2) }
    /// 번호마다 늘 같은 값이 나오는 난수
    static func rnd(_ i: Int, _ k: Double = 1) -> Double { let v = sine(Double(i) * 127.1 + k * 311.7) * 43758.5453; return v - v.rounded(.down) }
    static func num(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "ko_KR"))) }
}

// 여러 형이 있는 함수를 길게 이어 쓰면 컴파일이 끝나지 않을 수 있어서 Double 하나로 정해 둔다
func sine(_ v: Double) -> Double { sin(v) }
func cosine(_ v: Double) -> Double { cos(v) }
func root(_ v: Double) -> Double { v.squareRoot() }
func fade(_ v: Double) -> Double { exp(v) }
func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: x, y: y, width: w, height: h) }

extension RGB {
    func blend(_ o: RGB, _ p: Double) -> RGB { var c = self; c.r += (o.r - r) * p; c.g += (o.g - g) * p; c.b += (o.b - b) * p; return c }
}

extension GraphicsContext {
    enum Side { case left, center, right }

    func fill(_ p: Path, _ c: RGB) { fill(p, with: .color(Color(c))) }
    func fill(_ p: Path, _ c: Color) { fill(p, with: .color(c)) }
    func line(_ p: Path, _ c: RGB, _ width: Double) { stroke(p, with: .color(Color(c)), style: StrokeStyle(lineWidth: width, lineCap: .round)) }

    // MARK: 글자. y 는 글자의 밑줄이다

    func text(_ s: String, _ size: Double, _ weight: Suite = .heavy) -> ResolvedText {
        resolve(Text(s).font(.custom("SUITE-\(weight.rawValue)", fixedSize: size)).tracking(-size * (weight == .heavy || weight == .extrabold ? 0.055 : 0.035)))
    }
    static let room = CGSize(width: 1e5, height: 1e5)
    func width(_ s: String, _ size: Double, _ weight: Suite = .heavy) -> Double { text(s, size, weight).measure(in: Self.room).width }
    /// 너비 안에 들어가는 크기. big 보다 커지지는 않는다
    func fit(_ s: String, _ most: Double, _ big: Double, _ weight: Suite = .heavy) -> Double { let w = width(s, big, weight); return w > most ? big * most / w : big }

    func put(_ s: String, _ x: Double, _ y: Double, _ size: Double, _ color: Color, _ weight: Suite = .heavy, _ side: Side = .left) {
        var t = text(s, size, weight); t.shading = .color(color)
        let box = t.measure(in: Self.room), x0 = side == .right ? x - box.width : side == .center ? x - box.width / 2 : x
        draw(t, in: CGRect(x: x0, y: y - t.firstBaseline(in: Self.room), width: box.width + 2, height: box.height + 2))
    }
    func put(_ s: String, _ x: Double, _ y: Double, _ size: Double, _ color: RGB, _ weight: Suite = .heavy, _ side: Side = .left) { put(s, x, y, size, Color(color), weight, side) }

    /// 넘치면 끝을 줄인다
    func cut(_ s: String, _ most: Double, _ size: Double, _ weight: Suite) -> String {
        if width(s, size, weight) <= most { return s }
        var t = s
        while !t.isEmpty && width(t + "…", size, weight) > most { t.removeLast() }
        return t.trimmingCharacters(in: .whitespaces) + "…"
    }
    func wrap(_ s: String, _ most: Double, _ limit: Int, _ size: Double, _ weight: Suite) -> [String] {
        var lines: [String] = [], row = ""
        func close() { lines.append(row.trimmingCharacters(in: .whitespacesAndNewlines)); row = "" }
        for word in s.split(omittingEmptySubsequences: true, whereSeparator: \.isWhitespace).map(String.init) {
            if !row.isEmpty && width(row + word, size, weight) > most { close() }
            row += word + " "
        }
        close()
        if lines.count > limit { lines = Array(lines[..<(limit - 1)]) + [lines[(limit - 1)...].joined(separator: " ")] }
        return lines.map { cut($0, most, size, weight) }
    }

    /// 사진을 칸에 가득 채운다
    func cover(_ img: UIImage, _ r: CGRect) {
        let k = max(r.width / img.size.width, r.height / img.size.height), w = img.size.width * k, h = img.size.height * k
        var g = self; g.clip(to: Path(r))
        g.draw(Image(uiImage: img), in: CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h))
    }
    /// 가운데에서 번지는 빛
    func glow(_ x: Double, _ y: Double, _ r: Double, _ c: RGB, _ size: CGSize) {
        fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [Color(c), Color(c).opacity(0)]), center: CGPoint(x: x, y: y), startRadius: 20, endRadius: r))
    }
}

/// 단위 크기로 그려 둔 모양들
enum Shapes {
    static func circle(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: max(0, r * 2), height: max(0, r * 2))) }
    /// 모양을 돌리고 키워서 제자리에 놓는다
    static func set(_ p: Path, _ x: Double, _ y: Double, _ r: Double, _ turn: Double = 0) -> Path { p.applying(CGAffineTransform(translationX: x, y: y).rotated(by: turn).scaledBy(x: r, y: r)) }

    static let petal = curve([(0, -0.82), (0.14, -1), (0.72, -0.92), (0.7, -0.2), (0.66, 0.4), (0.26, 0.8), (0, 1), (-0.26, 0.8), (-0.66, 0.4), (-0.7, -0.2), (-0.72, -0.92), (-0.14, -1), (0, -0.82)])
    static let leaf = curve([(0, -1), (0.5, -0.66), (0.74, -0.12), (0.56, 0.34), (0.42, 0.7), (0.16, 0.84), (0, 1), (-0.16, 0.84), (-0.42, 0.7), (-0.56, 0.34), (-0.74, -0.12), (-0.5, -0.66), (0, -1)])
    static let blossom: Path = {
        var p = circle(0, 0, 0.34)
        for i in 0..<5 { p = p.union(petal.applying(CGAffineTransform(rotationAngle: Double(i) * .pi * 0.4).translatedBy(x: 0, y: -0.52).scaledBy(x: 0.5, y: 0.5))) }
        return p
    }()
    /// 첫 점에서 시작해 세 점씩 굽은 선으로 잇는다
    private static func curve(_ v: [(Double, Double)]) -> Path {
        let q = v.map { CGPoint(x: $0.0, y: $0.1) }; var p = Path(); p.move(to: q[0])
        for i in stride(from: 1, to: q.count, by: 3) { p.addCurve(to: q[i + 2], control1: q[i], control2: q[i + 1]) }
        p.closeSubpath(); return p
    }
    /// 채팅과 같은 말풍선. 말한 쪽 위 모서리만 뾰족하다
    static func bubble(_ r: CGRect, mine: Bool, _ c: Double? = nil) -> Path {
        let c = c ?? r.height * 0.42
        return Path(roundedRect: r, cornerRadii: .init(topLeading: mine ? c : c * 0.25, bottomLeading: c, bottomTrailing: c, topTrailing: mine ? c * 0.25 : c))
    }
    /// 고리의 한 조각
    static func slice(_ x: Double, _ y: Double, _ r0: Double, _ r1: Double, _ a: Double, _ half: Double) -> Path {
        var p = Path(); let c = CGPoint(x: x, y: y)
        p.addArc(center: c, radius: r1, startAngle: .radians(a - half), endAngle: .radians(a + half), clockwise: false)
        p.addArc(center: c, radius: r0, startAngle: .radians(a + half), endAngle: .radians(a - half), clockwise: true)
        p.closeSubpath(); return p
    }
}
