import Foundation

/// 앞뒤를 보는 패턴((?<!…))이 필요해서 Swift Regex 대신 NSRegularExpression 을 쓴다.
struct Rx: @unchecked Sendable {
    struct Hit {
        let text: NSString
        let result: NSTextCheckingResult
        var before: String { text.substring(to: result.range.location) }
        subscript(_ i: Int) -> String? {
            let r = result.range(at: i)
            return r.location == NSNotFound ? nil : text.substring(with: r)
        }
        func int(_ i: Int) -> Int? { self[i].flatMap(Int.init) }
    }

    private let re: NSRegularExpression
    init(_ pattern: String) { re = try! NSRegularExpression(pattern: pattern) }

    func hits(_ s: String) -> [Hit] {
        let ns = s as NSString
        return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).map { Hit(text: ns, result: $0) }
    }
    func first(_ s: String) -> Hit? {
        let ns = s as NSString
        return re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)).map { Hit(text: ns, result: $0) }
    }
    func test(_ s: String) -> Bool { first(s) != nil }
    func replace(_ s: String, _ with: String) -> String {
        re.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length),
                                    withTemplate: NSRegularExpression.escapedTemplate(for: with))
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nonEmpty: String? { isEmpty ? nil : self }
    /// 여러 줄을 한 줄로 잇는다
    public var oneLine: String { split(whereSeparator: \.isNewline).joined(separator: " ") }
}
