#if DEBUG
import ForUSCore
import SwiftData
import SwiftUI
import UIKit

/// 서버 없이 화면을 볼 때 쓰는 가짜 상대. 배포용 빌드에는 들어가지 않는다.
actor DemoRelay: Relay {
    private var day: Date?
    private var box: [(due: Date, mail: Envelope)] = []
    nonisolated let thinks: Bool
    private var left = 12
    init(linked: Date? = nil, thinks: Bool = false) {
        day = linked; self.thinks = thinks
        if Launch.flag("play") { box.append((.now.addingTimeInterval(1), Envelope(id: UUID(), at: .now, body: .play(.wheel(["우동", "마라탕", "치킨", "피자", "김치찌개"]))))) }
    }

    func invite() -> String { "482913" }
    func accept(_ code: String) throws {
        if code == "482913" { throw RelayError.own }
        if code == "000000" { throw RelayError.notFound }
        day = .now
        put(0, .card(Card(name: "민호", tint: .lilac, line: "오늘은 칼퇴")))
    }
    func linked() -> Date? { day }
    func send(_ id: UUID, _ body: Envelope.Body) {
        guard ["text", "photo"].contains(body.kind) else { return }
        put(0.4, .got([id], [])); put(1.2, .read([id]))
    }
    func leave() { day = nil }
    func erase(apple: String?) { day = nil }
    nonisolated func link(_ code: String) -> URL? { URL(string: "https://example.com/join?c=\(code)") }
    func plus() -> Plus { Plus(left: left, until: nil) }
    /// 진짜 AI 대신 정해 둔 답을 준다
    func think(_ text: String, at: Date) async throws -> (Thought, left: Int?) {
        try await Task.sleep(for: .seconds(1.2))
        if left == 0 { throw RelayError.usedUp }
        left -= 1
        let plan = Remember.detect(text, at: at) == .plan
        return (Thought(kind: plan ? "plan" : "note", list: "기억할 것", title: plan ? "성수역에서 저녁 데이트" : "AI가 정리한 메모", about: "speaker", place: plan ? "성수역" : nil), left)
    }
    /// 받은 순서를 뒤집어서 AI 가 정했다는 것이 보이게 한다
    func route(_ places: [String], _ gaps: [[Int]], at: Date) async throws -> ([Course.Leg], left: Int?) {
        try await Task.sleep(for: .seconds(1.2))
        if left == 0 { throw RelayError.usedUp }
        left -= 1; let tips = ["햇살이 좋을 때 걷기 좋아요", "걷고 나서 쉬어 가요", nil, "하루를 마무리하기 좋아요"]
        return (places.indices.reversed().enumerated().map { Course.Leg(i: $1, stay: 70, tip: tips[$0 % 4]) }, left)
    }
    func pull() -> [Envelope] { box.filter { $0.due <= .now }.map(\.mail) }
    func ack(_ ids: [UUID]) { box.removeAll { ids.contains($0.mail.id) } }
    private func put(_ after: Double, _ body: Envelope.Body) {
        box.append((.now.addingTimeInterval(after), Envelope(id: UUID(), at: .now, body: body)))
    }
}

@MainActor private final class DemoDoor: Door {
    func enter(_ way: Way) async throws -> UUID? { UUID(uuidString: "00000000-0000-0000-0000-000000000001") }
    func leave() async {}
    func confirm() async throws -> String? { nil }
}
/// 이름마다 정해 둔 자리. 모르는 이름은 찾지 못한 것으로 한다
private struct DemoAtlas: Atlas {
    func find(_ names: [String]) async -> [[Course.Point]] {
        let known: [String: Course.Point] = ["서울숲": .init(37.5444, 127.0374), "성수 카페": .init(37.5419, 127.0566), "남산": .init(37.5512, 126.9882), "우동집": .init(37.5455, 127.0440)]
        return names.map { known[$0].map { [$0] } ?? [] }
    }
}
@MainActor private final class DemoShop: Shop {
    func enter(_ user: UUID) {}
    func leave() {}
    func offers() async throws -> [Offer] { [Offer(id: "month", name: "한 달", price: "₩3,900", note: nil), Offer(id: "year", name: "1년", price: "₩29,000", note: "한 달에 ₩2,416")] }
    func buy(_ id: String) async throws -> Date? { Calendar.current.date(byAdding: id == "year" ? .year : .month, value: 1, to: .now) }
    func restore() async throws -> Date? { nil }
}

