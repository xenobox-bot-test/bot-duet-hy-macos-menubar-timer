import AppKit
import PomodoroCore
import PomodoroUI
import SwiftUI

@main
struct PomodoroBarApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            TimerPopover(
                controller: delegate.model.controller,
                tracker: delegate.model.tracker,
                goal: delegate.goal,
                preferences: delegate.preferences,
                place: .popover(openWindow: delegate.timerWindow.open),
                openSettings: delegate.settingsWindow.open
            )
        } label: {
            MenuBarLabel(
                controller: delegate.model.controller,
                tracker: delegate.model.tracker,
                preferences: delegate.preferences,
                goal: delegate.goal
            )
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = ConfigurationStore(defaults: .standard)
    let goal = DailyGoal(defaults: .standard)
    let loginItem = LoginItem(service: .mainApp())
    let preferences = AppPreferences(defaults: .standard)
    let focusShortcuts = FocusShortcuts(app: .system, defaults: .standard)
    private let timerState = TimerStateStore(defaults: .standard)
    lazy var model = AppModel(
        controller: TimerController(configuration: settings.load(), savedTimer: timerState.load()),
        tracker: Tracker(store: .applicationSupport()),
        saveTimer: timerState.save,
        postAlert: { [notifier, preferences] in notifier.post($0, playsSound: preferences.playsAlertSound) },
        setKeepAwake: napGuard.setActive,
        warnsBeforeEnd: { [preferences] in preferences.warnsBeforeEnd },
        remindsAfterBreak: { [preferences] in preferences.remindsAfterBreak },
        remindsWhenPaused: { [preferences] in preferences.remindsWhenPaused },
        dailyGoal: { [goal] in goal.target },
        keepsScreenOn: { [preferences] in preferences.keepsScreenOn },
        setScreenOn: screenGuard.setActive,
        idleTime: {
            CGEventType(rawValue: ~0).map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) } ?? 0
        },
        dueReminder: DueReminder(defaults: .standard, isOn: { [preferences] in preferences.remindsOfDueTasks }),
        daySummary: DaySummary(defaults: .standard, isOn: { [preferences] in preferences.sumsUpTheDay })
    )
    lazy var backup = BackupManager(
        controller: model.controller,
        tracker: model.tracker,
        configurationStore: settings,
        goal: goal,
        preferences: preferences,
        folder: TrackerStore.applicationSupport().fileURL.deletingLastPathComponent()
    )
    lazy var timerWindow = AppWindow(
        TimerPopover(
            controller: model.controller,
            tracker: model.tracker,
            goal: goal,
            preferences: preferences,
            place: .window,
            openSettings: { [weak self] in self?.settingsWindow.open() }
        ),
        title: "PomodoroBar",
        frameName: "TimerWindow"
    )
    lazy var settingsWindow = AppWindow.settings(SettingsView(
        controller: model.controller,
        configurationStore: settings,
        preferences: preferences,
        shortcuts: focusShortcuts,
        loginItem: loginItem,
        backup: backup
    ))
    lazy var floatingTimer = FloatingTimer(FloatingTimerView(
        controller: model.controller,
        tracker: model.tracker,
        preferences: preferences
    ))
    private let ticker = Ticker()
    private let notifier = SessionNotifier()
    private let napGuard = ActivityGuard(.userInitiatedAllowingIdleSystemSleep, reason: "A Pomodoro session is running")
    private let screenGuard = ActivityGuard(.idleDisplaySleepDisabled, reason: "Keeping the screen on during focus")
    private lazy var breakScreen = BreakScreen(
        controller: model.controller,
        tracker: model.tracker,
        summary: { [model, goal] in
            BreakSummary(tracker: model.tracker, goal: goal, now: model.controller.now, in: $0)
        },
        finishStep: { [model] in model.tracker.finishNextStep() },
        isOn: { [preferences] in preferences.coversScreenOnBreaks }
    )
    private lazy var focusSound = FocusSound(
        controller: model.controller,
        isOn: { [preferences] in preferences.playsFocusSound },
        level: { [preferences] in preferences.focusSoundLevel }
    )
    private lazy var menuBarMenu = MenuBarMenu(
        controller: model.controller,
        tracker: model.tracker,
        goal: goal,
        addTask: { [weak self] in self?.quickEntry.show() },
        openWindow: { [weak self] in self?.timerWindow.open() },
        openSettings: { [weak self] in self?.settingsWindow.open() }
    )
    private lazy var quickEntry = QuickEntry(tracker: model.tracker, controller: model.controller)
    private lazy var taskService = TaskService(tracker: model.tracker)
    private var hotKeys: [GlobalHotKey] = []
    private var wakeObserver: NSObjectProtocol?
    private var lockObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
        useHotKeys(preferences.usesGlobalShortcut)
        preferences.onGlobalShortcutChange = { [weak self] in self?.useHotKeys($0) }
        floatingTimer.setVisible(preferences.showsFloatingTimer)
        preferences.onFloatingTimerChange = { [weak self] in self?.floatingTimer.setVisible($0) }
        preferences.onFloatingTimerSizeChange = { [weak self] in
            self?.floatingTimer.resize(to: FloatingTimerView.size(isLarge: $0))
        }
        notifier.onStart = { [weak self] in self?.model.accept($0) }
        notifier.onMoreTime = { [weak self] in self?.model.addMoreTime() }
        notifier.onResume = { [weak self] in self?.model.resumeFocus() }
        notifier.onPostpone = { [weak self] in self?.model.controller.postponeBreak() }
        notifier.requestAuthorization()
        menuBarMenu.start()
        taskService.start()
        ticker.start { [weak self] in
            self?.model.tick()
            self?.breakScreen.update()
            self?.focusSound.update()
            self?.updateShortcuts()
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.controller.refresh() }
        }
        lockObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.preferences.pausesWhenLocked else { return }
                self.model.controller.pauseFocus()
            }
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach(model.open)
    }

    private func updateShortcuts() {
        let timer = model.controller.timer
        focusShortcuts.update(isFocusing: timer.phase == .focus && timer.isRunning)
    }

    private func useHotKeys(_ isOn: Bool) {
        hotKeys = []
        guard isOn else { return }
        hotKeys = [hotKey(.timer, action: model.controller.toggle), hotKey(.task, action: quickEntry.toggle)]
    }

    private func hotKey(_ shortcut: GlobalShortcut, action: @escaping @MainActor () -> Void) -> GlobalHotKey {
        let keys = preferences.keys(for: shortcut)
        return GlobalHotKey(keyCode: keys.keyCode, modifiers: keys.modifiers.rawValue, action: action)
    }

    func applicationWillTerminate(_ notification: Notification) {
        focusShortcuts.stopBeforeQuitting()
        model.tracker.saveBeforeQuitting()
    }
}
