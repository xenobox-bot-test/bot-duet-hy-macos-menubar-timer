import AppKit
import PomodoroCore
import SwiftUI

@MainActor
public final class AppWindow {
    private let title: String
    private let frameName: String?
    private let makeContent: () -> NSViewController
    private(set) lazy var window = makeWindow()

    public init(_ content: some View, title: String, frameName: String? = nil) {
        self.title = title
        self.frameName = frameName
        makeContent = { NSHostingController(rootView: content) }
    }

    public static func settings(_ content: some View, strings: Strings = .main) -> AppWindow {
        AppWindow(content, title: strings("Settings"))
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
        if let frameName {
            if window.setFrameUsingName(frameName) { window.setContentSize(content.view.fittingSize) }
            window.setFrameAutosaveName(frameName)
        }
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
