import Foundation

public struct When: Codable, Equatable, Sendable {
    public var at: Date
    public var hasTime: Bool
    public init(at: Date, hasTime: Bool) { self.at = at; self.hasTime = hasTime }
}

/// 말에서 날짜를 읽고, 사귄 날을 센다.
public enum Dates {
    static let part = "(?:오전|오후|새벽|아침|점심|저녁|밤)"
    static let not = Rx(#"\S{1,12}\s?말고\s*"#) // "5시 말고 6시"의 앞쪽은 없는 셈 친다
    private static let full = Rx(#"(\d{4})[-.](\d{1,2})[-.](\d{1,2})"#)
    private static let monthDay = Rx(#"(\d{1,2})월\s?(\d{1,2})일"#)
    private static let slash = Rx(#"(?<![\d/.])(\d{1,2})/(\d{1,2})(?=\s|$|에|날|\()"#)
    private static let dot = Rx(#"^(\d{1,2})\.(\d{1,2})(?=\s|에|\()"#)
    private static let inMonth = Rx(#"(?:(이번|다음|담)\s?달\s?)(\d{1,2})일|(?<![\d월~-])(\d{1,2})일(?=에(?!\s?(?:한|\d))|날|부터|까지|\s?(?:오전|오후|새벽|아침|점심|저녁|밤)|\s?\d{1,2}시(?!간)|\s[^\n]*(?:예약|예매|약속))"#)
    private static let weekday = Rx(#"(이번\s?주|다다음\s?주|다음\s?주|담\s?주)?\s?([일월화수목금토])(?:요일|욜)"#)
    private static let weekend = Rx(#"(이번|다다음|다음|담)\s?(?:주\s)?주말|주말에"#)
    private static let tomorrow = Rx(#"내일|(?<![가-힣])낼(?=\s|\d|$|은|도)"#)
    private static let feasts: [(Rx, Int, Int)] = [
        (Rx(#"크리스마스\s?이브"#), 12, 24),
        (Rx(#"크리스마스|성탄절"#), 12, 25),
        (Rx(#"발렌타인|밸런타인"#), 2, 14),
        (Rx(#"화이트\s?데이"#), 3, 14),
        (Rx(#"빼빼로\s?데이"#), 11, 11),
        (Rx(#"할로윈|핼러윈"#), 10, 31),
        (Rx(#"어린이날"#), 5, 5),
        (Rx(#"새해\s?첫날|신정"#), 1, 1),
    ]
    // 음력 명절은 해마다 날이 달라 적어 둔다
    private static let lunar: [(Rx, String)] = [
        (Rx(#"설날|구정|설\s?연휴"#), "2026-02-17 2027-02-07 2028-01-27 2029-02-13 2030-02-03 2031-01-23 2032-02-11 2033-01-31 2034-02-19 2035-02-08"),
        (Rx("추석|한가위"), "2026-09-25 2027-09-15 2028-10-03 2029-09-22 2030-09-12 2031-10-01 2032-09-19 2033-09-08 2034-09-27 2035-09-16"),
    ]
    private static let time = Rx(#"(?:(오전|오후|새벽|아침|점심|저녁|밤)\s?)?(?:(\d{1,2})시(?!간)|(?<![가-힣])(한|두|세|네|다섯|여섯|일곱|여덟|아홉|열한|열두|열)\s?시(?![간도])|(\d{1,2}):(\d{2})(?!\d))\s?(?:(\d{1,2})분|(반)(?=에|쯤|까|부|이|인|\s|$|[.,!?~]))?"#)
    private static let night = Rx(#"영화|공연|콘서트|뮤지컬|연극|야구|술|한잔|맥주|소주|치맥|회식|퇴근"#) // 8시부터 11시까지는 이런 말이 있으면 밤으로 읽는다
    private static let hours = ["한", "두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉", "열", "열한", "열두"]

    public static func read(_ text: String, from base: Date, calendar cal: Calendar = .current) -> When? {
        let day = Self.day(text, from: base, calendar: cal)
        guard let (hour, minute) = clock(text) else { return day.map { When(at: $0, hasTime: false) } }
        let d = cal.date(byAdding: .day, value: hour / 24, to: day ?? cal.startOfDay(for: base))!
        return When(at: cal.date(bySettingHour: hour % 24, minute: minute, second: 0, of: d) ?? d, hasTime: true)
    }

    /// 말에 적힌 날. 해가 없으면 앞으로 올 가장 가까운 날이다
    static func day(_ raw: String, from base: Date, calendar cal: Calendar = .current) -> Date? {
        let text = not.replace(raw.tidy, ""), today = cal.startOfDay(for: base), year = cal.component(.year, from: base)
        func plus(_ n: Int, _ d: Date? = nil) -> Date { cal.date(byAdding: .day, value: n, to: d ?? today)! }
        func make(_ y: Int, _ m: Int, _ d: Int) -> Date? {
            guard (1...12).contains(m), (1...31).contains(d) else { return nil }
            return cal.date(from: DateComponents(year: y, month: m, day: d))
        }
        func next(_ m: Int, _ d: Int) -> Date? { make(year, m, d).flatMap { $0 < today ? make(year + 1, m, d) : $0 } }
        if let h = full.first(text), let d = make(h.int(1)!, h.int(2)!, h.int(3)!) { return d }
        for rx in [monthDay, slash, dot] { if let h = rx.first(text), let d = next(h.int(1)!, h.int(2)!) { return d } }
        if let h = inMonth.first(text), let d = h.int(2) ?? h.int(3), (1...31).contains(d) {
            let first = cal.date(from: cal.dateComponents([.year, .month], from: today))!
            for k in (h[1] != nil && h[1] != "이번" ? 1 : 0)...3 { // 그 날이 없는 달은 건너뛴다
                let month = cal.date(byAdding: .month, value: k, to: first)!
                guard cal.range(of: .day, in: .month, for: month)!.contains(d) else { continue }
                let day = plus(d - 1, month); if day >= today || h[1] != nil { return day }
            }
        }
        if text.contains("글피") { return plus(3) }
        if text.contains("모레") { return plus(2) }
        if tomorrow.test(text) { return plus(1) }
        if text.contains("오늘") { return today }
        let now = cal.component(.weekday, from: today) - 1, monday = plus(-((now + 6) % 7)) // 한 주는 월요일에 시작한다
        func week(_ w: String) -> Int { w.hasPrefix("다다음") ? 14 : w.hasPrefix("다") || w.hasPrefix("담") ? 7 : 0 }
        if let h = weekday.first(text) {
            let target = Array("일월화수목금토").firstIndex(of: Character(h[2]!))!
            return h[1].map { plus((target + 6) % 7 + week($0), monday) } ?? plus((target - now + 7) % 7)
        }
        if let h = weekend.first(text) { return max(plus(5 + (h[1].map(week) ?? 0), monday), today) }
        if let f = feasts.first(where: { $0.0.test(text) }) { return next(f.1, f.2) }
        return lunar.first { $0.0.test(text) }?.1.split(separator: " ").compactMap { s -> Date? in
            let p = s.split(separator: "-").compactMap { Int($0) }; return make(p[0], p[1], p[2])
        }.first { $0 >= today }
    }

    /// 말에 적힌 시각. 오전, 오후가 없으면 1~7시는 오후로 본다. 밤 12시부터는 다음 날이라 24가 넘는다
    static func clock(_ raw: String) -> (hour: Int, minute: Int)? {
        let text = not.replace(raw.tidy, "")
        guard let t = time.first(text) else { return nil }
        let h = t.int(2) ?? t[3].flatMap { hours.firstIndex(of: $0) }.map { $0 + 1 } ?? t.int(4)!
        guard h <= 24 else { return nil }
        let hour = switch t[1] {
        case "새벽", "오전": h % 12 + (h > 12 ? 12 : 0)
        case "밤": h == 12 ? 24 : h < 5 ? h + 24 : h < 12 ? h + 12 : h
        case "아침": h
        case nil: (1...7).contains(h) || ((8...11).contains(h) && night.test(text)) ? h + 12 : h
        default: h < 12 ? h + 12 : h
        }
        return (hour, t[7] != nil ? 30 : min(t.int(6) ?? t.int(5) ?? 0, 59))
    }

    /// 사귄 날이 1일
    public static func count(from start: Date, to day: Date, calendar cal: Calendar = .current) -> Int {
        cal.dateComponents([.day], from: cal.startOfDay(for: start), to: cal.startOfDay(for: day)).day! + 1
    }

    /// 만 18세가 되는 날. AI 는 이날부터 쓸 수 있다. 2월 29일에 태어났으면 평년에는 3월 1일이다
    public static func grown(_ born: Date, calendar cal: Calendar = .current) -> Date {
        let first = cal.startOfDay(for: born), day = cal.date(byAdding: .year, value: 18, to: first)!
        return cal.component(.day, from: day) == cal.component(.day, from: first) ? day : cal.date(byAdding: .day, value: 1, to: day)!
    }
    public struct Birthday: Equatable, Sendable {
        public var label: String, date: Date
        public init(label: String, date: Date) { self.label = label; self.date = date }
    }
    public struct Milestone: Equatable, Sendable { public var label: String, at: Date, left: Int }

    /// 다가오는 기념일: 100일 단위, 주년, 생일을 가까운 순서로
    public static func milestones(start: Date, now: Date, births: [Birthday] = [], calendar cal: Calendar = .current) -> [Milestone] {
        let today = cal.startOfDay(for: now), first = cal.startOfDay(for: start)
        let hundred = (max(count(from: start, to: now, calendar: cal), 1) + 99) / 100 * 100
        var out: [(String, Date)] = [("\(hundred)일", cal.date(byAdding: .day, value: hundred - 1, to: first)!)]
        func yearly(_ d: Date, atLeast: Int) -> (years: Int, at: Date) {
            var years = max(atLeast, cal.component(.year, from: today) - cal.component(.year, from: d))
            var at = cal.date(byAdding: .year, value: years, to: cal.startOfDay(for: d))!
            if at < today { years += 1; at = cal.date(byAdding: .year, value: years, to: cal.startOfDay(for: d))! }
            return (years, at)
        }
        let year = yearly(first, atLeast: 1)
        out.append(("\(year.years)주년", year.at))
        for b in births { out.append((b.label, yearly(b.date, atLeast: 0).at)) }
        return out.map { Milestone(label: $0.0, at: $0.1, left: cal.dateComponents([.day], from: today, to: $0.1).day!) }
            .sorted { $0.at < $1.at }
    }

    public struct Day: Equatable, Sendable, Identifiable {
        public var date: Date, number: Int, together: Int, marks: [String]
        public var id: Date { date }
    }

    /// 달력 한 달. blanks 는 1일 앞의 빈칸 수(일요일 시작)
    public static func month(of any: Date, start: Date?, births: [Birthday] = [], calendar cal: Calendar = .current) -> (blanks: Int, days: [Day]) {
        let first = cal.date(from: cal.dateComponents([.year, .month], from: any))!
        func same(_ a: Date, _ b: Date) -> Bool { cal.dateComponents([.month, .day], from: a) == cal.dateComponents([.month, .day], from: b) }
        let days = cal.range(of: .day, in: .month, for: first)!.map { i -> Day in
            let d = cal.date(byAdding: .day, value: i - 1, to: first)!
            var marks: [String] = [], n = 0
            if let start {
                n = count(from: start, to: d, calendar: cal)
                let years = cal.component(.year, from: d) - cal.component(.year, from: start)
                if n == 1 { marks.append("사귄 날") }
                if n > 0 && n % 100 == 0 { marks.append("\(n)일") }
                if years > 0 && same(d, start) { marks.append("\(years)주년") }
            }
            marks += births.filter { same(d, $0.date) }.map(\.label)
            return Day(date: d, number: i, together: n, marks: marks)
        }
        return (cal.component(.weekday, from: first) - 1, days)
    }
}
