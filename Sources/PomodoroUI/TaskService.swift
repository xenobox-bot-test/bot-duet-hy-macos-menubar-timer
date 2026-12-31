import AppKit
import PomodoroCore

@MainActor
public final class TaskService: NSObject {
    private let tracker: Tracker
    private var appInUse: NSRunningApplication?
    private var activationObserver: NSObjectProtocol?

    public init(tracker: Tracker) {
        self.tracker = tracker
    }

    public func start() {
        NSApplication.shared.servicesProvider = self
        NSUpdateDynamicServices()
        remember(NSWorkspace.shared.frontmostApplication)
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.remember(app) }
        }
    }

    private func remember(_ app: NSRunningApplication?) {
        if let app, app != NSRunningApplication.current { appInUse = app }
    }

    private func returnToTheAppInUse() async {
        guard let appInUse else { return }
        for _ in 0..<20 {
            if NSApplication.shared.isActive {
                NSApplication.shared.yieldActivation(to: appInUse)
                appInUse.activate()
                return
            }
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    @objc(addTasks:userData:error:)
    func addTasks(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>?) {
        Task { await returnToTheAppInUse() }
        let tasks = DroppedTasks.tasks(on: pasteboard)
        guard !tasks.isEmpty else {
            let strings = Strings.main
            error?.pointee = strings("There is no text to add") as NSString
            return
        }
        tracker.addTasks(tasks)
    }
}
