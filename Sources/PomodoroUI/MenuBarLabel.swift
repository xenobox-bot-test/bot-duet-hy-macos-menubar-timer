import PomodoroCore
import SwiftUI

public struct MenuBarLabel: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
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

    public var body: some View {
        HStack {
            Image(systemName: phase.symbolName)
            if let text = preferences.menuBarContent.text(timeLeft: controller.remainingText, taskTitle: taskTitle) {
                Text(text).monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            [phase.title(in: strings), controller.spokenRemaining(locale: locale), taskTitle]
                .compactMap { $0 }
                .joined(separator: ", ")
        )
        .accessibilityAddTraits(.isStaticText)
    }
}
