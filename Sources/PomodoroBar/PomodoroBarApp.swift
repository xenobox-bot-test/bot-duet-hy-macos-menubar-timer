import AppKit
import Carbon.HIToolbox
import PomodoroCore
import SwiftUI

@main
struct PomodoroBarApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            TimerPopover(controller: delegate.controller, tracker: delegate.tracker, settings: delegate.settings)
        } label: {
            MenuBarLabel(controller: delegate.controller)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = ConfigurationStore(defaults: .standard)
    lazy var controller = TimerController(configuration: settings.load())
    let tracker = Tracker(store: .applicationSupport())
    private let ticker = Ticker()
    private let notifier = SessionNotifier()
    private var toggleHotKey: GlobalHotKey?
    private var wakeObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
        controller.onCompletion = { [weak self] in self?.sessionEnded($0) }
        toggleHotKey = GlobalHotKey(
            keyCode: kVK_ANSI_P,
            modifiers: controlKey | optionKey | cmdKey,
            action: controller.toggle
        )
        notifier.requestAuthorization()
        ticker.start(action: controller.refresh)
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.controller.refresh() }
        }
    }

    private func sessionEnded(_ completion: PomodoroTimer.Completion) {
        tracker.record(completion)
        notifier.post(SessionAlert(
            completed: completion.phase,
            next: controller.timer.phase,
            taskTitle: tracker.activeTask?.title
        ))
    }
}

private struct MenuBarLabel: View {
    let controller: TimerController

    var body: some View {
        HStack {
            Image(systemName: controller.timer.phase.symbolName)
            Text(controller.remainingText).monospacedDigit()
        }
    }
}
