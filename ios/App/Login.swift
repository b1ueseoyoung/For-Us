import AuthenticationServices
import CryptoKit
import ForUSCore
import UIKit

enum Way: String { case apple, kakao, google }

/// 로그인하는 문
@MainActor protocol Door: AnyObject {
    /// 로그인한 사람. 하다가 그만두면 nil
    func enter(_ way: Way) async throws -> UUID?
    func leave() async
    /// 계정을 지우기 직전에 Apple 에 다시 확인하고 받은 코드. Apple 로 가입하지 않았으면 nil
    func confirm() async throws -> String?
}

/// Apple 은 아이폰의 로그인 창으로, 카카오와 Google 은 웹 로그인으로 들어간다
@MainActor final class Gate: NSObject, Door {
    private let url: URL, key: String, server: Server, defaults: UserDefaults
    private var waiting: CheckedContinuation<ASAuthorizationAppleIDCredential, Error>?
    private var sheet: ASAuthorizationController?, page: ASWebAuthenticationSession?
    init(url: URL, key: String, server: Server, defaults: UserDefaults) { self.url = url; self.key = key; self.server = server; self.defaults = defaults }

    func enter(_ way: Way) async throws -> UUID? {
        guard let s = try await quiet({ try await way == .apple ? self.apple() : self.web(way) }) else { return nil }
        defaults.set(way.rawValue, forKey: "way"); await server.enter(s)
        return s.user
    }
    func leave() async { await server.leaveSession(); defaults.removeObject(forKey: "way") }
    func confirm() async throws -> String? {
        guard defaults.string(forKey: "way") == Way.apple.rawValue else { return nil }
        return try await ask(nil).authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
    }
    /// 창을 그냥 닫은 것은 오류가 아니다
    private func quiet<T>(_ work: () async throws -> T) async throws -> T? {
        do { return try await work() } catch let e as ASAuthorizationError where e.code == .canceled { return nil } catch let e as ASWebAuthenticationSessionError where e.code == .canceledLogin { return nil } catch is CancellationError { return nil }
    }

    private func apple() async throws -> Server.Session {
        let nonce = Self.random()
        guard let token = try await ask(nonce).identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else { throw RelayError.broken }
        return try await Server.token(url: url, key: key, grant: "id_token", ["provider": "apple", "id_token": token, "nonce": nonce])
    }
    private func ask(_ nonce: String?) async throws -> ASAuthorizationAppleIDCredential {
        let r = ASAuthorizationAppleIDProvider().createRequest()
        r.requestedScopes = [.email]
        r.nonce = nonce.map { SHA256.hash(data: Data($0.utf8)).map { String(format: "%02x", $0) }.joined() }
        let c = ASAuthorizationController(authorizationRequests: [r])
        c.delegate = self; c.presentationContextProvider = self; sheet = c
        return try await withCheckedThrowingContinuation { waiting = $0; c.performRequests() }
    }
    private func answer(_ r: Result<ASAuthorizationAppleIDCredential, Error>) { waiting?.resume(with: r); waiting = nil; sheet = nil }

    private func web(_ way: Way) async throws -> Server.Session {
        guard try await Server.ways(url: url, key: key).contains(way.rawValue) else { throw RelayError.notFound } // 서버에 아직 켜지 않은 로그인
        let secret = Self.random(), sealed = Self.base64(Data(SHA256.hash(data: Data(secret.utf8))))
        let to = url.appending(path: "auth/v1/authorize").appending(queryItems: [URLQueryItem(name: "provider", value: way.rawValue), URLQueryItem(name: "redirect_to", value: "forus://auth"),
                                                                                 URLQueryItem(name: "code_challenge", value: sealed), URLQueryItem(name: "code_challenge_method", value: "s256")])
        let back: URL = try await withCheckedThrowingContinuation { next in
            let s = ASWebAuthenticationSession(url: to, callbackURLScheme: "forus") { url, error in
                if let url { next.resume(returning: url) } else { next.resume(throwing: error ?? RelayError.offline) }
            }
            s.presentationContextProvider = self; page = s; s.start()
        }
        page = nil
        let items = URLComponents(url: back, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard let code = items.first(where: { $0.name == "code" })?.value else {
            if items.contains(where: { $0.name == "error" && $0.value == "access_denied" }) { throw CancellationError() }
            throw RelayError.broken
        }
        return try await Server.token(url: url, key: key, grant: "pkce", ["auth_code": code, "code_verifier": secret])
    }

    private static func random() -> String { base64(Data((0..<32).map { _ in UInt8.random(in: .min ... .max) })) }
    private static func base64(_ d: Data) -> String { d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
}

extension Gate: ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding, ASWebAuthenticationPresentationContextProviding {
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization a: ASAuthorization) {
        answer((a.credential as? ASAuthorizationAppleIDCredential).map { .success($0) } ?? .failure(RelayError.broken))
    }
    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) { answer(.failure(error)) }
    func presentationAnchor(for _: ASAuthorizationController) -> ASPresentationAnchor { window }
    func presentationAnchor(for _: ASWebAuthenticationSession) -> ASPresentationAnchor { window }
    private var window: UIWindow { UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? UIWindow() }
}

/// 로그인한 표를 넣어 두는 키체인. 다른 휴대폰으로 옮겨지지 않는다
enum Vault {
    private static let place: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "com.b1ueseoyoung.forus", kSecAttrAccount: "session"]
    static func load() -> Server.Session? {
        var q = place, out: CFTypeRef?; q[kSecReturnData] = true
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return try? JSONDecoder().decode(Server.Session.self, from: d)
    }
    static func save(_ s: Server.Session?) {
        SecItemDelete(place as CFDictionary)
        guard let s, let d = try? JSONEncoder().encode(s) else { return }
        var q = place; q[kSecValueData] = d; q[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
}
