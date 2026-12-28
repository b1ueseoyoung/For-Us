import Foundation

/// 겨울(12~2월), 봄(3~5월), 여름(6~8월), 가을(9~11월)
public enum Season: Int, CaseIterable, Sendable {
    case winter, spring, summer, autumn
    public var name: String { ["겨울", "봄", "여름", "가을"][rawValue] }
}

/// 계절 하나의 기간. to 는 다음 계절이 시작하는 때이고, 아직 끝나지 않았으면 지금이다
public struct Term: Equatable, Sendable, Identifiable {
    public var season: Season, year: Int, from: Date, to: Date
    public var id: String { "\(year) \(season.rawValue)" }

    /// 지금 계절에서 back 번 거슬러 올라간 계절
    public static func at(_ now: Date, back: Int = 0, calendar cal: Calendar = .current) -> Term {
        let c = cal.dateComponents([.year, .month], from: now)
        // 1월과 2월은 0월, 곧 지난해 12월에 시작한 겨울이다
        let first = cal.date(from: DateComponents(year: c.year!, month: c.month! - c.month! % 3, day: 1))!
        let from = cal.date(byAdding: .month, value: -3 * back, to: first)!, next = cal.date(byAdding: .month, value: 3, to: from)!
        return Term(season: Season(rawValue: cal.component(.month, from: from) % 12 / 3)!, year: cal.component(.year, from: from), from: from, to: min(next, now))
    }
    /// 오늘 하루만
    public static func today(_ now: Date, calendar cal: Calendar = .current) -> Term { var t = at(now, calendar: cal); t.from = cal.startOfDay(for: now); return t }
    /// 계절이 바뀌고 두 주 동안만 지난 계절의 리포트를 알린다
    public static func fresh(_ now: Date, calendar cal: Calendar = .current) -> Term? {
        now < cal.date(byAdding: .day, value: 14, to: at(now, calendar: cal).from)! ? at(now, back: 1, calendar: cal) : nil
    }
    /// 처음 이야기한 때까지의 지난 계절, 가까운 것부터. 아직 끝나지 않은 이번 계절은 뺀다
    public static func past(_ now: Date, since first: Date, calendar cal: Calendar = .current) -> [Term] {
        var out: [Term] = []
        while true {
            let t = at(now, back: out.count + 1, calendar: cal)
            if t.to <= first { return out }
            out.append(t)
        }
    }
}

/// 리포트가 읽는 말 한마디. 글이 없으면 사진이다
public struct Talk: Sendable {
    public var id: UUID, mine: Bool, at: Date, text: String?
    /// 두 사람이 붙인 반응
    public var emoji: [String]
    public init(id: UUID = UUID(), mine: Bool, at: Date, text: String? = nil, emoji: [String] = []) {
        self.id = id; self.mine = mine; self.at = at; self.text = text; self.emoji = emoji
    }
}

public struct Both<T> {
    public var mine: T, yours: T
    public init(_ mine: T, _ yours: T) { self.mine = mine; self.yours = yours }
    public subscript(_ isMine: Bool) -> T { get { isMine ? mine : yours } set { if isMine { mine = newValue } else { yours = newValue } } }
}
extension Both: Equatable where T: Equatable {}
extension Both: Sendable where T: Sendable {}
extension Both where T == Int { public var sum: Int { mine + yours } }

/// 한 계절의 대화에서 센 것. 모두 기기 안에서 세고, 나만 보는 메모는 넣지 않는다
public struct Recap: Sendable {
    public struct Topic: Equatable, Sendable { public var label: String, n: Int }
    public struct Day: Equatable, Sendable { public var at: Date, n: Both<Int> }
    public struct Walk: Equatable, Sendable {
        public var at: Date, label: String
        public init(at: Date, label: String) { self.at = at; self.label = label }
    }
    public struct Quote: Equatable, Sendable { public var text: String, mine: Bool, at: Date, length: Int, emoji: String? }
    public struct Persona: Equatable, Sendable { public var name: String, line: String, petals: Int }

