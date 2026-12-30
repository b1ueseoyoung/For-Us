import Foundation

/// 말 한마디에서 기억할 것을 찾는다. 모두 기기 안의 규칙이고, 밖으로 보내는 것은 없다.
public enum Remember {
    public enum Kind: String, Codable, Sendable { case taste, wish, plan }

    private static let very = "(?:진짜|너무|제일|젤|완전|정말|딱|더)"
    private static let food = "(?:국|탕|찜|전|면|회|밥|빵|떡|볶이|찌개|커피|맥주|소주|막걸리|와인|치킨|피자|족발|보쌈|곱창|초밥|국수|만두|케이크|아이스크림)"
    private static let allergy = Rx(#"알레르기|알러지"#)
    private static let taste = Rx(#"좋아하|좋아해|좋더라|싫어|싫더라|최애|취향|내\s?스타일|질색|극혐|부담스러|무서워해|(?:은|는)\s(?:식감|냄새|맛|향|느낌)이?\s좀\s?그래|에\s?(?:완전\s?|푹\s?)?(?:빠졌|꽂혔)|(?:먹|마시)으?면\s[^\n]*(?:두드러기|배\s?아|탈\s?나|체해|가려|간지러|토해)|못\s?(?:먹(?!었|겠|을래|고 )|마[셔시](?!었))|안\s?(?:먹(?!었|을|고 |어도|어\?)|마[셔시](?!었))|^(?:나|난|나는|나도)\s[^\n]*별로야"#)
    private static let good = Rx(#"(?:[가-힣][이가]|거|게)\s*\#(very)?\s*좋아(?=[\s.!~ㅎㅋ]*$)"#)
    private static let mood = Rx(#"날씨|기분|컨디션|네가|니가|너가|자기가|이게|그게"#)
    private static let fact = Rx(#"(?:옷|신발|반지|발)\s?사이즈|반지[^\n]{0,4}\d+호|혈액형|왼손잡이|공포증|멀미|이름은\s[가-힣]+야|^(?:나|난|나는)\s[^\n]*[가-힣](?<![고아양대슬])파(?:야|임|이야)?[\s.!~ㅎㅋ]*$|(?<!오늘|지금)[은는]\s[^\n]{1,12}만\s?(?:써|마셔|먹어|입어|신어|발라)[\s.!~ㅎㅋ]*$"#)
    private static let wish = Rx(#"고\s?싶(?!지)|[가와]\s?보자|가볼(?![게께])|먹어\s?보자|맛집(?![^\n]*\?)|(?:예쁘|이쁘|귀엽|멋지)더라|갖고파|탐[나난]|[땡당](?:긴다|겨|기네)|(?<!약|밥|아침|점심|저녁)\s꼭\s?먹어야|\#(food)(?:이|가)?\s*(?:진짜|너무|자꾸|또)?\s*생각[나난]|(?:소원|로망)이|(?:예쁘|이쁘|귀엽|멋지)다[\s,!~]*사\s?줘|^(?:우리\s)?(?:언젠가|나중에|다음에|담에|언제)\s[^\n]*가자"#)
    private static let pointing = Rx(#"여기|거기|저기|[이저그](?:거|건)"#)

    // 적어 둘 바람이 아닌 말: 보고 싶은 사람, 쉬고 싶은 마음, 묻는 말
    private static let miss = Rx(#"^(?:(?:나도|나|너|네가|자기|너무|진짜|벌써|많이|또|빨리|얼른|당장|엄청|완전|오늘|이제)[\s.,!~]+)*(?:보고|집에?\s?가고|밥\s?먹고)\s?싶|화장실"#)
    private static let seeing = Rx(#"(?:^|[^가해어아워려타여겨쳐셔러져떠켜서써\s]\s+)보고\s?싶"#)
    private static let sight = Rx(#"(?:영화|전시|전시회|공연|뮤지컬|연극|드라마|콘서트|경기|바다|야경|노을|일출|일몰|해돋이|불꽃놀이|축제|벚꽃|단풍|눈|별|오로라)\s?(?:꼭|진짜|너무|같이)?\s*보고\s?싶"#)
    private static let feeling = Rx(#"(?:^|\s)(?:쉬|자|눕|듣|안|안기|울|죽|말하|얘기하|하|있|주|퇴근하|씻|놀|그만두|끝내|그만하|나가)고\s?싶|(?:^|\s)안\s?[가-힣]{1,2}고\s?싶"#)
    private static let asking = Rx(#"뭐(?!니)|뭘|무슨|어떤|어디|왜|누구|(?:사람|말|거|데|곳)\s?있(?:어|었어|니|나)\??$"#)
    private static let denying = Rx(#"기\s?\#(very)?\s*싫|(?:좋아|싫어)(?:하니까|하면|하겠|할)|요일|출근|야근|[거건게]\s?아[니닌냐]"#)

    // 날짜나 시각이 있어도 약속이 아닌 말: 지난 일, 날씨, 인사, 지금 하는 일
    private static let ahead = Rx(#"내일|모레|글피|다음|담주|(?<![가-힣])낼(?=\s)"#)
    private static let before = Rx(#"지난|저번|작년|어제|그저께|엊그제|아까|방금|벌써"#)
    private static let booked = Rx(#"예약|예매|잡았|잡혔|정했|약속|끊었|신청|기로\s?[했한]"#)
    private static let propose = Rx(#"(?<![혼남여과피모각의환부])자(?=[\s.,!?~ㅋㅎ]|$)|[갈볼할]래|볼까|갈까|어때"#)
    private static let idle = Rx(#"(?:비|눈)\s?(?:가\s|이\s)?(?:[오온와올]|내[리려])|날씨|추[워울]|춥|더[워울]|덥|싫|그런지|괜찮|힘들|피곤|야근|늦잠|[화파]이팅|내일\s?.요일|언제|몇\s?시"#)
    private static let open = Rx(#"뭐|어디"#)
    private static let turn = Rx(#"(?:뭐|어디)[^\n?]*\?\s*\S"#) // 물은 다음에 다른 말을 이었다
    private static let later = Rx(#"연락|알려|말해|얘기|답장"#)
    private static let promise = Rx(#"(?:연락|전화|톡|카톡)할[게께]|알람|시간\s?(?:돼|되|있|괜찮)"#)
    private static let bye = Rx(#"(?:내일|낼)\s?(?:보자|봐)"#)
    private static let telling = Rx(#"지금|아직|좋아|콜|ㅇㅋ|오케이|알겠|알았|끝|야근|퇴근|도착|시\s?(?:반|\d{1,2}분)?\s?(?:이?야|인데|이?네|이?다)(?=[\s.,!?~]|$)"#)

    /// "봤어", "먹었는데"처럼 지난 일을 말하는지. 받침 ㅆ 으로 안다
    private static func past(_ text: String) -> Bool {
        text.contains { c in c.unicodeScalars.first.map { (0xAC00...0xD7A3).contains($0.value) && ($0.value - 0xAC00) % 28 == 20 } == true && !"있겠밌".contains(c) }
    }
    private static func planned(_ text: String, at base: Date, calendar: Calendar) -> Bool {
        guard let w = Dates.read(text, from: base, calendar: calendar) else { return false }
        if !w.hasTime && calendar.isDate(w.at, inSameDayAs: base) && text.contains("오늘") { return false }
        if before.test(text) || (past(text) && !ahead.test(text) && !booked.test(text)) { return false }
        if promise.test(text) || (!w.hasTime && (bye.test(text) || (open.test(text) && !(propose.test(text) && turn.test(text))))) || (telling.test(text) && Dates.day(text, from: base, calendar: calendar) == nil) { return false }
        return propose.test(text) || (!idle.test(text) && (w.hasTime || !later.test(text)))
    }
    public static func detect(_ raw: String, at base: Date, calendar: Calendar = .current) -> Kind? {
        let text = raw.tidy
        if text.isEmpty { return nil }
        if allergy.test(text) { return .taste }
        let plan = planned(text, at: base, calendar: calendar)
        if plan && propose.test(text) { return .plan }
        // 무엇인지 없는 말("싫어", "좋아해")은 적을 것이 없으니 제안하지 않는다. "여기 가보고 싶다"처럼 앞의 사진이나 링크를 가리키는 말은 둔다
        let n = note(text), bare = n.list != Note.other && n.title == text, ask = asking.test(text)
        if !ask && wish.test(text) && (!bare || pointing.test(text)) && !miss.test(text) && !feeling.test(text) && (!seeing.test(text) || sight.test(text)) { return .wish }
        if plan { return .plan }
        return !ask && !bare && !denying.test(text) && (taste.test(text) || (good.test(text) && !mood.test(text)) || fact.test(text)) ? .taste : nil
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
        ("못 먹는 거", Rx(#"\s*(?:(?:진짜|아예|잘|절대)?\s*(?:알레르기|알러지|못\s?(?:먹(?!었|겠|을래|고 )|마[셔시](?!었))|안\s?(?:먹(?!었|을|고 |어도|어\?)|마[셔시](?!었)))|(?:만\s)?(?:먹|마시)으?면\s[^\n]*(?:두드러기|배\s?아|탈\s?나|체해|가려|간지러|토해))"#)),
        ("싫어하는 거", Rx(#"\s*(?:별로\s)?안\s?좋아[하해]|\s*좋아하지\s?(?:는\s)?않|\s*\#(very)?\s*(?:싫어|싫더라|별로야|질색|극혐|부담스러|무서워해)|\s(?:식감|냄새|맛|향|느낌)이?\s좀\s?그래"#)),
        ("먹고 싶은 거", Rx(#"\s*(?:꼭|진짜|너무|한번)?\s*(?:먹(?:고\s?싶|어\s?보|으러\s?(?:가고\s?싶|가자|갈래))|먹어야\s?[돼해]|[땡당](?:긴다|겨|기네))|(?<=\#(food))(?:이|가)?\s*(?:진짜|너무|자꾸|또)?\s*생각[나난]"#)),
        ("가고 싶은 곳", Rx(#"\s*(?:꼭|진짜|너무|한번|같이)?\s*(?:놀러\s*)?(?:가\s?보|와\s?보[자고]|가고\s?싶|가볼|가는\s?[게거]\s*(?:내\s)?(?:소원|꿈|로망)|가자)"#)),
        ("갖고 싶은 거", Rx(#"\s*\#(very)?\s*(?:갖고|사고\s?싶|장만하고\s?싶|(?:예쁘|이쁘|귀엽|멋지)더라|탐[나난]|(?:예쁘|이쁘|귀엽|멋지)다[\s,!~]*사\s?줘)"#)),
        ("좋아하는 거", Rx(#"\s*\#(very)?\s*(?:좋아하|좋아해|좋더라|좋아(?=[\s.!~ㅎㅋ]*$)|내\s?(?:스타일|취향)|취향\s?저격)|에\s?(?:완전\s?|푹\s?)?(?:빠졌|꽂혔)"#)),
    ]
    private static let favorite = Rx(#"최애(?:는|가)?\s+([^\n.!?~]+?)(?:이야|야|임|이지|지)?[\s.!~ㅎㅋ]*$"#)
    private static let toYou = Rx(#"^(?:너|넌|네가|자기)(?=[는도]?\s)"#)
    private static let stop = Rx(#"[.!?~\n]\s*"#)
    private static let lead = Rx(#"^(?:(?:나는|나도|난|나|저는|저|너는|너도|넌|너|자기는|자기|우리|사실|근데|아|요즘|갑자기|다음엔|다음에는|다음에|나중에|언젠가|언제|꼭|진짜|같이|한번|너랑|자기랑|우리랑)\s+)+"#)
    private static let only = Rx(#"^(?:여기|거기|저기|이거|저거|그거|이건|그건|내|네)$"#)
    private static let toPlace = Rx(#"(?<=\S)에$"#)
    private static let subject = Rx(#"좋아$|좋더라$"#)
    private static let named = Rx(#"(?:양|볶|랑|걸|놀|구|숭)이$"#)

    static func batchim(_ c: Character?) -> Bool {
        guard let v = c?.unicodeScalars.first?.value, (0xAC00...0xD7A3).contains(v) else { return false }
        return (v - 0xAC00) % 28 > 0
    }

    /// "나 복숭아 알레르기 있잖아" → 못 먹는 거 / 복숭아 (알레르기)
    public static func note(_ raw: String) -> Note {
        let text = raw.tidy
        let about = toYou.test(text)
        if let f = favorite.first(text) { return Note(list: "좋아하는 거", title: f[1]!.trimmed, aboutListener: about) }
        guard let (list, hit) = heads.lazy.compactMap({ list, rx in rx.first(text).map { (list, $0) } }).first else {
            return Note(list: Note.other, title: raw.precomposedStringWithCanonicalMapping, aboutListener: about)
        }
        var t = hit.before
        if let cut = stop.hits(t).last { t = (t as NSString).substring(from: NSMaxRange(cut.result.range)) }
        t = lead.replace(t.trimmed + " ", "").trimmed
        // 조사 은·을·는·를 은 앞 글자의 받침이 맞을 때만 뗀다("노을", "가을" 은 그대로). 이·가 는 "가을이 제일 좋아"에서만 뗀다
        if t.count > 1, let last = t.last {
            let closed = batchim(t.dropLast().last)
            if ("은을".contains(last) && closed) || ("는를".contains(last) && !closed) { t.removeLast()
            } else if subject.test(hit[0]!) && ((last == "이" && closed && !named.test(t)) || (last == "가" && !closed)) { t.removeLast() }
        }
        if list == "가고 싶은 곳" { t = toPlace.replace(t, "") }
        if t.isEmpty || only.test(t) { return Note(list: list, title: raw.precomposedStringWithCanonicalMapping, aboutListener: about) }
        return Note(list: list, title: allergy.test(hit[0]!) ? "\(t) (알레르기)" : t, aboutListener: about)
    }

    private static let place = Rx(#"(성수|연남|한남|망원|을지로|여의도|서울숲|석촌호수|덕수궁|경복궁|강릉|부산|제주|속초|경주|여수|홍대|이태원|[가-힣]{1,5}역(?=\s|에|앞|$))"#)

    /// 말에 나온 곳 이름
    static func spot(_ text: String) -> String? { place.first(text)?[1] }

    private static let at = Rx(#"([가-힣A-Za-z0-9]{1,12}\s(?:앞|옆|근처|뒤|입구|정문|로비|집|댁|\d{1,2}번\s?출구|[A-Za-z0-9]{1,12})|[가-힣A-Za-z0-9]{2,12}|집)에서(?=\s|$)"#)
    private static let site = Rx(#"(?:[가-힣]{0,10}[^랑고에서은는이가을를도러야다자어아해지요\s]\s)?[가-힣]{0,10}(?:공항|공원|야구장|축구장|스키장|경기장|영화관|미술관|박물관|시장|백화점|터미널|해수욕장|수목원)"#)
    private static let more = Rx(#"정동진|건대|대학로|동대문|광화문|가로수길|문래|신림|판교|분당|일산|인천|송도|대구|대전|광주|울산|포항|해운대|광안리|서면|강남|잠실|용산|명동|종로|신촌|합정|압구정|북촌|서촌|익선동|남산|한강|수원|전주|춘천|양양|통영|거제|남해|가평|양평|파주|롯데월드|에버랜드|일본|도쿄|오사카|후쿠오카"#)

    /// 약속에서 만날 곳: "회사 앞에서", "잠실 야구장"
    static func venue(_ raw: String) -> String? {
        let text = plain(raw)
        if let a = at.first(text)?[1], !pointing.test(a) { return spot(a) ?? a }
        return spot(text) ?? site.first(text)?[0]?.trimmed ?? more.first(text)?[0]
    }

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
        let kind = detect(text, at: base, calendar: calendar) ?? .taste
        if kind == .plan {
            return Item(kind: .plan, list: nil, title: short(text), aboutListener: false, when: Dates.read(text, from: base, calendar: calendar), place: venue(text))
        }
        let n = note(text)
        return Item(kind: kind, list: n.list, title: short(n.title), aboutListener: n.aboutListener, when: nil, place: spot(text))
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
    private static let dayWord = Rx(#"(?:(?:이번|다다음|다음)\s?(?:주\s?)?|담\s?주\s?)?[일월화수목금토](?:요일|욜)(?:에|날|부터)?|(?:이번|다다음|다음)\s?(?:주\s)?주말(?:에)?|주말에|오늘|내일|모레|글피|(?<![가-힣])낼(?=\s|\d|$)|\d{4}[-.]\d{1,2}[-.]\d{1,2}(?:에)?|(?<![\d/.])\d{1,2}/\d{1,2}(?=\s|$|에)(?:에)?|^\d{1,2}\.\d{1,2}(?=\s|에)(?:에)?|\d{1,2}월\s?\d{1,2}일(?:에)?|(?:(?:이번|다음|담)\s?달\s?)\d{1,2}일(?:에)?|(?<!\d)\d{1,2}일(?:에(?!\s?(?:한|\d))|날|(?=\s?\d{1,2}시(?!간)|\s[^\n]*(?:예약|예매|약속)))"#)
    private static let timeWord = Rx(#"(?:\#(Dates.part)\s?)?(?:\d{1,2}시(?!간)|(?<![가-힣])(?:한|두|세|네|다섯|여섯|일곱|여덟|아홉|열한|열두|열)\s?시(?![간도])|\d{1,2}:\d{2}(?!\d))\s?(?:\d{1,2}분|반(?=에|쯤|까|부|이|인|\s|$|[.,!?~]))?(?:쯤|꺼)?(?:까지|부터|에(?!서)|에서(?=\s*\d))?"#)
    private static let partWord = Rx(#"(?<![가-힣])\#(Dates.part)에\s"#)
    private static let done = Rx(#"(예약|예매)\s?(?:했어|할게|해\s?[놨뒀]어|완료)[\s.!~]*$"#)
    private static let has = Rx(#"\s(?:있어|있대|있음)[\s.!~]*$"#)
    private static let ask = Rx(#"\s*(?:에서|으로|로|에)?\s*(?:(?:보|먹으|하|마시|놀)러)?\s*(?:갈까|갈래|가자|볼까|볼래|보자|봐|만날까|만나자|만나|어때|할까|할래|하자|먹을까|먹을래|먹자|ㄱㄱ)?\s*[?!.~]*\s*$"#)
    private static let gaps = Rx(#"\s+"#)

    /// 시각을 뺀 이름: "영화 7시" → "영화". 시각뿐이면 그대로 둔다
    static func timeless(_ raw: String) -> String {
        let s = gaps.replace(timeWord.replace(raw.precomposedStringWithCanonicalMapping, " "), " ").trimmed
        return s.isEmpty ? raw : s
    }
    /// 날짜와 시각을 뺀 말
    private static func plain(_ raw: String) -> String {
        gaps.replace([Dates.not, masked, dayWord, timeWord, partWord].reduce(raw.tidy) { $1.replace($0, " ") }, " ").trimmed
    }
    /// "내일 5시에 한강 야경 보러 갈까?" → "한강 야경"
    public static func brief(_ raw: String) -> String {
        var t = plain(raw)
        if let end = done.first(t) { t = end.before + end[1]! }
        t = has.replace(t, "")
        if let end = ask.first(t) { t = end.before }
        t = gaps.replace(t, " ").trimmed
        if t.count > 2 && t.hasSuffix("이야") && batchim(t.dropLast(2).last) { t.removeLast(2) }
        return t.isEmpty ? "만난 날" : t
    }

    /// 받침에 맞춰 조사를 고른다: josa("지우", "과", "와") → "지우와"
    public static func josa(_ word: String, _ closed: String, _ open: String) -> String {
        word + (batchim(word.precomposedStringWithCanonicalMapping.last) ? closed : open)
    }
}
