import PomodoroCore
import SwiftUI

public struct MenuBarLabel: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    let controller: TimerController
    let tracker: Tracker
    let preferences: AppPreferences

    public init(controller: TimerController, tracker: Tracker, preferences: AppPreferences) {
        self.controller = controller
        self.tracker = tracker
        self.preferences = preferences
    }

    private var phase: SessionPhase { controller.timer.phase }

    private var taskTitle: String? {
        phase == .focus && preferences.menuBarContent == .task ? tracker.activeTask?.title : nil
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
                taskTitle
            ]
                .compactMap { $0 }
                .joined(separator: ", ")
        )
        .accessibilityAddTraits(.isStaticText)
    }
}
