import Foundation

/// 사람마다 고르는 색. fill 은 말풍선, deep 은 흰 바탕 위의 글자와 아이콘.
public enum Tint: String, Codable, CaseIterable, Sendable {
    case apricot, lilac, sky, lime, mint, lemon, navy, charcoal

    public var name: String { ["살구", "라일락", "하늘", "연두", "민트", "레몬", "딥 블루", "차콜"][Self.allCases.firstIndex(of: self)!] }
    public var fill: RGB {
        switch self {
        case .apricot: RGB(0xFFBA90)
        case .lilac: RGB(0xCDB7FF)
        case .sky: RGB(0x8CC6FF)
        case .lime: RGB(0xC3E66A)
        case .mint: RGB(0x84E2C7)
        case .lemon: RGB(0xFFDF57)
        case .navy: RGB(0x2A4A9E)
        case .charcoal: RGB(0x474B55)
        }
    }
    /// 딥 블루와 차콜은 어두워서 위에 흰 글자를 얹는다
    public var dark: Bool { self == .navy || self == .charcoal }
    /// 어두운 글자를 얹는 넓은 바탕에 쓰는 색. 어두운 색만 옅게 푼다
    public var wash: RGB { self == .navy ? RGB(0x93A9E0) : self == .charcoal ? RGB(0xC6C9D0) : fill }
    /// 밤처럼 어두운 바탕에 놓는 색. 어두운 색만 조금 밝힌다
    public var lit: RGB { self == .navy ? RGB(0x556EB1) : self == .charcoal ? RGB(0x6C6F77) : fill }
    public var deep: RGB {
        switch self {
        case .apricot: RGB(0xAD4A14)
        case .lilac: RGB(0x6F45C6)
        case .sky: RGB(0x1767C2)
        case .lime: RGB(0x526E08)
        case .mint: RGB(0x0C7460)
        case .lemon: RGB(0x7A6200)
        case .navy: RGB(0x1F3A85)
        case .charcoal: RGB(0x343840)
        }
    }
    /// 화면과 리포트에서 한 사람을 나타내는 색들
    public struct Look: Equatable, Sendable { public var fill, deep, wash, lit: RGB }
    public var look: Look { Look(fill: fill, deep: deep, wash: wash, lit: lit) }
    /// 옆 사람과 나란히 놓을 때의 색. 둘이 같은 색을 골랐으면 상대 쪽을 옅게 풀어서 누구 것인지 보이게 한다
    public func beside(_ me: Tint) -> Look {
        if self != me { return look }
        let white = RGB(0xFFFFFF), pale = dark ? wash : fill.toward(white, 0.55)
        return Look(fill: pale, deep: deep.toward(RGB(0), 0.4), wash: dark ? wash.toward(white, 0.55) : pale, lit: pale)
    }
    /// 두 사람의 색이 만난 "우리 색". 순서를 바꿔도 같은 색이다.
    public static func ours(_ a: Tint, _ b: Tint) -> (fill: RGB, deep: RGB) {
        var p = a.fill.lch, q = b.fill.lch
        if a == .charcoal { p.h = q.h }; if b == .charcoal { q.h = p.h } // 차콜은 색감이 거의 없어서 상대의 색을 따른다
        var turn = q.h - p.h
        if turn > 180 { turn -= 360 } else if turn < -180 { turn += 360 }
        let calm = 1 - 0.5 * max(0, abs(turn) - 115) / 65 // 색감이 서로 반대인 두 색은 가운데가 형광색으로 튀어서 그만큼 차분하게 낮춘다
        let l = a.dark || b.dark ? 0.66 : (p.l + q.l) / 2 - 0.07, c = ((p.c + q.c) / 2 + 0.02) * calm, h = p.h + turn / 2
        return (RGB(l: l, c: c, h: h), RGB(l: 0.47, c: c, h: h))
    }
}

public struct RGB: Equatable, Sendable {
    public var r, g, b: Double
    public init(_ hex: UInt32) { r = Double(hex >> 16 & 255) / 255; g = Double(hex >> 8 & 255) / 255; b = Double(hex & 255) / 255 }

    /// OKLCH 에서. 화면이 낼 수 없는 값은 잘라 낸다.
    init(l: Double, c: Double, h: Double) {
        let a = c * cos(h * .pi / 180), b2 = c * sin(h * .pi / 180)
        let L = pow(l + 0.3963377774 * a + 0.2158037573 * b2, 3)
        let M = pow(l - 0.1055613458 * a - 0.0638541728 * b2, 3)
        let S = pow(l - 0.0894841775 * a - 1.2914855480 * b2, 3)
        func gamma(_ v: Double) -> Double { let v = min(max(v, 0), 1); return v <= 0.0031308 ? 12.92 * v : 1.055 * pow(v, 1 / 2.4) - 0.055 }
        r = gamma(4.0767416621 * L - 3.3077115913 * M + 0.2309699292 * S)
        g = gamma(-1.2684380046 * L + 2.6097574011 * M - 0.3413193965 * S)
        b = gamma(-0.0041960863 * L - 0.7034186147 * M + 1.7076147010 * S)
    }
    private static func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    var lch: (l: Double, c: Double, h: Double) {
        let R = Self.linear(r), G = Self.linear(g), B = Self.linear(b)
        let l = cbrt(0.4122214708 * R + 0.5363325363 * G + 0.0514459929 * B)
        let m = cbrt(0.2119034982 * R + 0.6806995451 * G + 0.1073969566 * B)
        let s = cbrt(0.0883024619 * R + 0.2817188376 * G + 0.6299787005 * B)
        let a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
        let b2 = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
        return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, hypot(a, b2), atan2(b2, a) * 180 / .pi)
    }
    /// 다른 색 쪽으로 p 만큼 다가간 색
    public func toward(_ o: RGB, _ p: Double) -> RGB { var c = self; c.r += (o.r - r) * p; c.g += (o.g - g) * p; c.b += (o.b - b) * p; return c }
    public var hex: String { String(format: "#%02x%02x%02x", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded())) }
    /// 이 색 위에 얹을 글자색. 어두운 글자가 읽히지 않으면 흰 글자
    public var ink: RGB { let dark = RGB(0x15161A); return dark.contrast(self) >= 4.5 ? dark : RGB(0xFFFFFF) }
    /// 두 색의 명암비
    public func contrast(_ o: RGB) -> Double {
        func y(_ c: RGB) -> Double { 0.2126 * Self.linear(c.r) + 0.7152 * Self.linear(c.g) + 0.0722 * Self.linear(c.b) + 0.05 }
        return max(y(self), y(o)) / min(y(self), y(o))
    }
}
