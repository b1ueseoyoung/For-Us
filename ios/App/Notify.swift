import UIKit
import UserNotifications

/// 알림을 받고, 눌러서 들어온 것을 앱에 알린다
@MainActor final class Notify: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    static weak var store: Store?

    func application(_: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }
    func application(_: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) { Self.store?.phone(token.map { String(format: "%02x", $0) }.joined()) }
    /// 앱을 보고 있을 때는 말이 바로 화면에 뜨므로 알림을 띄우지 않는다
    func userNotificationCenter(_: UNUserNotificationCenter, willPresent _: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) { done([]) }
    func userNotificationCenter(_: UNUserNotificationCenter, didReceive _: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) { Self.store?.knocks += 1; done() }

    /// 둘이 이어진 뒤에 묻는다. 허락하면 이 휴대폰의 번호가 위의 함수로 온다
    static func ask() async {
        guard (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) == true else { return }
        UIApplication.shared.registerForRemoteNotifications()
    }
    /// 아이폰 설정에서 이 앱의 알림을 꺼 두었는지
    static func blocked() async -> Bool { await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied }
    static func settings() { if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) } }
    static func clear() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        UNUserNotificationCenter.current().setBadgeCount(0)
    }
}
