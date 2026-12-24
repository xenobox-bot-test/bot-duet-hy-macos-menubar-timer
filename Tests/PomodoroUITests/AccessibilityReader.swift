import AppKit
import SwiftUI

@MainActor
enum AccessibilityReader {
    static func read(_ name: String, _ view: some View) -> [String] {
        withElements(of: view) { host in
            let lines = describe(host)
            print("[voiceover] \(name): \(lines.joined(separator: " | "))")
            return lines
        }
    }

    static func increment(_ label: String, in view: some View) -> Bool {
        withElements(of: view) { host in
            find(label, in: host).flatMap { attribute("accessibilityPerformIncrement", of: $0) as? Bool } ?? false
        }
    }

    private static func withElements<Result>(of view: some View, _ body: (NSObject) -> Result) -> Result {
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

        return body(host)
    }

    private static func find(_ label: String, in element: NSObject) -> NSObject? {
        if attribute("accessibilityLabel", of: element) as? String == label { return element }
        for child in children(of: element) {
            if let match = find(label, in: child) { return match }
        }
        return nil
    }

    private static func describe(_ element: NSObject, depth: Int = 0) -> [String] {
        guard depth < 40 else { return [] }
        let label = ["accessibilityLabel", "accessibilityTitle"]
            .compactMap { attribute($0, of: element) as? String }
            .first { !$0.isEmpty }
        let value = ["accessibilityValueDescription", "accessibilityValue"]
            .compactMap { attribute($0, of: element) }
            .map { "\($0)" }
            .first { !$0.isEmpty }
        let role = attribute("accessibilityRole", of: element) as? String ?? "none"
        let text = [label, value].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
        let own = text.isEmpty ? [] : ["\(role.replacingOccurrences(of: "AX", with: "")): \(text)"]
        return own + children(of: element).flatMap { describe($0, depth: depth + 1) }
    }

    private static func children(of element: NSObject) -> [NSObject] {
        attribute("accessibilityChildren", of: element) as? [NSObject] ?? []
    }

    private static func attribute(_ name: String, of element: NSObject) -> Any? {
        element.responds(to: NSSelectorFromString(name)) ? element.value(forKey: name) : nil
    }
}