    public private(set) var count = 0, by = Both(0, 0), topics: [Topic] = []
    /// 반응이 많은 사진부터
    public private(set) var photos: [UUID] = []
    /// 약속이 있었거나 사진을 남긴 날의 수와, 그 가운데 이름이 있는 날
    public private(set) var days = 0, walks: [Walk] = []
    public private(set) var hours = Array(repeating: Both(0, 0), count: 24), peakHour = 0
    public private(set) var latest: Date?
    /// 웃음소리를 모두 이은 것, 상대를 더 웃긴 사람(mine), 제일 많이 한 얘기에 나온 말
    public private(set) var giggle = "", words: [String] = []
    public private(set) var funny: Bool?
    /// 하루의 첫 말, 글자 수, 챙겨 준 말, 답장까지 걸린 분, 자정을 넘긴 밤
    public private(set) var opener = Both(0, 0), chars = Both(0, 0), care = Both(0, 0), warm: [String] = [], reply = Both<Int?>(nil, nil), nights = 0
    public private(set) var daily: [Day] = [], weeks: [Day] = []
    public private(set) var hot: Day?
    public private(set) var hello: Quote?, long: Quote?, loved: Quote?
    public private(set) var persona = Persona(name: "", line: "", petals: 3)

    public init(_ all: [Talk], plans: [Walk], term: Term, calendar cal: Calendar = .current) {
        let talks = all.filter { $0.at >= term.from && $0.at <= term.to }.sorted { $0.at < $1.at }
        let texts = talks.compactMap { t in t.text.map { (talk: t, text: $0.precomposedStringWithCanonicalMapping) } }
        func day(_ d: Date) -> Date { cal.startOfDay(for: d) }
        func quote(_ m: (talk: Talk, text: String)?) -> Quote? { m.map { Quote(text: Mask.apply($0.text).text, mine: $0.talk.mine, at: $0.talk.at, length: Self.letters($0.text), emoji: $0.talk.emoji.first) } }
        count = talks.count

        // 무슨 얘기를 했나
        var ranked: [(kind: Kind, n: Int)] = []
        for k in Self.kinds {
            let n = texts.filter { k.rx.test($0.text) }.count
            if n > 0 { ranked.insert((k, n), at: ranked.firstIndex { $0.n < n } ?? ranked.count) }
        }
        topics = ranked.prefix(5).map { Topic(label: $0.kind.label, n: $0.n) }
        if let top = ranked.first {
            for m in texts { for h in top.kind.rx.hits(m.text) {
                let w = Self.miss.test(h[0]!) ? "보고 싶다" : h[0]!
                if !Self.plain.test(w) && !words.contains(w) { words.append(w) }
            } }
        }

        // 어디서 무엇을 했나
        let shots = talks.filter { $0.text == nil }
        photos = shots.sorted { ($1.emoji.count, $1.at) < ($0.emoji.count, $0.at) }.map(\.id)
        var named: [Date: String] = [:]
        for p in plans where p.at >= term.from && p.at <= term.to && named[day(p.at)] == nil { named[day(p.at)] = p.label }
        for d in Set(shots.map { day($0.at) }) where named[d] == nil {
            named[d] = texts.lazy.filter { day($0.talk.at) == d }.compactMap { Remember.spot($0.text) }.first ?? ""
        }
        days = named.count
        walks = named.filter { !$0.value.isEmpty }.map { Walk(at: $0.key, label: $0.value) }.sorted { $0.at < $1.at }

        // 날마다, 때마다
        let span = max(cal.dateComponents([.day], from: day(term.from), to: day(term.to.addingTimeInterval(-1))).day!, 0) + 1
        daily = (0..<span).map { Day(at: cal.date(byAdding: .day, value: $0, to: day(term.from))!, n: Both(0, 0)) }
        var said = Both<Talk?>(nil, nil), laughed = Both(0, 0), gaps = Both<[Double]>([], []), dawn = Set<Date>()
        var last: Talk?
        func late(_ d: Date) -> Int { let c = cal.dateComponents([.hour, .minute], from: d); return (c.hour! + 19) % 24 * 60 + c.minute! } // 새벽 5시부터 센 분
        for t in talks {
            let h = cal.component(.hour, from: t.at), text = t.text?.precomposedStringWithCanonicalMapping ?? ""
            by[t.mine] += 1; hours[h][t.mine] += 1
            if let i = cal.dateComponents([.day], from: day(term.from), to: day(t.at)).day, daily.indices.contains(i) { daily[i].n[t.mine] += 1 }
            if last.map({ day($0.at.addingTimeInterval(-5 * 3600)) != day(t.at.addingTimeInterval(-5 * 3600)) }) ?? true { opener[t.mine] += 1 } // 하루는 새벽 5시에 바뀐다
            if let last, last.mine != t.mine, t.at.timeIntervalSince(last.at) < 6 * 3600 { gaps[t.mine].append(t.at.timeIntervalSince(last.at)) }
            chars[t.mine] += Self.letters(text)
            let kind = Self.caring.hits(text).map { $0[0]! }
            if !kind.isEmpty { care[t.mine] += 1; for k in kind where !warm.contains(k) { warm.append(k) } }
            if h < 5 { dawn.insert(day(t.at)) }
            if h >= 22 || h < 5, latest.map({ late(t.at) > late($0) }) ?? true { latest = t.at }
            let ha = Self.laugh.hits(text).map { $0[0]! }.joined()
            if !ha.isEmpty { giggle += ha; if said[!t.mine] != nil { laughed[!t.mine] += 1 } } // 직전에 상대가 한 말이 웃긴 말이다
            said[t.mine] = t; last = t
        }
        nights = dawn.count
        funny = laughed.mine == laughed.yours ? nil : laughed.mine > laughed.yours
        peakHour = hours.indices.max { (hours[$0].sum, $1) < (hours[$1].sum, $0) }!
        hot = daily.enumerated().max { ($0.element.n.sum, $1.offset) < ($1.element.n.sum, $0.offset) }?.element
        weeks = stride(from: 0, to: daily.count, by: 7).map { i in daily[i..<min(i + 7, daily.count)].reduce(into: Day(at: daily[i].at, n: Both(0, 0))) { $0.n.mine += $1.n.mine; $0.n.yours += $1.n.yours } }
        func middle(_ xs: [Double]) -> Int? { xs.count < 3 ? nil : max(1, Int((xs.sorted()[xs.count / 2] / 60).rounded())) } // 답장이 세 번은 넘어야 센다
        reply = Both(middle(gaps.mine), middle(gaps.yours))

        hello = quote(texts.first)
        long = quote(texts.max { ($0.text.count, $1.talk.at) < ($1.text.count, $0.talk.at) })
        loved = quote(texts.filter { !$0.talk.emoji.isEmpty }.max { ($0.talk.emoji.count, $0.talk.at) < ($1.talk.emoji.count, $1.talk.at) })

        // 둘의 별명: 계절마다 그 계절에 센 것으로 짓고, 맞는 것이 없으면 제일 많이 한 얘기로 정한다
        let giggling = texts.filter { Self.giggles.test($0.text) }.count
        if giggling > 0 && giggling * 5 >= texts.count * 2 { persona = Persona(name: "웃음 버튼 한 쌍", line: "말끝마다 ㅋ가 붙는 사이", petals: 16)
        } else if let top = ranked.first {
            let evening = texts.filter { top.kind.rx.test($0.text) && (cal.component(.hour, from: $0.talk.at) + 5) % 24 < 10 }.count // 저녁 7시부터 새벽 5시
            persona = top.kind.label == Self.food && evening * 2 > top.n ? Persona(name: "야식 원정대", line: "밤이 되면 입맛이 통하는 사이", petals: 8) : top.kind.persona
        } else { persona = Persona(name: "조용한 단짝", line: "말은 적어도 매일 찾는 사이", petals: 3) }
        if let (name, line) = nickname(term.season) { persona.name = name; persona.line = line }
    }

