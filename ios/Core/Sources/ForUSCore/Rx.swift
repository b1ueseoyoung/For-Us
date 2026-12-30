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

public extension String {
    /// 앞에서 most 칸까지. 그림 글자는 여러 칸을 차지하고, 반으로 자르지 않는다
    func fit(_ most: Int) -> String { var left = most; return String(prefix { left -= $0.utf16.count; return left >= 0 }) }
}

extension String {
    // 줄여 쓰거나 소리 나는 대로 쓴 말
    private static let slang: [(Rx, String)] = [
        (Rx(#"(?<![가-힣])낼(?![게께까래]|\s?(?:거야|거지|거니|거임|수\s|지\s))"#), "내일"),
        (Rx(#"(?<=[먹가보하갖사])구\s?싶"#), "고 싶"),
        (Rx(#"[고구]\s?시[퍼포펑]"#), "고 싶어"),
        (Rx(#"[고구]\s?시픈"#), "고 싶은"),
        (Rx(#"(?<=[먹가보하갖])고\s?파(?=[\s.,!?~ㅋㅎㅠㅜ]|$)"#), "고 싶어"),
        (Rx(#"[조죠]아(?![리려])|[조죠좋]앙"#), "좋아"),
        (Rx(#"(?<![마드보하])시러"#), "싫어"),
        (Rx(#"머거"#), "먹어"),
        (Rx(#"머글(?=[래까게])"#), "먹을"),
        (Rx(#"(?<![가-힣])[머모](?=\s?[먹해])"#), "뭐"),
        (Rx(#"(?<=[가-힣])쟈(?=[\s.,!?~ㅋㅎㅠㅜ]|$)"#), "자"),
        (Rx(#"(?<=만나|먹|놀)장(?=[\s.,!?~ㅋㅎㅠㅜ]|$)"#), "자"),
        (Rx(#"봥"#), "봐"),
        (Rx(#"(?<![가-힣])울집"#), "우리집"),
    ]
    /// 규칙이 읽기 좋게 고친 말. "낼 가고시퍼" 는 "내일 가고 싶어" 다
    var tidy: String { Self.slang.reduce(precomposedStringWithCanonicalMapping) { $1.0.replace($0, $1.1) } }
}
