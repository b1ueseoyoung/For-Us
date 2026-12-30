import Foundation

/// 데이트 코스. 순서와 머무는 시간은 AI 나 가까운 순서로 정하고, 이동 시간과 시각은 언제나 여기서 셈한다
public enum Course {
    public struct Point: Codable, Equatable, Sendable {
        public var lat: Double, lng: Double
        public init(_ lat: Double, _ lng: Double) { self.lat = lat; self.lng = lng }
        public func km(_ o: Point) -> Double {
            let r = Double.pi / 180, a = pow(sin((o.lat - lat) * r / 2), 2) + cos(lat * r) * cos(o.lat * r) * pow(sin((o.lng - lng) * r / 2), 2)
            return 12742 * asin(min(1, sqrt(a)))
        }
    }
    /// 순서를 정하는 동안의 장소 하나
    public struct Place: Equatable, Sendable {
        public var name: String, point: Point?, stay: Int, tip: String?
        public init(_ name: String, _ point: Point? = nil, stay: Int? = nil, tip: String? = nil) { self.name = name; self.point = point; self.stay = stay ?? Course.stay(name); self.tip = tip }
    }
    /// AI 의 답. i 는 보낸 장소의 번호
    public struct Leg: Codable, Equatable, Sendable {
        public var i: Int, stay: Int, tip: String?
        public init(i: Int, stay: Int, tip: String?) { self.i = i; self.stay = stay; self.tip = tip }
    }
    /// 다 짠 코스의 한 곳. 대화로 보내는 것은 이것뿐이고 위치는 들어 있지 않다
    public struct Stop: Codable, Equatable, Sendable {
        public var name: String, at: Date, tip: String?
        /// 앞의 곳에서 오는 데 걸리는 분. 위치를 찾지 못했으면 nil
        public var move: Int?, walk: Bool?
    }
    public static let most = 6, longest = 20

    private static let show = Rx("영화|뮤지컬|연극|공연|콘서트|경기|야구|축구"), park = Rx("놀이공원|롯데월드|에버랜드|아쿠아리움"), art = Rx("전시|미술관|박물관|방탈출|노래방|보드게임|볼링"), meal = Rx("밥|식당|맛집|고기|초밥|파스타|우동|라멘|브런치|레스토랑|술집|와인|포차")
    static func stay(_ name: String) -> Int { park.test(name) ? 240 : show.test(name) ? 130 : art.test(name) ? 90 : meal.test(name) ? 75 : 60 }

    /// 두 곳 사이를 가는 데 걸리는 시간. 곧은 거리로 어림한다
    public static func travel(_ a: Point?, _ b: Point?) -> (minutes: Int, walk: Bool)? {
        guard let a, let b else { return nil }
        let km = a.km(b) * 1.3 // 길은 곧지 않다
        if km < 1.6 { return (max(1, Int((km / 4.2 * 60).rounded(.up))), true) }
        let m = km < 40 ? 12 + km / 22 * 60 : 40 + km / 70 * 60
        return (Int((m / 5).rounded(.up)) * 5, false)
    }
    /// AI 에 보내는 표. 모르면 -1
    public static func gaps(_ xs: [Place]) -> [[Int]] { xs.map { a in xs.map { b in a == b ? 0 : travel(a.point, b.point)?.minutes ?? -1 } } }

    /// 같은 이름이 여럿이면 다른 곳들과 가까운 것을 고른다. 100km 넘게 떨어졌으면 엉뚱한 곳을 찾은 것으로 보고 비워 둔다
    public static func settle(_ found: [[Point]]) -> [Point?] {
        func far(_ c: Point) -> Double { found.reduce(0) { s, xs in s + min(100, xs.map { $0.km(c) }.min() ?? 0) } }
        guard let hub = found.flatMap({ $0 }).min(by: { far($0) < far($1) }) else { return found.map { _ in nil } }
        return found.map { xs in xs.min { $0.km(hub) < $1.km(hub) }.flatMap { $0.km(hub) <= 100 ? $0 : nil } }
    }

    /// AI 없이 정하는 순서. 이름에 시각이 있으면 그 순서를 지키고, 나머지는 이동 시간의 합이 가장 짧게.
    /// 위치를 모르는 곳은 아는 곳들 사이에 끼우지 않는다
    public static func near(_ xs: [Place], from start: Date, calendar cal: Calendar = .current) -> [Int] {
        let gap = gaps(xs).map { $0.map { $0 < 0 ? 1000 : $0 } }, clock = xs.map { fixed($0.name, start, cal) }
        var best = Array(xs.indices), least = Int.max
        func walk(_ path: [Int], _ cost: Int) {
            if cost >= least { return }
            if path.count == xs.count { best = path; least = cost; return }
            for i in xs.indices where !path.contains(i) {
                let late = clock[i].map { t in path.contains { clock[$0].map { $0 > t } ?? false } } ?? false
                walk(path + [i], cost + (path.last.map { gap[$0][i] } ?? 0) + (late ? 10_000 : 0))
            }
        }
        walk([], 0)
        return best
    }
    private static func fixed(_ name: String, _ start: Date, _ cal: Calendar) -> Date? {
        Dates.clock(name).flatMap { $0.hour < 24 ? cal.date(bySettingHour: $0.hour, minute: $0.minute, second: 0, of: start) : nil }
    }

    /// 달력에 적을 이름. 첫 장소에 함께 적은 시각은 뺀다: "영화 7시" → "영화 데이트"
    public static func title(_ first: String) -> String {
        let name = Remember.timeless(first)
        return name.hasSuffix("데이트") ? name : "\(name) 데이트"
    }
    /// 정한 순서대로 시각을 적는다. 이름에 시각이 있으면 그때까지 기다리고, 나머지는 10분 단위로 올린다
    public static func build(_ xs: [Place], from start: Date, calendar cal: Calendar = .current) -> [Stop] {
        var now = start, last: Place?, out: [Stop] = []
        for x in xs {
            let way = last.flatMap { travel($0.point, x.point) }
            if let last { now = up(now.addingTimeInterval(Double(last.stay + (way?.minutes ?? 20)) * 60)) }
            if let t = fixed(x.name, start, cal), t > now { now = t }
            out.append(Stop(name: x.name, at: now, tip: x.tip, move: way?.minutes, walk: way?.walk)); last = x
        }
        return out
    }
    private static func up(_ d: Date) -> Date { Date(timeIntervalSince1970: (d.timeIntervalSince1970 / 600).rounded(.up) * 600) }

    /// AI 의 답을 장소에 옮긴다. 하나라도 빠지거나 겹치면 쓰지 않는다
    public static func order(_ xs: [Place], by legs: [Leg]) -> [Place]? {
        guard legs.map(\.i).sorted() == Array(xs.indices) else { return nil }
        return legs.map { l in
            var x = xs[l.i]; x.stay = min(max(l.stay, 20), 300)
            x.tip = l.tip.map { String($0.oneLine.trimmed.prefix(40)) }.flatMap(\.nonEmpty); return x
        }
    }
}
