import AppKit
import PomodoroCore
import PomodoroUI
import SwiftUI

@main
@MainActor
struct SpeedCheck {
    private static var now = Date(timeIntervalSinceReferenceDate: 820_000_000)
    private static let folder = FileManager.default.temporaryDirectory
        .appending(path: "SpeedCheck-\(UUID().uuidString)", directoryHint: .isDirectory)

    static func main() throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        defer { try? FileManager.default.removeItem(at: folder) }
        for sessions in [100, 10_000] {
            try measure(records(sessions: sessions, tasks: 300, open: 30), label: "\(sessions) sessions")
        }
        try measure(records(sessions: 10_000, tasks: 300, open: 300), label: "10000 sessions, 300 open tasks")
    }

    private static func records(sessions count: Int, tasks: Int, open: Int) -> TrackerData {
        let tasks = (0..<tasks).map { TaskItem(title: "Task number \($0)", isDone: $0 >= open, completedFocuses: $0) }
        let sessions = (0..<count).reversed().map { index in
            SessionRecord(
                phase: index.isMultiple(of: 2) ? .focus : .shortBreak,
                duration: index.isMultiple(of: 2) ? 1500 : 300,
                endedAt: now - Double(index / 16) * 86_400 - Double(index % 16) * 900,
                taskID: index.isMultiple(of: 2) ? tasks[index % tasks.count].id : nil,
                timeZoneIdentifier: "Asia/Seoul"
            )
        }
        return TrackerData(tasks: tasks, activeTaskID: tasks[0].id, sessions: sessions)
    }

    private static func measure(_ data: TrackerData, label: String) throws {
        let store = TrackerStore(fileURL: folder.appending(path: "\(UUID().uuidString)/tracker.json"))
        try report(label, "save") { try store.save(data) }
        let size = try Data(contentsOf: store.fileURL).count
        print("[speed] \(label), file: \(size / 1024) KB")
        try report(label, "load") { _ = try store.load() }
        report(label, "today") { _ = DailyStatistics(sessions: data.sessions, day: now) }
        report(label, "days in a row") { _ = FocusStreak.days(in: data.sessions, endingAt: now) }
        report(label, "best day") { _ = BestDay(sessions: data.sessions) }
        report(label, "longest streak") { _ = FocusStreak.longest(in: data.sessions) }
        report(label, "turn the log to an earlier day") {
            let day = SessionLogDays.previous(before: nil, in: data.sessions) ?? now
            _ = SessionLogDays.previous(before: day, in: data.sessions)
            _ = SessionLogDays.indices(on: day, in: data.sessions)
        }
        let noted = TrackerData(tasks: data.tasks, sessions: data.sessions.map {
            SessionRecord(phase: $0.phase, duration: $0.duration, endedAt: $0.endedAt, taskID: $0.taskID, note: "Checked the numbers")
        })
        report(label, "find sessions") { _ = SessionSearch("numbers budget", in: noted) }
        report(label, "week chart") {
            _ = StatisticsPages.count(for: data.sessions, endingAt: now)
            _ = StatisticsPages.statistics(onPage: 0, endingAt: now, sessions: data.sessions)
        }
        report(label, "focus hours") { _ = FocusHours(sessions: data.sessions, from: now - 84 * 24 * 3600, to: now) }
        report(label, "12 weeks") { _ = FocusCalendar.statistics(endingAt: now, sessions: data.sessions) }
        report(label, "focus by task, 30 days") { _ = TaskFocus.breakdown(of: data, days: 30, endingAt: now) }
        report(label, "csv, all") { _ = SessionCSV.fileContents(from: data) }

        let tracker = Tracker(store: store)
        report(label, "finish a session") {
            tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: now))
        }
        report(label, "check a task done and back") {
            tracker.toggleDone(data.tasks[1].id)
            tracker.toggleDone(data.tasks[1].id)
        }

        let start = now
        let controller = TimerController(timeSource: TimeSource(
            date: { now },
            uptime: { now.timeIntervalSince(start) }
        ))
        let goal = DailyGoal(defaults: UserDefaults(suiteName: "SpeedCheck")!)
        report(label, "draw the popover", times: 5) {
            let host = NSHostingView(rootView: popover(controller, tracker, goal))
            host.frame.size = host.fittingSize
            host.layoutSubtreeIfNeeded()
        }

        let host = NSHostingView(rootView: popover(controller, tracker, goal))
        host.frame.size = host.fittingSize
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
        controller.toggle()
        let ticks = 20
        let before = clock()
        for _ in 0..<ticks {
            now += 1
            controller.refresh()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }
        let perTick = Double(clock() - before) / Double(CLOCKS_PER_SEC) / Double(ticks) * 1000
        print("[speed] \(label), one second of the open popover: \(String(format: "%.2f", perTick)) ms of CPU")
        window.close()
        now = start
    }

    private static func popover(_ controller: TimerController, _ tracker: Tracker, _ goal: DailyGoal) -> TimerPopover {
        TimerPopover(controller: controller, tracker: tracker, goal: goal, maxHeight: 900, openSettings: {})
    }

    private static func report(_ label: String, _ name: String, times: Int = 11, _ work: () throws -> Void) rethrows {
        var results: [Double] = []
        for _ in 0..<times {
            let start = DispatchTime.now().uptimeNanoseconds
            try work()
            results.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
        }
        results.sort()
        let median = String(format: "%.2f", results[times / 2])
        let slowest = String(format: "%.2f", results[times - 1])
        print("[speed] \(label), \(name): \(median) ms, slowest \(slowest) ms")
    }
}
