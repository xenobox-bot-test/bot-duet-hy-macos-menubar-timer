import AppKit
import PomodoroCore

@MainActor
public final class TaskService: NSObject {
    private let tracker: Tracker

    public init(tracker: Tracker) {
        self.tracker = tracker
    }

    public func start() {
        NSApplication.shared.servicesProvider = self
        NSUpdateDynamicServices()
    }

    @objc(addTasks:userData:error:)
    func addTasks(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>?) {
        let tasks = DroppedTasks.tasks(on: pasteboard)
        guard !tasks.isEmpty else {
            let strings = Strings.main
            error?.pointee = strings("There is no text to add") as NSString
            return
        }
        tracker.addTasks(tasks)
    }
}
