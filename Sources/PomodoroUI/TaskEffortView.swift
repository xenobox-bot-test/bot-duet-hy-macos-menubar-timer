import PomodoroCore
import SwiftUI

struct TaskEffortView: View {
    @Environment(\.strings) private var strings
    @Environment(\.timeZone) private var timeZone
    let tracker: Tracker
    let now: Date

    var body: some View {
        if let task = tracker.activeTask, let effort = effort(of: task) {
            Text(effort.text(in: strings))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(strings("Counts the saved focus sessions of the chosen task"))
        }
    }

    private func effort(of task: TaskItem) -> TaskEffort? {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = timeZone
        return TaskEffort(of: task.id, in: tracker.data.sessions, now: now, calendar: calendar)
    }
}
