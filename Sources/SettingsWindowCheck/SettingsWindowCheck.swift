import AppKit
import ApplicationServices

struct CheckFailure: Error, CustomStringConvertible {
    let description: String
}

@main
@MainActor
struct SettingsWindowCheck {
    let app: NSRunningApplication
    var root: AXUIElement { AXUIElementCreateApplication(app.processIdentifier) }

    static func main() {
        do {
            try run()
        } catch {
            report("failed: \(error)")
            exit(1)
        }
    }

    private static func run() throws {
        guard
            let app = NSWorkspace.shared.runningApplications.first(where: { $0.localizedName == "PomodoroBar" })
        else { throw CheckFailure(description: "PomodoroBar is not running") }
        report("accessibility allowed: \(AXIsProcessTrusted()), events allowed: \(CGPreflightPostEventAccess())")
        let check = SettingsWindowCheck(app: app)
        switch CommandLine.arguments.last {
        case "open": try check.openFromPopover()
        case "close": try check.closeAndReopen()
        default: throw CheckFailure(description: "usage: SettingsWindowCheck open|close")
        }
    }

    private func openFromPopover() throws {
        NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }?.activate()
        _ = wait { frontApp == "Finder" }
        Self.report("front app before: \(frontApp)")
        try openPopover()
        let button = try require("Settings button") { find(in: root) { names($0).contains("Settings") } }
        try click(button)
        try expectSettingsWindow("after a click")
    }

    private func closeAndReopen() throws {
        try closeWithTheKeyboard()
        try openPopover()
        press(43, .maskCommand)
        try expectSettingsWindow("after Command-comma")
        try closeWithTheKeyboard()
    }

    private func closeWithTheKeyboard() throws {
        press(13, .maskCommand)
        try require("closed window") { settingsWindow == nil ? true : nil }
        guard !app.isTerminated, menuBarItem != nil else { throw CheckFailure(description: "the app left the menu bar") }
        Self.report("closed with Command-W, still in the menu bar")
    }

    private func openPopover() throws {
        guard !popoverIsOpen else { throw CheckFailure(description: "the popover is still open") }
        for attempt in 1...3 {
            try click(try require("menu bar item") { menuBarItem })
            if wait({ popoverIsOpen }) { return Self.report("popover opened with click \(attempt)") }
            Self.report("popover did not open, front app \(frontApp)")
        }
        throw CheckFailure(description: "no popover")
    }

    private var popoverIsOpen: Bool { find(in: root) { names($0).contains("Restart Cycle") } != nil }

    private func expectSettingsWindow(_ moment: String) throws {
        try require("settings window \(moment)") { settingsWindow }
        try require("settings window in front \(moment)") {
            frontApp == "PomodoroBar" && focusedWindowTitle == "Settings" && topWindowOwner == app.processIdentifier
                ? true : nil
        }
        Self.report("\(moment): front app \(frontApp), focused window \(focusedWindowTitle ?? "none")")
        Self.report("popover still open: \(popoverIsOpen)")
    }

    private var frontApp: String { NSWorkspace.shared.frontmostApplication?.localizedName ?? "none" }

    private var menuBarItem: AXUIElement? {
        let bar: AXUIElement? = attribute("AXExtrasMenuBar", of: root)
        return bar.flatMap { children($0).first }
    }

    private var settingsWindow: AXUIElement? {
        let windows: [AXUIElement] = attribute(kAXWindowsAttribute, of: root) ?? []
        return windows.first { attribute(kAXTitleAttribute, of: $0) == "Settings" }
    }

    private var focusedWindowTitle: String? {
        let window: AXUIElement? = attribute(kAXFocusedWindowAttribute, of: root)
        return window.flatMap { attribute(kAXTitleAttribute, of: $0) }
    }

    private var windowList: [[String: Any]] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        return CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
    }

    private var topWindowOwner: pid_t? {
        let top = windowList.first { $0[kCGWindowLayer as String] as? Int == 0 }
        return top?[kCGWindowOwnerPID as String] as? pid_t
    }

    private var windowsOnScreen: [String] {
        windowList
            .filter { $0[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier }
            .map { window in
                let bounds = (window[kCGWindowBounds as String] as? NSDictionary)
                    .flatMap { CGRect(dictionaryRepresentation: $0 as CFDictionary) } ?? .zero
                return "layer \(window[kCGWindowLayer as String] ?? "?") \(bounds)"
            }
    }

    private func attribute<Value>(_ name: String, of element: AXUIElement) -> Value? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, name as CFString, &value)
        return value as? Value
    }

    private func children(_ element: AXUIElement) -> [AXUIElement] {
        attribute(kAXChildrenAttribute, of: element) ?? []
    }

    private func role(_ element: AXUIElement) -> String? { attribute(kAXRoleAttribute, of: element) }

    private func names(_ element: AXUIElement) -> [String] {
        [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute].compactMap { attribute($0, of: element) }
    }

    private func find(in element: AXUIElement, where matches: (AXUIElement) -> Bool) -> AXUIElement? {
        if matches(element) { return element }
        for child in children(element) {
            if let found = find(in: child, where: matches) { return found }
        }
        return nil
    }

    private func outline(_ element: AXUIElement, depth: Int = 0) -> String {
        let line = String(repeating: "  ", count: depth) + "\(role(element) ?? "?") \(names(element))\n"
        return line + children(element).map { outline($0, depth: depth + 1) }.joined()
    }

    private func frame(of element: AXUIElement) -> CGRect? {
        var frame = CGRect.zero
        guard
            let position: AXValue = attribute(kAXPositionAttribute, of: element),
            let size: AXValue = attribute(kAXSizeAttribute, of: element),
            AXValueGetValue(position, .cgPoint, &frame.origin),
            AXValueGetValue(size, .cgSize, &frame.size)
        else { return nil }
        return frame
    }

    private func click(_ element: AXUIElement) throws {
        var last: CGRect?
        let steady = try require("steady position for \(names(element))") {
            let previous = last
            pause(0.2)
            last = frame(of: element)
            return last == previous ? last : nil
        }
        let point = CGPoint(x: steady.midX, y: steady.midY)
        Self.report("clicking \(names(element)) at \(point), app windows \(windowsOnScreen)")
        for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
            CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?
                .post(tap: .cghidEventTap)
            pause(0.1)
        }
    }

    private func press(_ key: CGKeyCode, _ flags: CGEventFlags) {
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: isDown)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
            pause(0.05)
        }
    }

    private func pause(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
    }

    private func wait(_ condition: () -> Bool) -> Bool {
        let deadline = Date(timeIntervalSinceNow: 5)
        while !condition() {
            guard Date() < deadline else { return false }
            pause(0.05)
        }
        return true
    }

    @discardableResult
    private func require<Value>(_ name: String, _ value: () -> Value?) throws -> Value {
        var found: Value?
        guard wait({ found = value(); return found != nil }), let found else {
            Self.report("front app \(frontApp), focused window \(focusedWindowTitle ?? "none")")
            Self.report("app windows \(windowsOnScreen)")
            children(root).filter { role($0) != kAXMenuBarRole }.forEach { print(outline($0)) }
            throw CheckFailure(description: "no \(name)")
        }
        return found
    }

    private static func report(_ message: String) {
        print("[settings window] \(message)")
        fflush(stdout)
    }
}
