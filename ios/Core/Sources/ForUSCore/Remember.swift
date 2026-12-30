import Foundation

/// 말 한마디에서 기억할 것을 찾는다. 모두 기기 안의 규칙이고, 밖으로 보내는 것은 없다.
public enum Remember {
    public enum Kind: String, Codable, Sendable { case taste, wish, plan }

    private static let allergy = Rx("알레르기|알러지")
    private static let taste = Rx(#"알레르기|알러지|좋아하|좋아해|좋더라|싫어|[못안]\s?먹(?!었|을래|고 )|최애|취향"#)
    private static let wish = Rx(#"고\s?싶|가\s?보자|가볼|먹어\s?보자|맛집|예쁘더라|갖고파"#)
    private static let miss = Rx(#"^(?:(?:나도|나|너|네가|자기|너무|진짜|벌써|많이|또)[\s.,!~]+)*(?:보고|집에?\s?가고)\s?싶"#)
    private static let pointing = Rx("여기|거기|저기|[이저그](?:거|건)")
    private static let vagueToday = Rx(#"오늘(?![\s\S]*\d시)"#)

    // 무엇인지 없는 말("싫어", "좋아해")은 적을 것이 없으니 제안하지 않는다. "여기"처럼 앞의 사진이나 링크를 가리키는 말은 둔다
    private static func bare(_ text: String) -> Bool {
        let n = note(text)
        return n.list != Note.other && n.title == text && !pointing.test(text)
    }
    public static func detect(_ raw: String, at base: Date, calendar: Calendar = .current) -> Kind? {
        let text = raw.precomposedStringWithCanonicalMapping
        if text.isEmpty { return nil }
        if allergy.test(text) { return .taste }
        if wish.test(text) && !miss.test(text) && !bare(text) { return .wish }
        if Dates.read(text, from: base, calendar: calendar) != nil && !vagueToday.test(text) { return .plan }
        if taste.test(text) && !bare(text) { return .taste }
        return nil
    }

    public struct Note: Equatable, Sendable {
        public static let other = "기억할 것"
        public var list: String, title: String
        /// 말한 사람 자신의 얘기인지, 상대("너", "자기")의 얘기인지
        public var aboutListener: Bool
    }
    /// 메모장의 제목이 놓이는 순서
    public static let lists = ["좋아하는 거", "싫어하는 거", "못 먹는 거", "먹고 싶은 거", "가고 싶은 곳", "갖고 싶은 거", Note.other]

    // 앞에 있는 규칙이 먼저 걸린다.
    private static let heads: [(String, Rx)] = [
        ("못 먹는 거", Rx(#"\s*(?:진짜|아예|잘|절대)?\s*(?:알레르기|알러지|[못안]\s?먹(?!었|을래|고 ))"#)),
        ("싫어하는 거", Rx(#"\s*(?:진짜|너무|제일|완전)?\s*(?:싫어|별로야)"#)),
        ("먹고 싶은 거", Rx(#"\s*(?:꼭|진짜|너무|한번)?\s*먹(?:고\s?싶|어\s?보)"#)),
        ("가고 싶은 곳", Rx(#"\s*(?:꼭|진짜|너무|한번|같이)?\s*(?:놀러\s*)?(?:가\s?보|가고\s?싶|가볼|가\s?보자)"#)),
        ("갖고 싶은 거", Rx(#"\s*(?:진짜|너무|완전)?\s*(?:갖고|사고\s?싶|예쁘더라)"#)),
        ("좋아하는 거", Rx(#"\s*(?:진짜|너무|제일|완전|정말)?\s*(?:좋아하|좋아해|좋더라)"#)),
    ]
    private static let toYou = Rx(#"^(?:너|넌|네가|자기)(?=[는도]?\s)"#)
    private static let stop = Rx(#"[.!?~\n]\s*"#)
    private static let lead = Rx(#"^(?:(?:나는|나도|난|나|저는|저|너는|너도|넌|너|자기는|자기|우리|사실|근데|다음엔|다음에는|다음에|나중에|언젠가|언제|꼭|진짜|같이)\s+)+"#)
    private static let only = Rx("^(?:여기|거기|저기|이거|저거|그거|이건|그건|내|네)$")
    private static let toPlace = Rx(#"(?<=\S)에$"#)

    static func batchim(_ c: Character?) -> Bool {
        guard let v = c?.unicodeScalars.first?.value, (0xAC00...0xD7A3).contains(v) else { return false }
        return (v - 0xAC00) % 28 > 0
    }

    /// "나 복숭아 알레르기 있잖아" → 못 먹는 거 / 복숭아 (알레르기)
    public static func note(_ raw: String) -> Note {
        let text = raw.precomposedStringWithCanonicalMapping
        guard let (list, hit) = heads.lazy.compactMap({ list, rx in rx.first(text).map { (list, $0) } }).first else {
            return Note(list: Note.other, title: text, aboutListener: false)
        }
        let about = toYou.test(text)
        var t = hit.before
        if let cut = stop.hits(t).last { t = (t as NSString).substring(from: NSMaxRange(cut.result.range)) }
        t = lead.replace(t.trimmed, "").trimmed
        // 조사 은·을·는·를 은 앞 글자의 받침이 맞을 때만 뗀다("노을", "가을" 은 그대로)
        if t.count > 1, let last = t.last {
            let closed = batchim(t.dropLast().last)
            if ("은을".contains(last) && closed) || ("는를".contains(last) && !closed) { t.removeLast() }
        }
        if list == "가고 싶은 곳" { t = toPlace.replace(t, "") }
        if t.isEmpty || only.test(t) { return Note(list: list, title: text, aboutListener: about) }
        return Note(list: list, title: allergy.test(hit[0]!) ? "\(t) (알레르기)" : t, aboutListener: about)
    }

    private static let place = Rx(#"(성수|연남|한남|망원|을지로|여의도|서울숲|석촌호수|덕수궁|경복궁|강릉|부산|제주|속초|경주|여수|홍대|이태원|[가-힣]{1,5}역(?=\s|에|앞|$))"#)

    /// 말에 나온 곳 이름
    static func spot(_ text: String) -> String? { place.first(text)?[1] }

    public struct Item: Equatable, Sendable {
        public var kind: Kind
        /// 메모장의 제목. 약속이면 없다
        public var list: String?
        public var title: String
        public var aboutListener: Bool
        public var when: When?
        public var place: String?
        /// AI 가 지은 약속 이름
        public var label: String? = nil
    }
    public static func item(_ text: String, at base: Date, calendar: Calendar = .current) -> Item {
        let kind = detect(text, at: base, calendar: calendar) ?? .taste, spot = spot(text)
        if kind == .plan {
            return Item(kind: .plan, list: nil, title: short(text), aboutListener: false, when: Dates.read(text, from: base, calendar: calendar), place: spot)
        }
        let n = note(text)
        return Item(kind: kind, list: n.list, title: short(n.title), aboutListener: n.aboutListener, when: nil, place: spot)
    }

    /// AI 의 답을 넣을 것으로 바꾼다. 빠지거나 이상한 곳은 기기 안의 규칙으로 채운다
    public static func item(_ text: String, at base: Date, thought t: Thought, calendar cal: Calendar = .current) -> Item {
        var x = item(text, at: base, calendar: cal)
        let title = String(t.title.trimmed.prefix(60))
        guard !title.isEmpty else { return x }
        if t.kind == "plan" {
            let f = DateFormatter(); f.calendar = cal; f.timeZone = cal.timeZone; f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd"; let day = t.date.flatMap { f.date(from: $0) }
            f.dateFormat = "yyyy-MM-dd HH:mm"; let time = day == nil ? nil : t.time.flatMap { f.date(from: "\(t.date!) \($0)") }
            guard let when = (time ?? day).map({ When(at: $0, hasTime: time != nil) }) ?? Dates.read(text, from: base, calendar: cal) else { return x }
            return Item(kind: .plan, list: nil, title: short(text), aboutListener: false, when: when, place: t.place?.trimmed.nonEmpty ?? x.place, label: title)
        }
        x.kind = ["가고 싶은 곳", "갖고 싶은 거", "먹고 싶은 거"].contains(t.list) ? .wish : .taste
        x.list = lists.contains(t.list) ? t.list : Note.other
        x.title = title; x.aboutListener = t.about == "listener"; x.when = nil; x.place = t.place?.trimmed.nonEmpty
        return x
    }
    private static func short(_ long: String) -> String { let s = long.oneLine; return s.count > 60 ? s.prefix(59) + "…" : s }

    private static let masked = Rx(#"\[[^\]]+\]"#)
    private static let dayWord = Rx(#"(?:(?:이번|다음)\s?주\s?)?[일월화수목금토]요일(?:에|날)?|오늘|내일|모레|\d{4}[-.]\d{1,2}[-.]\d{1,2}|\d{1,2}월\s?\d{1,2}일(?:에)?"#)
    private static let timeWord = Rx(#"(?:오전|오후|아침|점심|저녁|밤)?\s?\d{1,2}시(?!간)\s?(?:\d{1,2}분|반)?(?:쯤)?(?:에)?"#)
    private static let digital = Rx(#"(?:오전|오후|아침|점심|저녁|밤)?\s?\d{1,2}:\d{2}"#)
    private static let ask = Rx(#"\s*(?:에서|으로|로|에)?\s*(?:(?:보|먹으|하|마시|놀)러)?\s*(?:갈까|가자|볼까|보자|봐|만날까|만나자|만나|어때|할까|하자|먹을까|먹자)?\s*[?!.~]*\s*$"#)
    private static let gaps = Rx(#"\s+"#)

    /// 시각을 뺀 이름: "영화 7시" → "영화". 시각뿐이면 그대로 둔다
    static func timeless(_ raw: String) -> String {
        let t = [digital, timeWord].reduce(raw.precomposedStringWithCanonicalMapping) { $1.replace($0, " ") }
        let s = gaps.replace(t, " ").trimmed
        return s.isEmpty ? raw : s
    }
    /// "내일 5시에 한강 야경 보러 갈까?" → "한강 야경"
    public static func brief(_ raw: String) -> String {
        var t = raw.precomposedStringWithCanonicalMapping
        for rx in [masked, dayWord, timeWord] { t = rx.replace(t, " ") }
        if let end = ask.first(t) { t = end.before }
        t = gaps.replace(t.trimmed, " ")
        return t.isEmpty ? "만난 날" : t
    }

    /// 받침에 맞춰 조사를 고른다: josa("지우", "과", "와") → "지우와"
    public static func josa(_ word: String, _ closed: String, _ open: String) -> String {
        word + (batchim(word.precomposedStringWithCanonicalMapping.last) ? closed : open)
    }
}
