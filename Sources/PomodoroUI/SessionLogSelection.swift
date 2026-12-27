import Foundation
import Observation
import PomodoroCore

@MainActor
@Observable
final class SessionLogSelection {
    var day: Date?
    var task: TaskFocus.ID?
    var query = ""
    var isOpen = false
    private(set) var timesOpened = 0

    func open(_ day: Date) {
        self.day = day
        task = nil
        show()
    }

    func open(_ task: TaskFocus.ID) {
        self.task = task
        day = nil
        show()
    }

    private func show() {
        query = ""
        isOpen = true
        timesOpened += 1
    }
}