@MainActor enum Demo {
    static func store(at step: String, past full: Bool = Launch.value("past") != nil) -> Store {
        let box = try! ModelContainer(for: Schema(Store.models), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let start = Calendar.current.date(byAdding: .day, value: -284, to: .now)!
        if step == "chat" { talk(box.mainContext); if full { past(box.mainContext, since: start) } }
        let s = Store(relay: DemoRelay(linked: step == "chat" && !Launch.flag("ended") ? start : nil, thinks: Launch.flag("ai")), container: box, door: DemoDoor(), shop: DemoShop(), atlas: DemoAtlas(), live: Launch.flag("glance"))
        if step != "hello" { s.edit { $0.signed = true } }
        if Launch.flag("dark") { s.prefer { $0.shade = .dark } }
        var no = Launch.flag("locked") // 처음 한 번은 그만둔 것처럼 해서 잠긴 화면을 보여 준다
        Lock.check = { try? await Task.sleep(for: .seconds(0.4)); defer { no = false }; return !no }
        if no { s.prefer { $0.lock = true }; s.shut = true }
        let tints = (Launch.value("tints") ?? "").split(separator: ",").compactMap { Tint(rawValue: String($0)) } // 나, 상대
        if step == "code" || step == "chat" { s.introduce(name: "지우", tint: tints.first ?? .apricot) }
        if step == "chat" { s.edit { $0.start = start; $0.you = Card(name: "민호", tint: tints.last ?? .lilac, line: "오늘은 칼퇴"); $0.ended = Launch.flag("ended") ? true : nil } }
        return s
    }

    /// 시제품의 예시 대화 가운데 최근 며칠
    private static func talk(_ c: ModelContext) {
        let cal = Calendar.current, now = Date.now
        func at(_ ago: Int, _ h: Int, _ m: Int) -> Date { cal.date(bySettingHour: h, minute: m, second: 0, of: cal.date(byAdding: .day, value: -ago, to: now)!)! }
        func say(_ mine: Bool, _ t: Date, _ text: String?, my: String? = nil, your: String? = nil, photo: Data? = nil) -> Message {
            let m = Message(mine: mine, at: t, text: text, photo: photo, ratio: 1.25, stage: .read, seen: true)
            m.myEmoji = my; m.yourEmoji = your; c.insert(m); return m
        }
        func keep(_ m: Message, mine: Bool) {
            let i = Remember.item(m.text!, at: m.at)
            c.insert(Memory(mine: mine, at: m.at, from: m.id, title: i.title, list: i.list, aboutMe: i.aboutListener != m.mine, when: i.when, place: i.place))
        }
        _ = say(true, at(3, 15, 10), "회의가 끝나질 않아"); _ = say(false, at(3, 15, 14), "퇴근하고 커피 사 줄게"); _ = say(true, at(3, 15, 15), "ㅋㅋㅋ 딱 기다려")
        keep(say(false, at(2, 13, 0), "내일 저녁 7시에 우동 먹으러 가자"), mine: false); _ = say(true, at(2, 13, 4), "우동 좋지")
        _ = say(true, at(1, 19, 24), nil, your: "❤️", photo: sky()); _ = say(false, at(1, 19, 30), "국물 미쳤다"); _ = say(true, at(1, 19, 31), "여기 맛집 인정")
        keep(say(false, at(1, 21, 50), "다음엔 성수에 새로 생긴 카페 가보고 싶다"), mine: true); _ = say(true, at(1, 21, 52), "고생했어 푹 자", your: "❤️")
        func ago(_ min: Double) -> Date { now.addingTimeInterval(-min * 60) }
        _ = say(true, ago(95), "점심에 후식으로 복숭아 나왔는데 못 먹었어"); _ = say(true, ago(94), "나 복숭아 알레르기 있잖아"); _ = say(false, ago(90), "아 맞다 기억할게")
        _ = say(false, ago(22), "토요일 7시에 성수역에서 볼까?"); _ = say(true, ago(20), "좋아")
        for (i, (list, about, title)) in [("좋아하는 거", false, "산미 없는 커피"), ("좋아하는 거", false, "참치김밥"), ("좋아하는 거", false, "밤에 드라이브"), ("못 먹는 거", false, "고수"), ("갖고 싶은 거", true, "필름 카메라")].enumerated() {
            c.insert(Memory(mine: true, at: ago(1000 - Double(i)), from: nil, title: title, list: list, aboutMe: about))
        }
        try! c.save()
    }

    // MARK: 계절 리포트를 볼 수 있게 채우는 지난 계절. 시제품의 예시를 줄인 것이다

    private static let common = ["일어났어?|방금 일어났어", "점심 뭐 먹었어?|김치찌개|맛있겠다", "퇴근했다|고생했어", "지금 지하철|조심히 와", "뭐 해?|드라마 보는 중|ㅋㅋ 나도", "회의 언제 끝나|이제 시작이야 ㅠㅠ|힘내", "집 도착|푹 쉬어", "저녁은?|아직|밥 챙겨 먹어", "보고 싶다|나도", "오늘 너무 웃겼어 ㅋㅋㅋㅋ|ㅋㅋㅋㅋㅋ 그만해", "자?|아니 아직|잘 자"]
    private static let more: [Season: [String]] = [
        .spring: ["오늘 날씨 미쳤다|산책 갈까?|좋아", "새로 생긴 카페 가 봤어?|아직. 같이 가자", "딸기 샀어|나도 줘"], .summer: ["더워서 잠이 안 와|나도. 선풍기 틀었어|아이스크림 먹을까", "냉면 먹고 싶다|지금?|지금 ㅋㅋㅋ", "맥주 한 캔?|콜 ㅋㅋㅋ"],
        .autumn: ["군고구마 샀어|한 입만|두 개 샀지", "떡볶이 먹을까|순대도|튀김도", "김치찌개 끓였다|밥 먹으러 갈게 ㅋㅋ", "하늘 봐|진짜 높다"], .winter: ["춥다|감기 조심해", "손 시려|장갑 어디 뒀어", "집에 왔어|고생했어. 푹 쉬어"]]
    private static let hours: [Season: [Int]] = [.spring: [8, 9, 12, 13, 18, 20, 22], .summer: [12, 18, 21, 22, 23, 0, 0, 1, 2], .autumn: [8, 12, 18, 19, 20, 22], .winter: [8, 18, 21, 22, 22, 23]]

    private static func past(_ c: ModelContext, since start: Date) {
        let cal = Calendar.current; var seed = 7, shots = 0
        func rnd() -> Double { seed = seed * 16807 % 2147483647; return Double(seed) / 2147483647 }
        func put(_ mine: Bool, _ at: Date, _ text: String?, _ love: Int = 0) -> Message? {
            guard at >= start, at < cal.date(byAdding: .day, value: -4, to: .now)! else { return nil }
            if text == nil { shots += 1 }
            let m = Message(mine: mine, at: at, text: text, photo: text == nil ? sky(shots) : nil, ratio: shots % 3 == 2 ? 0.8 : 1.25, stage: .read, seen: true)
            m.myEmoji = love > 1 ? "❤️" : nil; m.yourEmoji = love > 0 ? "❤️" : nil; c.insert(m); return m
        }
        _ = put(true, start.addingTimeInterval(60), "우리 오늘부터 1일이다", 1); _ = put(false, start.addingTimeInterval(120), "ㅋㅋㅋ 아직 실감 안 나")
        for term in [Term.at(.now)] + Term.past(.now, since: start) {
            let pool = common + more[term.season]! + more[term.season]!, span = Int(term.to.timeIntervalSince(term.from) / 86400)
            for i in 0..<span { for _ in 0..<3 where rnd() < 0.5 {
                let h = hours[term.season]![Int(rnd() * Double(hours[term.season]!.count))], day = cal.date(byAdding: .day, value: i + (h < 5 ? 1 : 0), to: term.from)!
                var at = cal.date(bySettingHour: h, minute: Int(rnd() * 59), second: 0, of: day)!, mine = rnd() < 0.45
                for line in pool[Int(rnd() * Double(pool.count))].split(separator: "|") { _ = put(mine, at, String(line)); mine.toggle(); at.addTimeInterval((rnd() * (mine ? 4 : 8)).rounded(.up) * 60) }
            } }
            for (n, place) in ["여의도", "석촌호수", "서울숲", "연남"].enumerated() where n * 18 + 12 < span { // 약속과 그날 사진
                let at = cal.date(byAdding: .day, value: n * 18 + 12, to: term.from)!.addingTimeInterval(20 * 3600)
                if let m = put(n % 2 == 0, at, "내일 8시에 \(place) 산책 가자") { let i = Remember.item(m.text!, at: m.at); c.insert(Memory(mine: m.mine, at: m.at, from: m.id, title: i.title, when: i.when, place: i.place)) }
                _ = put(n % 2 == 1, at.addingTimeInterval(86400), nil, n % 3)
            }
            _ = put(false, term.from.addingTimeInterval(40 * 86400 + 23 * 3600), "오늘 네가 데리러 와 줘서 진짜 고마웠어. 비 오는 날 우산 하나로 걷는 것도 좋더라", 2)
        }
        try! c.save()
    }

    /// 사진 자리를 채우는 하늘 그림. 번호마다 하늘빛이 다르고, 세 번째마다 세로 사진이다
    private static func sky(_ n: Int = 0) -> Data {
        let skies: [[UInt32]] = [[0x29336B, 0xD97375, 0xFFC785], [0x5AA9E6, 0xA9D8F5, 0xF4F1DE], [0x1B1F3B, 0x53487A, 0xE8A0BF], [0x2A6F6B, 0x9CCB9A, 0xF6E7A1]]
        let w = n % 3 == 2 ? 800.0 : 1000, h = n % 3 == 2 ? 1000.0 : 800, low = h * 0.7, f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: f).jpegData(withCompressionQuality: 0.8) { r in
            let g = r.cgContext, colors = skies[n % 4].map { UIColor(Color(RGB($0))).cgColor }
            g.drawLinearGradient(CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: [0, 0.65, 1])!, start: .zero, end: CGPoint(x: 0, y: low), options: [])
            UIColor(red: 1, green: 0.93, blue: 0.8, alpha: 1).setFill(); g.fillEllipse(in: CGRect(x: w * 0.64, y: low - 180, width: 120, height: 120))
            UIColor(red: 0.13, green: 0.15, blue: 0.27, alpha: 1).setFill(); g.fill(CGRect(x: 0, y: low, width: w, height: h - low))
            let towers: [(Double, Double)] = [(0, 90), (120, 150), (210, 70), (330, 190), (420, 110), (560, 60), (800, 130), (900, 80)]
            for (x, tall) in towers { g.fill(CGRect(x: x, y: low - tall, width: 80, height: tall)) }
        }
    }
}
#endif
