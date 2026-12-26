import Foundation

@MainActor
final class ActivityGuard {
    private let options: ProcessInfo.ActivityOptions
    private let reason: String
    private var activity: NSObjectProtocol?

    init(_ options: ProcessInfo.ActivityOptions, reason: String) {
        self.options = options
        self.reason = reason
    }

    func setActive(_ isActive: Bool) {
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = isActive ? ProcessInfo.processInfo.beginActivity(options: options, reason: reason) : nil
    }
}
