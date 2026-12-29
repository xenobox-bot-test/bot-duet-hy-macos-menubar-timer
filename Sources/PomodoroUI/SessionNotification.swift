import PomodoroCore
import UserNotifications

public enum SessionNotification {
    static let startAction = "start"
    static let moreTimeAction = "more-time"
    static let resumeAction = "resume"
    static let postponeAction = "postpone"
    private static let endingCategory = "focus-ending"
    private static let pausedCategory = "focus-paused"
    private static let breakStartedCategory = "break-started"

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
        } else if alert.offersPostponement {
            content.categoryIdentifier = breakStartedCategory
        }
        return content
    }

    public static func presentation(of content: UNNotificationContent) -> UNNotificationPresentationOptions {
        content.sound == nil ? [.banner] : [.banner, .sound]
    }

    public static func categories(in strings: Strings = .main) -> Set<UNNotificationCategory> {
        let minutes = AppModel.moreMinutes
        let postpone = UNNotificationAction(
            identifier: postponeAction,
            title: strings("\(TimerController.postponedMinutes) more minutes of focus")
        )
        let ending = UNNotificationAction(identifier: moreTimeAction, title: strings("Extend by \(minutes) minutes"))
        let resume = UNNotificationAction(identifier: resumeAction, title: strings("Resume focus"))
        return Set(SessionPhase.allCases.map { phase in
            let title = phase.isBreak ? strings("Start break") : strings("Start focus")
            let start = UNNotificationAction(identifier: startAction, title: title)
            return category(category(of: phase), phase.isBreak ? [start, postpone] : [start])
        } + [
            category(endingCategory, [ending]),
            category(pausedCategory, [resume]),
            category(breakStartedCategory, [postpone])
        ])
    }

    public static func asksForMoreTime(action: String) -> Bool {
        action == moreTimeAction
    }

    public static func asksToResume(action: String) -> Bool {
        action == resumeAction
    }

    public static func asksToPostpone(action: String) -> Bool {
        action == postponeAction
    }

    public static func acceptedOffer(action: String, userInfo: [AnyHashable: Any]) -> StartOffer? {
        action == startAction ? StartOffer(userInfo: userInfo) : nil
    }

    private static func category(_ identifier: String, _ actions: [UNNotificationAction]) -> UNNotificationCategory {
        UNNotificationCategory(identifier: identifier, actions: actions, intentIdentifiers: [])
    }

    private static func category(of phase: SessionPhase) -> String {
        "next-\(phase.rawValue)"
    }
}
