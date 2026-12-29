import Foundation
import PomodoroCore
import PomodoroUI
import UserNotifications

@MainActor
final class SessionNotifier: NSObject, UNUserNotificationCenterDelegate {
    var onStart: ((StartOffer) -> Void)?
    var onMoreTime: (() -> Void)?
    var onResume: (() -> Void)?
    var onPostpone: (() -> Void)?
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

    func post(_ alert: SessionAlert, playsSound: Bool) {
        let content = SessionNotification.content(for: alert, playsSound: playsSound)
        center?.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler(SessionNotification.presentation(of: notification.request.content))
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
        } else if SessionNotification.asksForMoreTime(action: response.actionIdentifier) {
            Task { @MainActor in onMoreTime?() }
        } else if SessionNotification.asksToResume(action: response.actionIdentifier) {
            Task { @MainActor in onResume?() }
        } else if SessionNotification.asksToPostpone(action: response.actionIdentifier) {
            Task { @MainActor in onPostpone?() }
        }
        completionHandler()
    }
}
