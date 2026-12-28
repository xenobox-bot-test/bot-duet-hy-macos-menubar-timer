import PomodoroCore
import SwiftUI

public struct MenuBarLabel: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    let controller: TimerController
    let tracker: Tracker
    let preferences: AppPreferences
    let goal: DailyGoal?

    public init(controller: TimerController, tracker: Tracker, preferences: AppPreferences, goal: DailyGoal? = nil) {
        self.controller = controller
        self.tracker = tracker
        self.preferences = preferences
        self.goal = goal
    }

    private var phase: SessionPhase { controller.timer.phase }

    private var taskTitle: String? {
        phase == .focus && preferences.menuBarContent == .task ? tracker.activeTask?.title : nil
    }

    private var today: DailyStatistics? {
        guard preferences.menuBarContent == .today else { return nil }
        return DailyStatistics(sessions: tracker.data.sessions, day: controller.now)
    }

    private func count(of day: DailyStatistics) -> String {
        goal?.progress(on: day).map { "\($0.completed)/\($0.target)" } ?? "\(day.focusCount)"
    }

    private func spokenCount(of day: DailyStatistics) -> String {
        "\(strings("Today")) \(goal?.progress(on: day)?.summary(in: strings) ?? day.summary(in: strings))"
    }

    var symbolName: String { controller.timer.isPaused ? "pause.circle" : phase.symbolName }

    private var showsProgress: Bool {
        preferences.menuBarContent == .icon && controller.timer.status != .idle
    }

    private var minutesLeft: String {
        let minutes = controller.minutesLeft
        return strings("\(minutes) min")
    }

    private var endTime: String? {
        controller.timer.endsAt.map { end in
            let time = end.formatted(
                Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: timeZone)
            )
            return strings("Until \(time)")
        }
    }

    private var text: String? {
        preferences.menuBarContent.text(
            timeLeft: controller.remainingText,
            minutesLeft: minutesLeft,
            endTime: endTime,
            today: today.map(count),
            taskTitle: taskTitle
        )
    }

    private var icon: Image {
        guard showsProgress else { return Image(systemName: symbolName) }
        return Image(nsImage: ProgressRing.image(
            progress: controller.progress,
            center: ProgressRing.center(for: controller.timer)
        ))
    }

    public var body: some View {
        HStack {
            icon
            if let text {
                Text(text).monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            [
                phase.title(in: strings),
                controller.timer.isPaused ? strings("Paused") : nil,
                controller.spokenRemaining(locale: locale),
                today.map(spokenCount),
                taskTitle
            ]
                .compactMap { $0 }
                .joined(separator: ", ")
        )
        .accessibilityAddTraits(.isStaticText)
    }
}
