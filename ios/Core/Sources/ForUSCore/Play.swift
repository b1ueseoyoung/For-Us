import Foundation

/// 둘이 같이 정하는 것. 결과는 시작한 휴대폰이 정해서 보내고, 두 휴대폰이 같은 결과를 같은 움직임으로 보여 준다
public struct Play: Codable, Equatable, Sendable {
    public enum Way: String, CaseIterable, Sendable, Identifiable { case wheel, ladder, course; public var id: Self { self } }
    /// 문자열로 둔다. 새 버전이 보낸 모르는 놀이는 함께 온 글만 보여 준다
    public var kind: String
    /// 룰렛은 고를 것, 사다리는 맨 아래에 왼쪽부터 놓인 것, 코스는 가는 순서대로 장소 이름
    public var items: [String]
    /// 룰렛이 멈추는 자리. 0 이상 1 미만
    public var turn: Double?
    /// 사다리의 가로줄, 위에서부터. 값은 그 줄이 시작하는 왼쪽 세로줄의 번호
    public var rungs: [Int]?
    /// 사다리의 세로줄마다 누가 출발하는지. true 면 시작한 사람
    public var owners: [Bool]?
    public var stops: [Course.Stop]?

    public static let pass = "통과", longest = 14
    public static func most(_ way: Way) -> Int { way == .wheel ? 8 : way == .ladder ? 5 : Course.most }
    public var way: Way? { Way(rawValue: kind) }

    /// 놀이를 모르는 버전과 알림, 위젯에 보이는 글. 결과는 열어 봐야 안다
    public var say: String { way == .ladder ? "사다리를 탔어요" : way == .course ? "데이트 코스를 짰어요" : "룰렛을 돌렸어요" }

    // MARK: 만들기

    /// 적은 글을 하나씩 나눈다. 쉼표로 이어 적어도 된다
    public static func items(_ typed: String, longest: Int = Play.longest) -> [String] {
        typed.precomposedStringWithCanonicalMapping.split { $0 == "," || $0 == "、" || $0.isNewline }.map { String(String($0).trimmed.prefix(longest)).trimmed }.filter { !$0.isEmpty }
    }
    public static func wheel(_ items: [String], using r: inout some RandomNumberGenerator) -> Play {
        // 금 위에 멈추면 어느 쪽인지 헷갈려서 칸의 가운데쯤에서 멈춘다
        let turn = (Double(Int.random(in: 0..<items.count, using: &r)) + Double.random(in: 0.2...0.8, using: &r)) / Double(items.count)
        return Play(kind: Way.wheel.rawValue, items: items, turn: turn)
    }
    public static func wheel(_ items: [String]) -> Play { var r = SystemRandomNumberGenerator(); return wheel(items, using: &r) }

    /// 할 일을 번갈아 나눈다. 하나뿐이면 한 사람은 통과다. 아래에 놓는 순서를 고르게 섞으므로 가로줄이 어떻게 놓여도 공평하다
    public static func ladder(_ chores: [String], using r: inout some RandomNumberGenerator) -> Play {
        let items = (chores.count == 1 ? chores + [pass] : chores).shuffled(using: &r), n = items.count, first = Bool.random(using: &r)
        var rungs: [Int] = []
        if n == 2 { rungs = Array(repeating: 0, count: .random(in: 3...6, using: &r)) } else {
            repeat {
                rungs = []
                for _ in 0..<(n - 1) * 2 + 1 { rungs.append((0..<n - 1).filter { $0 != rungs.last }.randomElement(using: &r)!) }
            } while Set(rungs).count < n - 1
        }
        return Play(kind: Way.ladder.rawValue, items: items, rungs: rungs, owners: (0..<n).map { ($0 % 2 == 0) == first })
    }
    public static func ladder(_ chores: [String]) -> Play { var r = SystemRandomNumberGenerator(); return ladder(chores, using: &r) }

    public static func course(_ stops: [Course.Stop]) -> Play { Play(kind: Way.course.rawValue, items: stops.map(\.name), stops: stops) }

    /// 같은 것으로 한 번 더
    public var again: Play? {
        switch way {
        case .wheel: Play.wheel(items)
        case .ladder: Play.ladder(items.filter { $0 != Play.pass })
        case .course, nil: nil
        }
    }

    // MARK: 읽기

    /// 그릴 수 있는 것인지. 상대가 보낸 값은 믿지 않고 확인한다
    public var fine: Bool {
        guard (2...12).contains(items.count), items.allSatisfy({ !$0.isEmpty && $0.count <= 40 }) else { return false }
        switch way {
        case .wheel: return turn.map { $0 >= 0 && $0 < 1 } ?? false
        case .ladder: return owners?.count == items.count && (rungs.map { $0.count <= 60 && $0.allSatisfy { $0 >= 0 && $0 < items.count - 1 } } ?? false)
        case .course: return stops?.map(\.name) == items && items.count <= Course.most && Set(items).count == items.count && stops!.allSatisfy { ($0.tip?.count ?? 0) <= 60 && (0...1440).contains($0.move ?? 0) }
        case nil: return false
        }
    }
    public var pick: Int { min(Int((turn ?? 0) * Double(items.count)), items.count - 1) }
    /// 그 세로줄에서 출발해 가로줄을 만날 때마다 옮겨 간 자리. 첫 값은 출발한 줄, 마지막 값은 도착한 줄
    public func path(_ lane: Int) -> [Int] {
        (rungs ?? []).reduce(into: [lane]) { p, g in let k = p.last!; p.append(k == g ? k + 1 : k == g + 1 ? k - 1 : k) }
    }
    /// 사다리로 정해진 것. starter 면 시작한 사람의 것, 왼쪽부터
    public func share(starter: Bool) -> [String] { (owners ?? []).indices.filter { owners![$0] == starter }.map { path($0).last! }.sorted().map { items[$0] } }

    // MARK: 권하기

    private static let hungry = Rx(#"(?:뭐|뭘|무엇을?)\s?(?:먹지|먹을까|먹을래|먹을지|먹자|시킬까|시키지|시켜\s?먹)|(?:메뉴|점심|저녁|야식)\s?(?:뭐\s?하지|뭘로|뭐로|골라|추천|정하)"#)
    private static let chore = Rx(#"누가\s?(?:할래|할까|하지|할\s?거|낼래|낼까|내지|살래|살까|사지|치울|갈래|가지|운전)|(?:설거지|빨래|청소|분리수거|장보기|밥값|커피값|운전)(?:는|은)?\s?누가"#)
    private static let outing = Rx(#"어디(?:로|를)?\s?(?:갈까|가지|갈래|갈지|가\s?볼까)|데이트\s?(?:뭐|어디|코스)|뭐\s?하고\s?놀"#)
    /// 정하지 못해 묻는 말이면 어울리는 놀이
    public static func asks(_ raw: String) -> Way? {
        let text = raw.precomposedStringWithCanonicalMapping
        return hungry.test(text) ? .wheel : chore.test(text) ? .ladder : outing.test(text) ? .course : nil
    }
    /// 고른 것 가운데 못 먹는 거로 적어 둔 것이 든 것
    public static func clash(_ items: [String], avoid notes: [String]) -> [String] {
        let foods = notes.map { String($0.prefix { $0 != "(" }).trimmed }.filter { !$0.isEmpty }
        return items.filter { x in foods.contains { f in f.count > 1 ? x.contains(f) : x.hasPrefix(f) || x.hasSuffix(f) } }
    }
}
