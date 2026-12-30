import ForUSCore
import UserNotifications
import WidgetKit

/// 서버는 이름을 모르므로 알림이 뜨기 직전에 여기서 상대의 이름을 적는다. 위젯의 마지막 말도 함께 바꾼다
final class Service: UNNotificationServiceExtension {
    override func didReceive(_ request: UNNotificationRequest, withContentHandler done: @escaping (UNNotificationContent) -> Void) {
        guard let c = request.content.mutableCopy() as? UNMutableNotificationContent, var g = Glance.load() else { return done(request.content) }
        c.title = g.partner
        let old = g.last
        g.hear(kind: request.content.userInfo["kind"] as? String ?? "", text: c.body, at: .now)
        if g.last != old { Glance.save(g); WidgetCenter.shared.reloadAllTimelines() }
        done(c)
    }
}
