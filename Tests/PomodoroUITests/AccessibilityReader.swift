import AppKit
import SwiftUI

@MainActor
enum AccessibilityReader {
    static func read(_ name: String, _ view: some View) -> [String] {
        NSApplication.shared.accessibilitySetValue(
            true,
            forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface")
        )
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        _ = children(of: host)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))

        let lines = describe(host)
        print("[voiceover] \(name): \(lines.joined(separator: " | "))")
        if lines.isEmpty {
            print("[voiceover] \(name) elements: \(outline(of: host))")
        }
        return lines
    }

    private static func describe(_ element: NSObject, depth: Int = 0) -> [String] {
        guard depth < 40 else { return [] }
        let label = ["accessibilityLabel", "accessibilityTitle"]
            .compactMap { attribute($0, of: element) as? String }
            .first { !$0.isEmpty }
        let value = attribute("accessibilityValue", of: element).map { "\($0)" }
        let role = attribute("accessibilityRole", of: element) as? String ?? "none"
        let text = [label, value].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
        let own = text.isEmpty ? [] : ["\(role.replacingOccurrences(of: "AX", with: "")): \(text)"]
        return own + children(of: element).flatMap { describe($0, depth: depth + 1) }
    }

    private static func outline(of element: NSObject, depth: Int = 0) -> String {
        let inner = depth < 6 ? children(of: element).map { outline(of: $0, depth: depth + 1) } : []
        let role = attribute("accessibilityRole", of: element) as? String ?? "none"
        return "\(type(of: element)) \(role) [\(inner.joined(separator: ", "))]"
    }

    private static func children(of element: NSObject) -> [NSObject] {
        attribute("accessibilityChildren", of: element) as? [NSObject] ?? []
    }

    private static func attribute(_ name: String, of element: NSObject) -> Any? {
        element.responds(to: NSSelectorFromString(name)) ? element.value(forKey: name) : nil
    }
}
