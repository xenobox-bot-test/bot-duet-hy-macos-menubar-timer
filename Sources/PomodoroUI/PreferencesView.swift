import PomodoroCore
import SwiftUI

struct PreferencesView: View {
    @Environment(\.strings) private var strings
    private let preferences: AppPreferences
    @State private var showsMoreAlerts: Bool

    init(preferences: AppPreferences, showsMoreAlerts: Bool = false) {
        self.preferences = preferences
        _showsMoreAlerts = State(initialValue: showsMoreAlerts)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            menuBarPicker
            Toggle(strings("Keep a small timer on screen"), isOn: Binding(
                get: { preferences.showsFloatingTimer },
                set: { preferences.setShowsFloatingTimer($0) }
            ))
            .help(strings("Stays on top of other windows. Drag it anywhere."))
            Toggle(strings("Play a sound with alerts"), isOn: Binding(
                get: { preferences.playsAlertSound },
                set: { preferences.setPlaysAlertSound($0) }
            ))
            moreAlerts
            Toggle(strings("Pause focus when the screen locks"), isOn: Binding(
                get: { preferences.pausesWhenLocked },
                set: { preferences.setPausesWhenLocked($0) }
            ))
            .help(strings("Breaks keep running"))
            Toggle(strings("Keep the screen on during focus"), isOn: Binding(
                get: { preferences.keepsScreenOn },
                set: { preferences.setKeepsScreenOn($0) }
            ))
            .help(strings("During breaks the screen turns off as usual"))
            Toggle(strings("Cover the screen during breaks"), isOn: Binding(
                get: { preferences.coversScreenOnBreaks },
                set: { preferences.setCoversScreenOnBreaks($0) }
            ))
            .help(strings("Escape hides it and the break goes on"))
            Toggle(strings("Keep the streak over weekends"), isOn: Binding(
                get: { preferences.keepsStreakOverWeekends },
                set: { preferences.setKeepsStreakOverWeekends($0) }
            ))
            .help(strings("Weekend days with focus still count"))
            Toggle(globalShortcutTitle, isOn: Binding(
                get: { preferences.usesGlobalShortcut },
                set: { preferences.setUsesGlobalShortcut($0) }
            ))
            .help(strings("The first starts and pauses, the second adds a task"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var globalShortcutTitle: String {
        let timer = preferences.keys(for: .timer).text
        let task = preferences.keys(for: .task).text
        return strings("Use \(timer) and \(task) in any app")
    }

    private var moreAlertsTitle: String {
        let count = [
            preferences.warnsBeforeEnd,
            preferences.remindsAfterBreak,
            preferences.remindsWhenPaused,
            preferences.remindsOfDueTasks,
            preferences.sumsUpTheDay
        ].filter { $0 }.count
        return count == 0 ? strings("More alerts") : strings("More alerts: \(count) on")
    }

    private var moreAlerts: some View {
        FoldingSection(title: moreAlertsTitle, isOpen: $showsMoreAlerts) {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(strings("Alert 1 minute before focus ends"), isOn: Binding(
                    get: { preferences.warnsBeforeEnd },
                    set: { preferences.setWarnsBeforeEnd($0) }
                ))
                Toggle(strings("Remind me 5 minutes after a break"), isOn: Binding(
                    get: { preferences.remindsAfterBreak },
                    set: { preferences.setRemindsAfterBreak($0) }
                ))
                .help(strings("Only if focus has not started"))
                Toggle(strings("Remind me after a 10-minute pause"), isOn: Binding(
                    get: { preferences.remindsWhenPaused },
                    set: { preferences.setRemindsWhenPaused($0) }
                ))
                .help(strings("Once for each pause"))
                Toggle(strings("Remind me at 9 AM of tasks due"), isOn: Binding(
                    get: { preferences.remindsOfDueTasks },
                    set: { preferences.setRemindsOfDueTasks($0) }
                ))
                .help(strings("Once a day, for tasks due today or overdue"))
                Toggle(strings("Sum up the day at 6 PM"), isOn: Binding(
                    get: { preferences.sumsUpTheDay },
                    set: { preferences.setSumsUpTheDay($0) }
                ))
                .help(strings("Only on days with focus, and not during a session"))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)
        }
    }

    private var menuBarPicker: some View {
        Picker(strings("Menu bar"), selection: Binding(
            get: { preferences.menuBarContent },
            set: { preferences.setMenuBarContent($0) }
        )) {
            ForEach(MenuBarContent.allCases, id: \.self) { content in
                Text(name(of: content)).tag(content)
            }
        }
        .pickerStyle(.menu)
    }

    private func name(of content: MenuBarContent) -> String {
        switch content {
        case .icon: return strings("Icon only")
        case .minutesLeft: return strings("Icon and minutes left")
        case .timeLeft: return strings("Icon and time left")
        case .endTime: return strings("Icon and end time")
        case .today: return strings("Icon, time left, and today")
        case .task: return strings("Icon, time left, and task")
        }
    }
}
