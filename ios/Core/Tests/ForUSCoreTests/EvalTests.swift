import Foundation
import XCTest
@testable import ForUSCore

/// 정답을 붙인 문장(eval/)에 휴대폰 안의 규칙이 뭐라고 답하는지 적는다. 점수는 eval/score.mjs 가 낸다. 안드로이드의 EvalTest.kt 와 같다
final class EvalTests: XCTestCase {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Seoul")!; return c }
    private struct Row: Decodable { var said: String, at: String? }
    private struct Said: Encodable {
        var said: String, suggest: Bool? = nil, kind: String? = nil, title: String? = nil, list: String? = nil, about: String? = nil, date: String? = nil, time: String? = nil, place: String? = nil, text: String? = nil
    }
    private func rows(_ name: String) throws -> [Row] {
        let root = (0..<5).reduce(URL(fileURLWithPath: #filePath)) { u, _ in u.deletingLastPathComponent() }
        return try String(contentsOf: root.appendingPathComponent("eval/\(name)"), encoding: .utf8).split(separator: "\n").map { try JSONDecoder().decode(Row.self, from: Data($0.utf8)) }
    }
    private func write(_ name: String, _ rows: [Said]) throws {
        guard let dir = ProcessInfo.processInfo.environment["FORUS_EVAL"] else { return }
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        try rows.map { String(decoding: try e.encode($0), as: UTF8.self) + "\n" }.joined().write(toFile: "\(dir)/\(name)", atomically: true, encoding: .utf8)
    }
    private func form(_ pattern: String) -> DateFormatter { let f = DateFormatter(); f.calendar = cal; f.timeZone = cal.timeZone; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = pattern; return f }

    func testAnswers() throws {
        let read = form("yyyy-MM-dd'T'HH:mm"), day = form("yyyy-MM-dd"), clock = form("HH:mm")
        try write("phone.jsonl", rows("remember.jsonl").map { row in
            let at = read.date(from: row.at!)!, x = Remember.item(row.said, at: at, calendar: cal), plan = x.kind == .plan
            return Said(said: row.said, suggest: Remember.detect(row.said, at: at, calendar: cal) != nil, kind: plan ? "plan" : "note", title: plan ? Remember.brief(row.said) : x.title,
                        list: x.list, about: plan ? nil : x.aboutListener ? "listener" : "speaker", date: x.when.map { day.string(from: $0.at) }, time: x.when.flatMap { $0.hasTime ? clock.string(from: $0.at) : nil }, place: x.place)
        })
    }
    func testMasks() throws { try write("mask.jsonl", rows("mask.jsonl").map { Said(said: $0.said, text: Mask.apply($0.said).text) }) }
}
