import AppKit
import PomodoroCore
import SwiftUI

@main
struct PomodoroBarApp: App {
    private let timer = PomodoroTimer()

    var body: some Scene {
        MenuBarExtra("Pomodoro", systemImage: "timer") {
            Text("Focus \(Int(timer.remaining(at: .now) / 60)) min")
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
    }
}
