import Foundation
import PomodoroCore
import PomodoroUI
import UserNotifications

@MainActor
final class SessionNotifier: NSObject, UNUserNotificationCenterDelegate {
    var onStart: ((StartOffer) -> Void)?
    private let center: UNUserNotificationCenter?

    override init() {
        center = Bundle.main.bundleIdentifier == nil ? nil : .current()
        super.init()
        center?.delegate = self
        center?.setNotificationCategories(SessionNotification.categories())
    }

    func requestAuthorization() {
        center?.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func post(_ alert: SessionAlert) {
        let content = SessionNotification.content(for: alert)
        center?.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let offer = SessionNotification.acceptedOffer(
            action: response.actionIdentifier,
            userInfo: response.notification.request.content.userInfo
        )
        if let offer {
            Task { @MainActor in onStart?(offer) }
        }
        completionHandler()
    }
}
