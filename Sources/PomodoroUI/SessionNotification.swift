import PomodoroCore
import UserNotifications

public enum SessionNotification {
    static let startAction = "start"

    public static func content(for alert: SessionAlert, playsSound: Bool = true) -> UNNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.body
        content.sound = playsSound ? .default : nil
        if let offer = alert.startOffer {
            content.categoryIdentifier = category(of: offer.phase)
            content.userInfo = offer.userInfo
        }
        return content
    }

    public static func presentation(of content: UNNotificationContent) -> UNNotificationPresentationOptions {
        content.sound == nil ? [.banner] : [.banner, .sound]
    }

    public static func categories(in strings: Strings = .main) -> Set<UNNotificationCategory> {
        Set(SessionPhase.allCases.map { phase in
            let title = phase.isBreak ? strings("Start break") : strings("Start focus")
            return UNNotificationCategory(
                identifier: category(of: phase),
                actions: [UNNotificationAction(identifier: startAction, title: title)],
                intentIdentifiers: []
            )
        })
    }

    public static func acceptedOffer(action: String, userInfo: [AnyHashable: Any]) -> StartOffer? {
        action == startAction ? StartOffer(userInfo: userInfo) : nil
    }

    private static func category(of phase: SessionPhase) -> String {
        "next-\(phase.rawValue)"
    }
}
