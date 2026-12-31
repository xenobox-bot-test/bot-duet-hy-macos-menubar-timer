import AppKit
import SwiftUI

extension View {
    func onWindow(_ name: Notification.Name, perform action: @escaping (NSWindow) -> Void) -> some View {
        background(WindowReader(name: name, action: action).accessibilityHidden(true))
    }

    func onWindowHidden(perform action: @escaping () -> Void) -> some View {
        onWindow(NSWindow.didChangeOcclusionStateNotification) { window in
            if !window.occlusionState.contains(.visible) { action() }
        }
    }
}

private struct WindowReader: NSViewRepresentable {
    let name: Notification.Name
    let action: (NSWindow) -> Void

    func makeNSView(context: Context) -> WindowReaderView { WindowReaderView(name: name) }

    func updateNSView(_ view: WindowReaderView, context: Context) {
        view.action = action
    }
}

private final class WindowReaderView: NSView {
    var action: (NSWindow) -> Void = { _ in }
    private let name: Notification.Name

    init(name: Notification.Name) {
        self.name = name
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self, name: name, object: nil)
        guard let window else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(report), name: name, object: window)
    }

    @objc private func report() {
        if let window { action(window) }
    }
}
