import Foundation

@MainActor
final class AppNapGuard {
    private var activity: NSObjectProtocol?

    func setActive(_ isActive: Bool) {
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = isActive
            ? ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep,
                reason: "A Pomodoro session is running"
            )
            : nil
    }
}
