import LocalAuthentication
import SwiftUI
import UIKit

/// 화면 잠금. 시트와 공유 창 위까지 덮어야 해서 창을 따로 띄운다
@MainActor final class Lock {
    private var window: UIWindow?
    /// 앱을 새로 열었으면 바로 묻는다. 한 번 그만두면 단추를 누를 때 다시 묻는다
    private var fresh = true
    private var asking = false

    /// 이 휴대폰의 주인인지. 아이폰에 암호가 없어서 물을 수 없으면 nil
    static var check: () async -> Bool? = {
        let c = LAContext()
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { return nil }
        return (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "둘만의 대화를 열어요")) ?? false
    }

    func follow(_ phase: ScenePhase, _ store: Store) {
        guard store.prefs.lock else { return }
        if phase == .background {
            store.shut = true; fresh = true
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) // 키보드는 이 창보다 위에 뜬다
        }
        guard phase == .active else { return cover(store) } // 앱을 고르는 화면에도 대화가 비치지 않는다
        if asking { return }
        if !store.shut { uncover() } else { cover(store); if fresh { ask(store) } }
    }
    private func ask(_ store: Store) {
        guard !asking else { return }
        asking = true; fresh = false
        Task {
            let yes = await Self.check()
            asking = false
            if yes != false { store.shut = false; uncover() }
        }
    }
    private func cover(_ store: Store) {
        if window != nil { return }
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let w = UIWindow(windowScene: scene), host = UIHostingController(rootView: LockView { [weak self] in self?.ask(store) }.environment(store))
        host.view.accessibilityViewIsModal = true
        w.windowLevel = .alert + 1; w.rootViewController = host; w.overrideUserInterfaceStyle = store.prefs.shade.style
        w.isHidden = false; window = w
    }
    private func uncover() {
        guard let w = window else { return }
        window = nil; UIView.animate(withDuration: 0.2) { w.alpha = 0 } completion: { _ in w.isHidden = true }
    }
}

private struct LockView: View {
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    var open: () -> Void
    var body: some View {
        ZStack {
            Color.canvas.ignoresSafeArea()
            Rings().frame(width: 132)
            if store.shut { WideButton(title: "잠금 풀기", action: open).padding(.horizontal, 24).padding(.bottom, 16).frame(maxHeight: .infinity, alignment: .bottom) }
        }
        .foregroundStyle(Color.ink).environment(\.tone, Tone(me: store.pair.me.tint, you: store.pair.you.tint, dark: scheme == .dark))
    }
}
