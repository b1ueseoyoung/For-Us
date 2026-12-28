import Foundation

/// 기기 밖으로 나가기 전에 개인정보를 가린다.
public enum Mask {
    // 순서가 중요하다: 긴 패턴(주민번호, 카드)을 먼저 지운다.
    private static let rules: [(String, Rx)] = [
        ("주민등록번호", Rx(#"(?<!\d)\d{6}[- ]?[1-8]\d{6}(?!\d)"#)),
        ("카드번호", Rx(#"(?<!\d)\d{4}[- ]?\d{4}[- ]?\d{4}[- ]?\d{4}(?!\d)"#)),
        ("전화번호", Rx(#"(?<!\d)(?:01[016-9]|02|0[3-6]\d|070)[- .]?\d{3,4}[- .]?\d{4}(?!\d)"#)),
        // 2026-12-25 같은 날짜는 계좌번호로 보지 않는다
        ("계좌번호", Rx(#"(?<![\d-])(?!\d{4}-\d{1,2}-\d{1,2}(?![\d-]))\d{2,6}-\d{2,6}-\d{2,8}(?:-\d{1,4})?(?![\d-])"#)),
        ("계좌번호", Rx(#"(?<!\d)\d{10,14}(?!\d)"#)),
        ("상세 주소", Rx(#"[가-힣0-9]+(?:로|길)\s?\d+(?:-\d+)?(?![\d-])(?!\s?(?:시|분|명|개|번|일|월))(?:\s?\d+동)?(?:\s?\d+호)?"#)),
        ("상세 주소", Rx(#"\d+동\s?\d+호"#)),
    ]

    public static func apply(_ text: String) -> (text: String, found: [String]) {
        var text = text, found: [String] = []
        for (name, rx) in rules {
            let n = rx.hits(text).count
            guard n > 0 else { continue }
            found += Array(repeating: name, count: n)
            text = rx.replace(text, "[\(name) 가림]")
        }
        return (text, found)
    }
}
