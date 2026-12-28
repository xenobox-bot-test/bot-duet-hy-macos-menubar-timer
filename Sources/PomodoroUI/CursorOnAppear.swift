import AppKit
import SwiftUI

extension View {
    func takesCursorOnAppear() -> some View {
        background(CursorOnAppear().accessibilityHidden(true))
    }
}

private struct CursorOnAppear: NSViewRepresentable {
    func makeNSView(context: Context) -> CursorView { CursorView() }

    func updateNSView(_ view: CursorView, context: Context) {}
}

private final class CursorView: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        Task { [weak self] in
            var held = 0
            for _ in 0..<10 where held < 3 {
                guard let self else { return }
                held = self.holdsCursor() ? held + 1 : 0
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    private func holdsCursor() -> Bool {
        guard let window, let content = window.contentView else { return false }
        content.layoutSubtreeIfNeeded()
        let area = convert(bounds, to: nil)
        guard let field = Self.field(around: CGPoint(x: area.midX, y: area.midY), in: content) else { return false }
        if (window.firstResponder as? NSTextView)?.delegate === field { return true }
        window.makeFirstResponder(field)
        return false
    }

    private static func field(around point: CGPoint, in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable, field.convert(field.bounds, to: nil).contains(point) { return field }
        for subview in view.subviews {
            if let found = field(around: point, in: subview) { return found }
        }
        return nil
    }
}