    private func nickname(_ season: Season) -> (String, String)? {
        let top = topics.first?.label
        switch season {
        case .spring:
            if walks.count > 2 { return ("봄볕 산책단", "날이 풀리면 신발부터 신는 사이") }
            if max(opener.mine, opener.yours) > 9 { return ("아침 인사 당번", "눈뜨면 서로부터 찾는 사이") }
        case .summer:
            if nights > 9 { return ("열대야 수다파", "자정이 지나야 진짜 얘기가 나오는 사이") }
            if let a = reply.mine, let b = reply.yours, max(a, b) < 4 { return ("번개 답장 듀오", "읽자마자 답이 오는 사이") }
            if giggle.count > 99 { return ("웃음 버튼 한 쌍", "말끝마다 ㅋ가 붙는 사이") }
        case .autumn:
            if top == Self.food { return ("천고마비 클럽", "하늘은 높고 우리는 배부른 사이") }
            if let long, long.length > 79 { return ("가을 편지 동호회", "할 말이 있으면 길게 쓰는 사이") }
        case .winter:
            if care.sum > 9 { return ("인간 핫팩 한 쌍", "서로를 챙기느라 바쁜 사이") }
            if top == "보고 싶다는 말" { return ("자석 한 쌍", "떨어져 있으면 티가 나는 사이") }
        }
        return nil
    }
    /// 제일 많이 이야기한 때. "밤 10시"
    public var peak: String? {
        let h = peakHour, part = h < 5 ? "새벽" : h < 9 ? "아침" : h < 12 ? "오전" : h < 17 ? "낮" : h < 21 ? "저녁" : "밤"
        return count == 0 ? nil : "\(part) \(h % 12 == 0 ? 12 : h % 12)시"
    }
    private static func letters(_ s: String) -> Int { s.filter { !$0.isWhitespace }.count }

