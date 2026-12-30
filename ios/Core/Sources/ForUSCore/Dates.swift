import Foundation

public struct When: Codable, Equatable, Sendable {
    public var at: Date
    public var hasTime: Bool
    public init(at: Date, hasTime: Bool) { self.at = at; self.hasTime = hasTime }
}

/// 말에서 날짜를 읽고, 사귄 날을 센다.
public enum Dates {
    private static let iso = Rx(#"(\d{4})[-.](\d{1,2})[-.](\d{1,2})"#)
    private static let monthDay = Rx(#"(\d{1,2})월\s?(\d{1,2})일"#)
    private static let weekday = Rx(#"(이번\s?주|다음\s?주)?\s?([일월화수목금토])요일"#)
    private static let time = Rx(#"(오전|오후|아침|점심|저녁|밤)?\s?(\d{1,2})시(?!간)\s?(?:(\d{1,2})분|(반))?"#)

    public static func read(_ text: String, from base: Date, calendar cal: Calendar = .current) -> When? {
        let today = cal.startOfDay(for: base)
        func plus(_ n: Int, _ d: Date? = nil) -> Date { cal.date(byAdding: .day, value: n, to: d ?? today)! }
        func make(_ y: Int, _ m: Int, _ d: Int) -> Date? {
            guard (1...12).contains(m), (1...31).contains(d) else { return nil }
            return cal.date(from: DateComponents(year: y, month: m, day: d))
        }
        var day: Date?
        if let h = iso.first(text), let d = make(h.int(1)!, h.int(2)!, h.int(3)!) {
            day = d
        } else if let h = monthDay.first(text), let d = make(cal.component(.year, from: base), h.int(1)!, h.int(2)!) {
            day = d < today ? make(cal.component(.year, from: base) + 1, h.int(1)!, h.int(2)!) : d
        } else if text.contains("모레") { day = plus(2)
        } else if text.contains("내일") { day = plus(1)
        } else if text.contains("오늘") { day = today
        } else if let h = weekday.first(text) {
            let target = Array("일월화수목금토").firstIndex(of: Character(h[2]!))!
            let now = cal.component(.weekday, from: today) - 1
            if let week = h[1] { // 한 주는 월요일에 시작한다
                day = plus(-((now + 6) % 7) + (target + 6) % 7 + (week.hasPrefix("다음") ? 7 : 0))
            } else {
                day = plus((target - now + 7) % 7)
            }
        }
        if var (hour, minute) = clock(text) {
            var d = day ?? today
            if hour == 24 { d = plus(1, d); hour = 0 }
            return When(at: cal.date(bySettingHour: hour, minute: minute, second: 0, of: d) ?? d, hasTime: true)
        }
        return day.map { When(at: $0, hasTime: false) }
    }

    /// 말에 적힌 시각. 오전, 오후가 없으면 1~7시는 오후로 본다
    static func clock(_ text: String) -> (hour: Int, minute: Int)? {
        guard let t = time.first(text), let hour = t.int(2), hour <= 24 else { return nil }
        let pm = t[1].map { "오후점심저녁밤".contains($0) } ?? (1...7).contains(hour)
        return (hour < 12 && pm ? hour + 12 : hour, t[4] != nil ? 30 : min(t.int(3) ?? 0, 59))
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
