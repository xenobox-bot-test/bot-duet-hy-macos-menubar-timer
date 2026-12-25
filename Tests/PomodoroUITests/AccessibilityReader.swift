import AppKit
import SwiftUI
import XCTest

private final class ClickableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var isKeyWindow: Bool { true }
}

@MainActor
enum AccessibilityReader {
    static func read(_ name: String, _ view: some View) -> [String] {
        withElements(of: view) { host in
            let lines = describe(host)
            print("[voiceover] \(name): \(lines.joined(separator: " | "))")
            return lines
        }
    }

    enum Step {
        case press(String)
        case click(String)
        case key(Int, Int, NSEvent.ModifierFlags)
    }

    static func read(_ name: String, _ view: some View, after steps: [Step]) -> [String] {
        withElements(of: view) { host in
            for step in steps {
                switch step {
                case .press(let label):
                    let button = find(label, in: host)
                    XCTAssertNotNil(button, "\(label) is not there")
                    _ = button.flatMap { attribute("accessibilityPerformPress", of: $0) }
                case .click(let label):
                    click(find(label, in: host), in: host)
                case .key(let key, let character, let modifiers):
                    _ = send(key, character, modifiers, to: host)
                }
                Settling.wait(name, isReady: { !$0.isEmpty }) { describe(host) }
            }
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

    static func actions(on label: String, in view: some View) -> [NSAccessibilityCustomAction] {
        withElements(of: view) { host in
            find(label, in: host)
                .flatMap { attribute("accessibilityCustomActions", of: $0) as? [NSAccessibilityCustomAction] } ?? []
        }
    }

    static func perform(_ name: String, on label: String, in view: some View) -> Bool {
        withElements(of: view) { host in
            let actions = find(label, in: host)
                .flatMap { attribute("accessibilityCustomActions", of: $0) as? [NSAccessibilityCustomAction] } ?? []
            guard let action = actions.first(where: { $0.name == name }) else { return false }
            if let handler = action.handler { return handler() }
            guard let target = action.target as? NSObject, let selector = action.selector else { return false }
            target.perform(selector, with: action)
            return true
        }
    }

    static func press(_ key: Int, _ character: Int, _ modifiers: NSEvent.ModifierFlags, in view: some View) -> Bool {
        withElements(of: view) { send(key, character, modifiers, to: $0) }
    }

    private static func click(_ element: NSObject?, in host: NSObject) {
        guard
            let frame = element.flatMap({ attribute("accessibilityFrame", of: $0) as? NSValue })?.rectValue,
            let window = (host as? NSView)?.window
        else { return XCTFail("there is nothing to click") }
        let point = window.convertPoint(fromScreen: CGPoint(x: frame.midX, y: frame.midY))
        print("[click] \(frame) in \(window.frame) at \(point)")
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type,
                location: point,
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            )
            if let event { window.sendEvent(event) }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
    }

    private static func send(
        _ key: Int,
        _ character: Int,
        _ modifiers: NSEvent.ModifierFlags,
        to host: NSObject
    ) -> Bool {
        guard
            let window = (host as? NSView)?.window,
            let characters = UnicodeScalar(UInt32(character)).map({ String(Character($0)) }),
            let event = NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: modifiers,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                characters: characters,
                charactersIgnoringModifiers: characters,
                isARepeat: false,
                keyCode: UInt16(key)
            )
        else { return false }
        return window.performKeyEquivalent(with: event)
    }

    private static func withElements<Result>(of view: some View, _ body: (NSObject) -> Result) -> Result {
        NSApplication.shared.accessibilitySetValue(
            true,
            forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface")
        )
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        let window = ClickableWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        _ = children(of: host)
        Settling.wait("accessibility", isReady: { !$0.isEmpty }) { describe(host) }
        return body(host)
    }

    private static func find(_ label: String, in element: NSObject) -> NSObject? {
        if name(of: element) == label { return element }
        for child in children(of: element) {
            if let match = find(label, in: child) { return match }
        }
        return nil
    }

    private static func describe(_ element: NSObject, depth: Int = 0) -> [String] {
        guard depth < 40 else { return [] }
        let label = name(of: element)
        let value = ["accessibilityValueDescription", "accessibilityValue"]
            .compactMap { attribute($0, of: element) }
            .map { "\($0)" }
            .first { !$0.isEmpty }
        let role = attribute("accessibilityRole", of: element) as? String ?? "none"
        let text = [label, value].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
        let own = text.isEmpty ? [] : ["\(role.replacingOccurrences(of: "AX", with: "")): \(text)"]
        return own + children(of: element).flatMap { describe($0, depth: depth + 1) }
    }

    private static func name(of element: NSObject) -> String? {
        ["accessibilityLabel", "accessibilityTitle"]
            .compactMap { attribute($0, of: element) as? String }
            .first { !$0.isEmpty }
    }

    private static func children(of element: NSObject) -> [NSObject] {
        attribute("accessibilityChildren", of: element) as? [NSObject] ?? []
    }

    private static func attribute(_ name: String, of element: NSObject) -> Any? {
        element.responds(to: NSSelectorFromString(name)) ? element.value(forKey: name) : nil
    }
}