    private struct Kind: Sendable { var label: String, rx: Rx, persona: Persona }
    private static func kind(_ label: String, _ rx: String, _ name: String, _ line: String, _ petals: Int) -> Kind { Kind(label: label, rx: Rx(rx), persona: Persona(name: name, line: line, petals: petals)) }
    private static let food = "먹는 얘기"
    // 리포트는 남에게 보일 수 있으므로 건강 얘기처럼 민감한 주제는 일부러 넣지 않았다
    private static let kinds = [
        kind(food, "밥|먹|맛집|배고|배불|커피|카페|우동|라면|치킨|피자|고기|김밥|떡볶이|초밥|짜장면|짬뽕|마라탕|파스타|붕어빵|디저트|점심은|저녁은|국물|안주|맥주", "맛집 탐사대", "다음에 뭐 먹을지가 제일 중요한 사이", 8),
        kind("만날 약속", #"만나|만날|볼까|보자|갈까|가자|데이트|출발|도착|\d시에"#, "번개 모임 회장단", "볼까? 하면 벌써 신발 신는 사이", 6),
        kind("일 얘기", "회의|회사|출근|퇴근|야근|팀장|업무|과제|시험|학교|수업", "퇴근 응원단", "서로의 퇴근을 제일 기다리는 사이", 5),
        kind("보고 싶다는 말", #"(?<![가-힣])보고\s?싶|사랑해|좋아해|안아 ?[줘주]"#, "자석 한 쌍", "떨어져 있으면 티가 나는 사이", 2),
        kind("드라마·영화 얘기", "드라마|영화|넷플릭스|시즌|유튜브", "정주행 메이트", "다음 화는 꼭 같이 보는 사이", 12),
        kind("여행 얘기", "여행|비행기|숙소|호텔|제주|바다|기차", "벌써 떠난 둘", "마음은 이미 공항에 있는 사이", 7),
        kind("잠 얘기", "잠이|잠들|졸려|졸리|낮잠|늦잠|일어났|푹 자|잘 자", "새벽 보초병", "잘 자라고 하고 30분 더 얘기하는 사이", 9),
        kind("게임 얘기", "게임|한 판|롤 ", "한 판만 더 클럽", "마지막 판이 늘 마지막이 아닌 사이", 4),
        kind("운동 얘기", "운동|헬스|러닝|산책|필라테스", "운동 메이트", "한다면 어쨌든 하는 사이", 10),
        kind("쇼핑 얘기", "쇼핑|택배|샀어|살까|세일", "장바구니 공동체", "살까 말까를 같이 고민하는 사이", 5),
        kind("음악 얘기", "노래|음악|콘서트|플레이리스트", "이어폰 한 쪽씩", "노래 한 곡이면 하루가 통하는 사이", 14),
    ]
    private static let plain = Rx(#"^(?:먹|밥|배고|배불|만나|만날|볼까|보자|갈까|가자|출발|도착|점심은|저녁은|\d시에|잠이|잠들|일어났|푹 자|잘 자|샀어|살까|한 판|롤 )$"#)
    private static let miss = Rx(#"^보고\s?싶$"#), laugh = Rx("[ㅋㅎ]{2,}"), giggles = Rx("ㅋㅋ|ㅎㅎ")
    private static let caring = Rx("따뜻하게 입고|감기 조심(?:해)?|조심히(?: 와| 가| 들어가)?|푹 자|푹 쉬어|잘 자|밥 챙겨(?: 먹어)?|챙겨 먹(?:어|고|자)|약 먹(?:어|고|자|었어)|아프지 마|고생했어|수고했어|천천히 와|도착하면 연락해|우산 챙겨|핫팩|목도리|장갑|무리하지 마|데리러 (?:갈게|갈까|와)|걱정 마")
}
