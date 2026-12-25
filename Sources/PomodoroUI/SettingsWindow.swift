import AppKit
import PomodoroCore
import SwiftUI

@MainActor
public final class SettingsWindow {
    private let title: String
    private let makeContent: () -> NSViewController
    private(set) lazy var window = makeWindow()

    public init(_ content: some View, strings: Strings = .main) {
        title = strings("Settings")
        makeContent = { NSHostingController(rootView: content) }
    }

    public func open() {
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let content = makeContent()
        let window = ClosableWindow(
            contentRect: NSRect(origin: .zero, size: content.view.fittingSize),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: true
        )
        window.contentViewController = content
        window.setContentSize(content.view.fittingSize)
        window.title = title
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}

private final class ClosableWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if super.performKeyEquivalent(with: event) { return true }
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard modifiers == .command, event.charactersIgnoringModifiers == "w" else { return false }
        performClose(nil)
        return true
    }
}
