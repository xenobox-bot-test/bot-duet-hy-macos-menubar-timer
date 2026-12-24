import AppKit
import SwiftUI

@MainActor
enum AccessibilityReader {
    static func read(_ name: String, _ view: some View) -> [String] {
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))

        let lines = describe(host)
        print("[voiceover] \(name): \(lines.joined(separator: " | "))")
        return lines
    }

    private static func describe(_ element: Any, depth: Int = 0) -> [String] {
        guard depth < 40, let element = element as? any NSAccessibilityProtocol else { return [] }
        let label = [element.accessibilityLabel(), element.accessibilityTitle()]
            .compactMap { $0 }.first { !$0.isEmpty }
        let value = element.accessibilityValue().map { "\($0)" }
        let role = element.accessibilityRole()?.rawValue ?? "none"
        let text = [label, value].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
        let own = text.isEmpty ? [] : ["\(role.replacingOccurrences(of: "AX", with: "")): \(text)"]
        return own + (element.accessibilityChildren() ?? []).flatMap { describe($0, depth: depth + 1) }
    }
}
