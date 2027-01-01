import AppKit
import OSLog
import PomodoroCore
import SwiftUI

struct OptionClick: ViewModifier {
    private static let log = Logger(subsystem: "PomodoroBar", category: "popover")

    @Environment(\.dismiss) private var dismiss
    let controller: TimerController
    let isOn: Bool
    let heldKeys: () -> NSEvent.ModifierFlags

    func body(content: Content) -> some View {
        content.onWindow(NSWindow.didBecomeKeyNotification) { window in
            let keys = heldKeys().intersection([.command, .control, .option, .shift])
            Self.log.notice("became key, held \(keys.rawValue)")
            guard isOn, keys == .option, !window.frame.contains(NSEvent.mouseLocation) else { return }
            window.alphaValue = 0
            controller.toggle()
            Task {
                dismiss()
                try? await Task.sleep(for: .milliseconds(300))
                window.alphaValue = 1
            }
        }
    }
}
