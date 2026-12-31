import AppKit
import SwiftUI

extension View {
    func onWindowHidden(perform action: @escaping () -> Void) -> some View {
        background(WindowHiddenReader(action: action).accessibilityHidden(true))
    }
}

private struct WindowHiddenReader: NSViewRepresentable {
    let action: () -> Void

    func makeNSView(context: Context) -> WindowHiddenView { WindowHiddenView() }

    func updateNSView(_ view: WindowHiddenView, context: Context) {
        view.action = action
    }
}

private final class WindowHiddenView: NSView {
    var action: () -> Void = {}

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let name = NSWindow.didChangeOcclusionStateNotification
        NotificationCenter.default.removeObserver(self, name: name, object: nil)
        guard let window else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(visibilityChanged), name: name, object: window)
    }

    @objc private func visibilityChanged() {
        guard let window, !window.occlusionState.contains(.visible) else { return }
        action()
    }
}
