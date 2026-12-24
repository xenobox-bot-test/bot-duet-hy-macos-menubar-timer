import AppKit
import PomodoroCore
import SwiftUI

@main
struct PomodoroBarApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            TimerPopover(controller: delegate.controller, tracker: delegate.tracker)
        } label: {
            MenuBarLabel(controller: delegate.controller)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = TimerController()
    let tracker = Tracker(store: .applicationSupport())
    private let ticker = Ticker()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
        controller.onCompletion = tracker.record
        ticker.start(action: controller.refresh)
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
