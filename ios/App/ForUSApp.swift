import ForUSCore
import SwiftData
import SwiftUI

@main struct ForUSApp: App {
    @UIApplicationDelegateAdaptor(Notify.self) private var notify
    @State private var store: Store
    init() { let s = Launch.store(); _store = State(initialValue: s); Notify.store = s }

    var body: some Scene {
        WindowGroup { RootView().environment(store) }
    }
}

struct RootView: View {
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var phase
    @State private var lock = Lock()

    var body: some View {
        Group { if store.home { HomeView() } else { JoinView() } }
            .frame(maxWidth: Launch.width)
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity).background(Color.canvas.ignoresSafeArea())
            .environment(\.tone, Tone(me: store.pair.me.tint, you: store.pair.you.tint, dark: scheme == .dark))
            .animation(.out(0.25), value: store.home)
            .task(id: phase == .active) { if phase == .active { if store.live { Notify.clear() }; await store.run(every: 2) } }
            .onChange(of: phase, initial: true) { store.prefs.shade.paint(); lock.follow(phase, store); if phase == .background { store.finish() } }
            .onChange(of: store.prefs.shade) { store.prefs.shade.paint() }
            .onOpenURL { store.visit($0) }
    }
}

/// 앱을 어떤 상태로 켤지. 서버 주소가 없는 개발 빌드는 가짜 상대가 답하는 미리보기로 켜진다.
@MainActor enum Launch {
    static func store() -> Store {
        let host = info("ForUSHost"), key = info("ForUSKey")
        #if DEBUG
        if value("demo") != nil || host == nil { return Demo.store(at: value("demo") ?? "hello") }
        #endif
        let defaults = UserDefaults.standard, schema = Schema(Store.models)
        // 알림, 위젯과 함께 쓰는 자리에 두면 앱이 뒤로 갈 때 iOS 가 앱을 끌 수 있어서 앱 안에 둔다
        let box = try! ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, groupContainer: .none))
        guard let host, let key, let url = URL(string: "https://\(host)") else { return Store(relay: Closed(), container: box, defaults: defaults) } // 가입 화면에서 멈춘다
        precondition(!key.hasPrefix("sb_secret_"), "앱에는 publishable key 만 넣는다")
        if defaults.data(forKey: "pair") == nil { Vault.save(nil) } // 앱을 지웠다 다시 깔아도 키체인은 남는다
        let session = Vault.load(), server = Server(url: url, key: key, session: session, sandbox: sandbox) { Vault.save($0) }
        return Store(relay: server, container: box, defaults: defaults, door: Gate(url: url, key: key, server: server, defaults: defaults), shop: info("ForUSShop").map { CatShop(key: $0, user: session?.user) }, atlas: AppleAtlas(), live: true)
    }
    private static func info(_ name: String) -> String? { (Bundle.main.object(forInfoDictionaryKey: name) as? String).flatMap { $0.isEmpty ? nil : $0 } }

    #if DEBUG
    nonisolated static func value(_ name: String) -> String? {
        let a = ProcessInfo.processInfo.arguments
        return a.firstIndex(of: "-" + name).flatMap { a.indices.contains($0 + 1) ? a[$0 + 1] : nil }
    }
    nonisolated static func flag(_ name: String) -> Bool { ProcessInfo.processInfo.arguments.contains("-" + name) }
    /// 1 보다 작으면 모션을 느리게 돌린다. 눈으로 확인할 때만 쓴다
    nonisolated static let speed = value("speed").flatMap(Double.init) ?? 1
    /// 배너로 볼 계절. 계절이 바뀐 직후가 아니어도 확인할 수 있게 한다
    nonisolated static let season = value("season").flatMap { name in Season.allCases.first { "\($0)" == name } }
    /// 화면 확대를 켠 작은 아이폰처럼 좁은 너비에서 확인한다
    nonisolated static let width = value("width").flatMap(Double.init).map { CGFloat($0) }
    private static let sandbox = true
    #else
    nonisolated static let speed = 1.0
    nonisolated static let season: Season? = nil
    nonisolated static let width: CGFloat? = nil
    private static let sandbox = false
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
