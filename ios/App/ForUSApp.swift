import ForUSCore
import SwiftData
import SwiftUI

@main struct ForUSApp: App {
    @State private var store = Launch.store()

    var body: some Scene {
        WindowGroup { RootView().environment(store).preferredColorScheme(Launch.dark ? .dark : nil) }
    }
}

struct RootView: View {
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group { if store.pair.start == nil { JoinView() } else { HomeView() } }
            .foregroundStyle(Color.ink)
            .background(Color.canvas.ignoresSafeArea())
            .environment(\.tone, Tone(me: store.pair.me.tint, you: store.pair.you.tint, dark: scheme == .dark))
            .animation(.out(0.25), value: store.pair.start == nil)
            .task(id: phase == .active) { if phase == .active { await store.run(every: 2) } }
    }
}

/// 앱을 어떤 상태로 켤지. 서버 주소가 없는 개발 빌드는 가짜 상대가 답하는 미리보기로 켜진다.
@MainActor enum Launch {
    static func store() -> Store {
        #if DEBUG
        return Demo.store(at: value("demo") ?? "hello")
        #else
        // 서버와 로그인을 붙이는 단계에서 Server 로 바꾼다. 그 전의 배포용 빌드는 가입 화면에서 멈춘다
        return Store(relay: Closed(), container: try! ModelContainer(for: Schema(Store.models)), defaults: .standard)
        #endif
    }

    #if DEBUG
    nonisolated static func value(_ name: String) -> String? {
        let a = ProcessInfo.processInfo.arguments
        return a.firstIndex(of: "-" + name).flatMap { a.indices.contains($0 + 1) ? a[$0 + 1] : nil }
    }
    nonisolated static let dark = ProcessInfo.processInfo.arguments.contains("-dark")
    /// 1 보다 작으면 모션을 느리게 돌린다. 눈으로 확인할 때만 쓴다
    nonisolated static let speed = value("speed").flatMap(Double.init) ?? 1
    /// 배너로 볼 계절. 계절이 바뀐 직후가 아니어도 확인할 수 있게 한다
    nonisolated static let season = value("season").flatMap { name in Season.allCases.first { "\($0)" == name } }
    static let canSignIn = true
    #else
    nonisolated static let dark = false
    nonisolated static let speed = 1.0
    nonisolated static let season: Season? = nil
    static let canSignIn = false
    #endif
}

struct Closed: Relay {
    func invite() async throws -> String { throw RelayError.signedOut }
    func accept(_ code: String) async throws { throw RelayError.signedOut }
    func linked() async throws -> Date? { throw RelayError.signedOut }
    func send(_ id: UUID, _ body: Envelope.Body) async throws { throw RelayError.signedOut }
    func pull() async throws -> [Envelope] { [] }
    func ack(_ ids: [UUID]) async throws {}
}
