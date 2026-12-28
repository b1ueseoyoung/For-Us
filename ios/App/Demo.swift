#if DEBUG
import ForUSCore
import SwiftData
import UIKit

/// 서버 없이 화면을 볼 때 쓰는 가짜 상대. 배포용 빌드에는 들어가지 않는다.
actor DemoRelay: Relay {
    private var day: Date?
    private var box: [(due: Date, mail: Envelope)] = []
    init(linked: Date? = nil) { day = linked }

    func invite() -> String { "482913" }
    func accept(_ code: String) throws {
        if code == "482913" { throw RelayError.own }
        if code == "000000" { throw RelayError.notFound }
        day = .now
        put(0, .card(Card(name: "민호", tint: .lilac, line: "오늘은 칼퇴")))
    }
    func linked() -> Date? { day }
    func send(_ id: UUID, _ body: Envelope.Body) {
        guard body.kind == "text" else { return }
        put(0.4, .got([id])); put(1.2, .read([id]))
    }
    func pull() -> [Envelope] { box.filter { $0.due <= .now }.map(\.mail) }
    func ack(_ ids: [UUID]) { box.removeAll { ids.contains($0.mail.id) } }
    private func put(_ after: Double, _ body: Envelope.Body) {
        box.append((.now.addingTimeInterval(after), Envelope(id: UUID(), at: .now, body: body)))
    }
}

@MainActor enum Demo {
    static func store(at step: String) -> Store {
        let box = try! ModelContainer(for: Schema(Store.models), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let start = Calendar.current.date(byAdding: .day, value: -284, to: .now)!
        if step == "chat" { talk(box.mainContext) }
        let s = Store(relay: DemoRelay(linked: step == "chat" ? start : nil), container: box)
        if step != "hello" { s.edit { $0.signed = true } }
        if step == "code" || step == "chat" { s.introduce(name: "지우", tint: .apricot) }
        if step == "chat" { s.edit { $0.start = start; $0.you = Card(name: "민호", tint: .lilac, line: "오늘은 칼퇴") } }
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
        _ = say(true, at(1, 19, 24), nil, your: "❤️", photo: dusk()); _ = say(false, at(1, 19, 30), "국물 미쳤다"); _ = say(true, at(1, 19, 31), "여기 맛집 인정")
        keep(say(false, at(1, 21, 50), "다음엔 성수에 새로 생긴 카페 가보고 싶다"), mine: true); _ = say(true, at(1, 21, 52), "고생했어 푹 자", your: "❤️")
        func ago(_ min: Double) -> Date { now.addingTimeInterval(-min * 60) }
        _ = say(true, ago(95), "점심에 후식으로 복숭아 나왔는데 못 먹었어"); _ = say(true, ago(94), "나 복숭아 알레르기 있잖아"); _ = say(false, ago(90), "아 맞다 기억할게")
        _ = say(false, ago(22), "토요일 7시에 성수역에서 볼까?"); _ = say(true, ago(20), "좋아")
        for (i, (list, about, title)) in [("좋아하는 거", false, "산미 없는 커피"), ("좋아하는 거", false, "참치김밥"), ("좋아하는 거", false, "밤에 드라이브"), ("못 먹는 거", false, "고수"), ("갖고 싶은 거", true, "필름 카메라")].enumerated() {
            c.insert(Memory(mine: true, at: ago(1000 - Double(i)), from: nil, title: title, list: list, aboutMe: about))
        }
        try! c.save()
    }

    /// 사진 자리를 채우는 노을 그림
    private static func dusk() -> Data {
        UIGraphicsImageRenderer(size: CGSize(width: 1000, height: 800), format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }()).jpegData(withCompressionQuality: 0.8) { r in
            let g = r.cgContext, colors = [UIColor(red: 0.16, green: 0.2, blue: 0.42, alpha: 1), UIColor(red: 0.85, green: 0.45, blue: 0.46, alpha: 1), UIColor(red: 1, green: 0.78, blue: 0.52, alpha: 1)].map(\.cgColor)
            g.drawLinearGradient(CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: [0, 0.65, 1])!, start: .zero, end: CGPoint(x: 0, y: 560), options: [])
            UIColor(red: 1, green: 0.93, blue: 0.8, alpha: 1).setFill(); g.fillEllipse(in: CGRect(x: 640, y: 380, width: 120, height: 120))
            UIColor(red: 0.13, green: 0.15, blue: 0.27, alpha: 1).setFill(); g.fill(CGRect(x: 0, y: 560, width: 1000, height: 240))
            for (x, h) in [(0, 90), (120, 150), (210, 70), (330, 190), (420, 110), (560, 60), (800, 130), (900, 80)] { g.fill(CGRect(x: x, y: 560 - h, width: 80, height: h)) }
        }
    }
}
#endif
