import PomodoroCore
import UserNotifications

public enum SessionNotification {
    static let startAction = "start"
    static let moreTimeAction = "more-time"
    static let resumeAction = "resume"
    private static let endingCategory = "focus-ending"
    private static let pausedCategory = "focus-paused"

    public static func content(for alert: SessionAlert, playsSound: Bool = true) -> UNNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.body
        content.sound = playsSound ? .default : nil
        if let offer = alert.startOffer {
            content.categoryIdentifier = category(of: offer.phase)
            content.userInfo = offer.userInfo
        } else if alert.offersMoreTime {
            content.categoryIdentifier = endingCategory
        } else if alert.offersResume {
            content.categoryIdentifier = pausedCategory
        }
        return content
    }

    public static func presentation(of content: UNNotificationContent) -> UNNotificationPresentationOptions {
        content.sound == nil ? [.banner] : [.banner, .sound]
    }

    public static func categories(in strings: Strings = .main) -> Set<UNNotificationCategory> {
        let minutes = AppModel.moreMinutes
        let ending = category(endingCategory, moreTimeAction, strings("Extend by \(minutes) minutes"))
        let paused = category(pausedCategory, resumeAction, strings("Resume focus"))
        return Set(SessionPhase.allCases.map { phase in
            let title = phase.isBreak ? strings("Start break") : strings("Start focus")
            return category(category(of: phase), startAction, title)
        } + [ending, paused])
    }

    public static func asksForMoreTime(action: String) -> Bool {
        action == moreTimeAction
    }

    public static func asksToResume(action: String) -> Bool {
        action == resumeAction
    }

    public static func acceptedOffer(action: String, userInfo: [AnyHashable: Any]) -> StartOffer? {
        action == startAction ? StartOffer(userInfo: userInfo) : nil
    }

    private static func category(_ identifier: String, _ action: String, _ title: String) -> UNNotificationCategory {
        UNNotificationCategory(
            identifier: identifier,
            actions: [UNNotificationAction(identifier: action, title: title)],
            intentIdentifiers: []
        )
    }

    private static func category(of phase: SessionPhase) -> String {
        "next-\(phase.rawValue)"
    }
}
