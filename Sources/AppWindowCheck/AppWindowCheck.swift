import AppKit
import ApplicationServices
import IOKit.pwr_mgt
import PomodoroCore

struct CheckFailure: Error, CustomStringConvertible {
    let description: String
}

@main
@MainActor
struct AppWindowCheck {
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
        guard let app = runningApp() else { throw CheckFailure(description: "PomodoroBar is not running") }
        report("accessibility allowed: \(AXIsProcessTrusted()), events allowed: \(CGPreflightPostEventAccess())")
        let check = AppWindowCheck(app: app)
        let arguments = CommandLine.arguments.dropFirst()
        switch arguments.first {
        case "open-settings": try check.openFromPopover()
        case "close-settings": try check.closeAndReopen()
        case "shortcut": try check.useShortcut()
        case "change-shortcut": try check.changeShortcut()
        case "chart": try check.openDayFromChart()
        case "period": try check.pickPeriod()
        case "window": try check.useTheWindow()
        case "small-timer": try check.useSmallTimer()
        case "lock": try check.lockTheScreen()
        case "paste": try check.pasteTasks()
        case "drag": try check.dragTasks()
        case "end-time": try check.pickEndTime()
        case "quick-entry": try check.addTaskFromAnotherApp()
        case "links": try check.openLinks()
        case "service": try check.addFromTheServicesMenu()
        case "break-screen": try check.coverTheScreen()
        case "sound": try check.playDuringFocus()
        case "run-shortcut": try check.runShortcutAtTheStart()
        case "files" where arguments.count == 2:
            try check.saveAndRestoreFiles(in: URL(filePath: arguments.last!, directoryHint: .isDirectory))
        default: throw CheckFailure(description: "usage: AppWindowCheck open-settings|close-settings|shortcut|change-shortcut|chart|period|window|small-timer|lock|paste|drag|end-time|quick-entry|links|break-screen|sound|run-shortcut|files <folder>")
        }
    }

    private static func runningApp() -> NSRunningApplication? {
        let deadline = Date(timeIntervalSinceNow: 5)
        while Date() < deadline {
            let app = NSWorkspace.shared.runningApplications.first { $0.localizedName == "PomodoroBar" }
            if let app { return app }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        return nil
    }

    private func openFromPopover() throws {
        NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }?.activate()
        _ = wait { frontApp == "Finder" }
        Self.report("finished launching: \(app.isFinishedLaunching), launched \(secondsSinceLaunch) s ago")
        try require("app that finished launching") { app.isFinishedLaunching && secondsSinceLaunch > 1.5 ? true : nil }
        Self.report("front app before: \(frontApp)")
        try openPopover()
        let button = try require("Settings button") { find(in: root) { names($0).contains("Settings") } }
        try click(button)
        try expectSettingsWindow("after a click")
    }

    private func closeAndReopen() throws {
        try closeWithTheKeyboard()
        try openPopover()
        press(43, [.maskCommand])
        try expectSettingsWindow("after Command-comma")
        try closeWithTheKeyboard()
    }

    private func useShortcut() throws {
        try bringFinderForward()
        let paused = menuBarText
        press(35, [.maskControl, .maskAlternate, .maskCommand])
        try require("running timer") { menuBarText != paused ? true : nil }
        press(35, [.maskControl, .maskAlternate, .maskCommand])
        pause(0.5)
        try expect("shortcut from \(frontApp)", isStill)

        try setShortcut(isOn: false)
        try bringFinderForward()
        press(35, [.maskControl, .maskAlternate, .maskCommand])
        try expect("shortcut that is turned off", isStill)
        try setShortcut(isOn: true)
    }

    private func changeShortcut() throws {
        try openPopover()
        press(43, [.maskCommand])
        try expectSettingsWindow("before the shortcut changes")
        try clickInSettingsWindow("Keyboard shortcuts")
        try clickInSettingsWindow("Start or pause from any app")
        _ = try named("Press new keys")
        press(40, [.maskControl, .maskCommand])
        _ = try named("⌃⌘K")
        try closeWithTheKeyboard()
        try bringFinderForward()
        press(35, [.maskControl, .maskAlternate, .maskCommand])
        try expect("old shortcut that does nothing", isStill)
        press(40, [.maskControl, .maskCommand])
        try expect("new shortcut from \(frontApp)", isCounting && frontApp == "Finder")
        press(40, [.maskControl, .maskCommand])
        pause(0.5)
        try expect("new shortcut that pauses", isStill)
        try openPopover()
        press(43, [.maskCommand])
        try expectSettingsWindow("before the usual shortcut")
        try clickInSettingsWindow("Use ⌃⌥⌘P again")
        _ = try named("⌃⌥⌘P")
        try clickInSettingsWindow("Keyboard shortcuts")
        try closeWithTheKeyboard()
    }

    private var menuBarText: [String] { menuBarItem.map(names) ?? [] }

    private var isCounting: Bool {
        let before = menuBarText
        return wait { menuBarText != before }
    }

    private var isStill: Bool {
        let before = menuBarText
        pause(1.2)
        return !before.isEmpty && menuBarText == before
    }

    private func setShortcut(isOn: Bool) throws {
        try set("Use ⌃⌥⌘P and ⌃⌥⌘N in any app", isOn: isOn)
    }

    private func useSmallTimer() throws {
        try set("Keep a small timer on screen", isOn: true)
        let first = try require("small timer") { smallTimerFrame }
        try bringFinderForward()
        drag(from: CGPoint(x: first.minX + 60, y: first.midY), by: CGVector(dx: -200, dy: -150))
        try require("small timer that was dragged") {
            smallTimerFrame.map { abs($0.minX - first.minX + 200) < 3 && abs($0.minY - first.minY + 150) < 3 } == true ? true : nil
        }
        Self.report("small timer moved from \(first) to \(smallTimerFrame ?? .zero)")
        let paused = menuBarText
        try click(try button("Start"))
        try require("timer started from the small timer") { menuBarText != paused ? true : nil }
        try click(try button("Pause"))
        pause(0.5)
        try expect("small timer with \(frontApp) in front", frontApp == "Finder" && isStill)
        try extendFromSmallTimer()
        try resizeSmallTimer()
        try dropTextOnSmallTimer()
        try useMenuBarMenu()
        try click(try button("Hide the small timer"))
        try require("hidden small timer") { smallTimerFrame == nil ? true : nil }
        Self.report("small timer is hidden again")
    }

    private func extendFromSmallTimer() throws {
        let timer = try require("small timer") { smallTimerFrame }
        let before = menuBarText
        let corner = CGPoint(x: timer.minX + 60, y: timer.midY)
        click(at: corner, with: .right)
        try require("menu of the small timer") { smallTimerMenuFrame }
        pause(0.5)
        let menu = smallTimerMenuFrame
        pause(1.5)
        try expect("menu of the small timer that stays open", menu != nil && smallTimerMenuFrame == menu)
        let item = find(in: root) { role($0) == kAXMenuItemRole && names($0).contains("Extend by 5 minutes") }
            .flatMap { frame(of: $0) }
            .flatMap { $0.isEmpty ? nil : $0 }
        let point = item.map { CGPoint(x: $0.midX, y: $0.midY) } ?? CGPoint(x: corner.x + 40, y: corner.y + 16)
        Self.report("menu of the small timer at \(menu ?? .zero), opened at \(corner), its first item at \(item ?? .zero), clicking \(point)")
        click(at: point)
        try require("longer time in the menu bar") { menuBarText != before ? true : nil }
        try require("closed menu of the small timer") { smallTimerMenuFrame == nil ? true : nil }
        Self.report("small timer went from \(before) to \(menuBarText)")
        try expect("longer time from the small timer", frontApp == "Finder" && isStill)
    }

    private func useMenuBarMenu() throws {
        try bringFinderForward()
        try chooseFromMenuBar("Start")
        try require("timer started from the menu bar icon") { isCounting ? true : nil }
        let store = TrackerStore.applicationSupport()
        try chooseFromMenuBar("Count an interruption")
        try require("interruption counted from the menu bar icon") { (try? store.load())?.interruptions == 1 ? true : nil }
        try chooseFromMenuBar("Take back 1 interruption")
        try require("interruption taken back from the menu bar icon") { () -> Bool? in
            guard let data = try? store.load() else { return nil }
            return data.interruptions == nil ? true : nil
        }
        try chooseFromMenuBar("Pause")
        try expect("timer paused from the menu bar icon with \(frontApp) in front", isStill && frontApp == "Finder" && !popoverIsOpen)
        let icon = try steadyFrame(of: try require("menu bar item") { menuBarItem })
        let center = CGPoint(x: icon.midX, y: icon.midY)
        click(at: center, holding: .maskControl)
        try click(try menuItem("Start"))
        try expect("timer started from the menu of a Control-click on the icon", isCounting && !popoverIsOpen)
        click(at: center, holding: .maskAlternate)
        pause(0.5)
        try expect("timer paused by an Option-click on the icon", isStill && !popoverIsOpen)
        click(at: center, holding: .maskAlternate)
        try expect("timer started by an Option-click on the icon", isCounting && !popoverIsOpen)
        click(at: center, holding: .maskAlternate)
        pause(0.5)
        try expect("timer paused again by an Option-click with \(frontApp) in front", isStill && frontApp == "Finder" && !popoverIsOpen)
    }

    private func chooseFromMenuBar(_ title: String) throws {
        try click(try require("menu bar item") { menuBarItem }, with: .right)
        let item = try menuItem(title)
        try require("time left in the menu of the menu bar icon") {
            find(in: root) { role($0) == kAXMenuItemRole && names($0).contains { $0.hasPrefix("Focus · ") } }
        }
        try click(item)
        try require("closed menu of the menu bar icon") { smallTimerMenuFrame == nil ? true : nil }
    }

    private func resizeSmallTimer() throws {
        let usual = try require("small timer") { smallTimerFrame }
        let large = CGRect(x: usual.maxX - 264, y: usual.maxY - 66, width: 264, height: 66)
        for (title, frame) in [("Make it larger", large), ("Back to the usual size", usual)] {
            let timer = try require("small timer") { smallTimerFrame }
            click(at: CGPoint(x: timer.minX + 60, y: timer.midY), with: .right)
            try click(try menuItem(title))
            try require("small timer at \(frame) after \(title)") { smallTimerFrame == frame ? true : nil }
            try require("closed menu of the small timer") { smallTimerMenuFrame == nil ? true : nil }
        }
        Self.report("small timer grew from \(usual) to \(large) and back")
        try expect("larger small timer with \(frontApp) in front", frontApp == "Finder" && isStill)
    }

    private func dropTextOnSmallTimer() throws {
        let store = TrackerStore.applicationSupport()
        let original = try store.load().tasks.map(\.title)
        let note = FileManager.default.temporaryDirectory.appending(path: "small-timer-drop.txt")
        try "Dropped note".write(to: note, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: note) }
        NSWorkspace.shared.open(
            [note],
            withApplicationAt: URL(filePath: "/System/Applications/TextEdit.app"),
            configuration: NSWorkspace.OpenConfiguration()
        ) { _, error in
            if let error { print("[window check] TextEdit did not open: \(error)") }
        }
        let editor = try require("TextEdit") {
            NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.TextEdit" }
        }
        defer { editor.forceTerminate() }
        let window = AXUIElementCreateApplication(editor.processIdentifier)
        let text = try require("text in TextEdit") {
            find(in: window) { role($0) == kAXTextAreaRole && attribute(kAXValueAttribute, of: $0) == "Dropped note" }
        }
        try require("TextEdit in front") { frontApp == "TextEdit" ? true : nil }
        let area = try steadyFrame(of: text)
        let timer = try require("small timer") { smallTimerFrame }
        try require("selected text in TextEdit") { () -> Bool? in
            press(0, [.maskCommand])
            pause(0.2)
            return attribute(kAXSelectedTextAttribute, of: text) == "Dropped note" ? true : nil
        }
        let start = CGPoint(x: area.minX + 20, y: area.minY + 8)
        Self.report("dragging text from \(start) in \(area) to the small timer at \(timer)")
        drag(from: start, by: CGVector(dx: timer.minX + 60 - start.x, dy: timer.midY - start.y), holding: 0.8)
        let selected: String? = attribute(kAXSelectedTextAttribute, of: text)
        Self.report("text selected in TextEdit after the drag: \(selected ?? "none")")
        try require("task dropped on the small timer") {
            (try? store.load())?.tasks.map(\.title) == original + ["Dropped note"] ? true : nil
        }
        Self.report("text dropped on the small timer became a task")
        editor.forceTerminate()
        try bringFinderForward()
        try pickFromSmallTimer("Dropped note", in: store)
        try pickFromSmallTimer("Write report", in: store)
        try expect("task picked from the small timer with \(frontApp) in front", frontApp == "Finder")
        try openPopover()
        try click(try named("Undo"))
        try require("tasks from before the drop") { (try? store.load())?.tasks.map(\.title) == original ? true : nil }
        try click(try require("menu bar item") { menuBarItem })
        try require("closed popover") { popoverIsOpen ? nil : true }
    }

    private func pickFromSmallTimer(_ title: String, in store: TrackerStore) throws {
        let timer = try require("small timer") { smallTimerFrame }
        click(at: CGPoint(x: timer.minX + 60, y: timer.midY), with: .right)
        try click(try menuItem("Pick a task"))
        try click(try menuItem(title))
        try require("\(title) picked from the small timer") {
            (try? store.load()).flatMap { data in data.tasks.first { $0.id == data.activeTaskID }?.title } == title ? true : nil
        }
        try require("closed menu of the small timer") { smallTimerMenuFrame == nil ? true : nil }
    }

    private var smallTimerMenuFrame: CGRect? {
        appWindows.first { (101...102).contains($0.layer) && $0.bounds.width > 40 && $0.bounds.height > 40 }?.bounds
    }

    private func lockTheScreen() throws {
        try bringFinderForward()
        let paused = menuBarText
        press(35, [.maskControl, .maskAlternate, .maskCommand])
        try require("running timer") { menuBarText != paused ? true : nil }
        tellAppsTheScreenIsLocked()
        try expect("timer that runs on while the setting is off", isCounting)
        try expect("screen that may turn off while the setting is off", !screenIsKeptOn)
        try set("Keep the screen on during focus", "Pause focus when the screen locks", isOn: true)
        try require("screen kept on during focus") { screenIsKeptOn ? true : nil }
        Self.report("screen is kept on during focus")
        tellAppsTheScreenIsLocked()
        pause(0.5)
        try expect("focus paused by the lock", isStill)
        try require("screen that may turn off after a pause") { screenIsKeptOn ? nil : true }
        Self.report("screen may turn off after a pause")
    }

    private var screenIsKeptOn: Bool {
        var assertions: Unmanaged<CFDictionary>?
        guard
            IOPMCopyAssertionsByProcess(&assertions) == kIOReturnSuccess,
            let all = assertions?.takeRetainedValue() as? [NSNumber: [[String: Any]]]
        else { return false }
        return all[NSNumber(value: app.processIdentifier)]?.contains {
            $0[kIOPMAssertionTypeKey] as? String == kIOPMAssertPreventUserIdleDisplaySleep
        } ?? false
    }

    private func tellAppsTheScreenIsLocked() {
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("com.apple.screenIsLocked"), object: nil, userInfo: nil, deliverImmediately: true
        )
    }

    private func pasteTasks() throws {
        let store = TrackerStore.applicationSupport()
        let original = try store.load().tasks.map(\.title)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("- Buy milk\n  - Oat milk\n- Call bank\n", forType: .string)
        try openPopover()
        press(45, [.maskCommand])
        press(9, [.maskCommand])
        _ = try named("Added 2 tasks")
        let pasted = try store.load().tasks.map(\.title)
        try expect("list of pasted tasks", pasted == original + ["Buy milk", "Call bank"])
        try expect("step of a pasted task", note(of: "Buy milk", in: store) == "- [ ] Oat milk")
        try click(try named("Undo"))
        try require("tasks from before the paste") { (try? store.load())?.tasks.map(\.title) == original ? true : nil }
        Self.report("undo took the pasted tasks back")
        try finishTag(after: original, in: store)
        try click(try require("menu bar item") { menuBarItem })
        try require("closed popover") { popoverIsOpen ? nil : true }
    }

    private func finishTag(after original: [String], in store: TrackerStore) throws {
        func add(_ title: String) throws {
            press(36, [])
            try require("saved \(title)") { (try? store.load())?.tasks.last?.title == title ? true : nil }
        }
        try click(try named("Add a task"))
        type("Book trip #travel")
        try add("Book trip #travel")
        try click(try named("Add a task"))
        type("Pack #tr")
        try click(try named("#travel"))
        _ = try require("finished tag in the field") {
            find(in: root) { attribute(kAXValueAttribute, of: $0) == "Pack #travel " }
        }
        type("today")
        try add("Pack #travel today")
        Self.report("tag finished with a click, and the cursor stayed after it")
        let tagged = original + ["Book trip #travel", "Pack #travel today"]
        try click(try named("Delete Pack #travel today"))
        try require("deleted task") { (try? store.load())?.tasks.map(\.title) == Array(tagged.dropLast()) ? true : nil }
        press(6, [.maskCommand])
        try require("deleted task brought back with Command-Z") { (try? store.load())?.tasks.map(\.title) == tagged ? true : nil }
        try click(try named("Add a task"))
        type("Half")
        try require("typed text") { find(in: root) { attribute(kAXValueAttribute, of: $0) == "Half" } }
        press(6, [.maskCommand])
        try require("typed text taken back with Command-Z") {
            find(in: root) { attribute(kAXValueAttribute, of: $0) == "Half" } == nil ? true : nil
        }
        try expect("tasks left alone while text is taken back", try store.load().tasks.map(\.title) == tagged)
        for title in ["Book trip #travel", "Pack #travel today"] { try click(try named("Delete \(title)")) }
        try require("tasks from before the tag") { (try? store.load())?.tasks.map(\.title) == original ? true : nil }
    }

    private func dragTasks() throws {
        let store = TrackerStore.applicationSupport()
        let original = try store.load().tasks.map(\.title)
        try openPopover()
        for title in ["Drag me", "Stay here"] {
            try click(try named("Add a task"))
            type(title)
            press(36, [])
            try require("saved \(title)") { (try? store.load())?.tasks.last?.title == title ? true : nil }
        }
        let start = try steadyFrame(of: try named("Drag me"))
        let end = try steadyFrame(of: try named("Stay here"))
        drag(from: CGPoint(x: start.minX + 20, y: start.midY), by: CGVector(dx: 0, dy: end.midY - start.midY))
        try require("dragged task below the other") {
            (try? store.load())?.tasks.map(\.title) == original + ["Stay here", "Drag me"] ? true : nil
        }
        Self.report("task moved by dragging it")
        let active = try store.load().activeTaskID
        try click(try named("Stay here"))
        try require("task picked by a click") {
            (try? store.load()).flatMap { data in data.tasks.first { $0.id == data.activeTaskID }?.title } == "Stay here" ? true : nil
        }
        let pickedBefore = try store.load().tasks.first { $0.id == active }?.title
        if let pickedBefore {
            try click(try named(pickedBefore))
            try require("task that was picked before") { (try? store.load())?.activeTaskID == active ? true : nil }
        }
        Self.report("tasks are still picked by a click")
        try pickDueDate(for: "Stay here", in: store)
        try pickFocusLength(for: "Stay here", in: store)
        try writeNote(for: "Stay here", in: store)
        try tickStep(of: "Stay here", in: store)
        try rename("Drag me", in: store)
        for title in ["Drag me", "Stay here"] { try click(try named("Delete \(title)")) }
        try require("tasks from before") { (try? store.load())?.tasks.map(\.title) == original ? true : nil }
        try click(try require("menu bar item") { menuBarItem })
        try require("closed popover") { popoverIsOpen ? nil : true }
    }

    private func pickDueDate(for title: String, in store: TrackerStore) throws {
        try click(try named("Edit \(title)"))
        try click(try named("Due date"))
        let choice = try menuItem("Tomorrow")
        try rest(on: choice)
        try click(choice)
        let tomorrow = DueDay(.now).adding(days: 1)
        try require("saved due date") {
            (try? store.load())?.tasks.last { $0.title == title }?.dueDay == tomorrow ? true : nil
        }
        try click(try named("Finish editing"))
        Self.report("due date picked from the menu")
    }

    private func pickFocusLength(for title: String, in store: TrackerStore) throws {
        try click(try named(title), with: .right)
        try click(try menuItem("Focus length"))
        let length = try menuItem("50 min")
        try rest(on: length)
        try click(length)
        try require("saved focus length") {
            (try? store.load())?.tasks.last { $0.title == title }?.focusMinutes == 50 ? true : nil
        }
        Self.report("focus length picked with a right click")
    }

    private func menuItem(_ name: String) throws -> AXUIElement {
        try require("\(name) in the menu") {
            find(in: root) { role($0) == kAXMenuItemRole && names($0).contains(name) && frame(of: $0)?.isEmpty == false }
        }
    }

    private func rest(on item: AXUIElement) throws {
        let steady = try steadyFrame(of: item)
        try require("menu on screen around \(names(item)) at \(steady)") { menuIsOnScreen(around: steady) ? true : nil }
        var moves = 0
        let isHighlighted = wait(upTo: 1) {
            let event = CGEvent(
                mouseEventSource: nil,
                mouseType: .mouseMoved,
                mouseCursorPosition: CGPoint(x: steady.midX + CGFloat(moves % 2), y: steady.midY),
                mouseButton: .left
            )
            event?.flags = []
            event?.post(tap: .cghidEventTap)
            moves += 1
            pause(0.05)
            return attribute(kAXSelectedAttribute, of: item) == true
        }
        Self.report("\(names(item)) highlighted: \(isHighlighted) after \(moves) moves")
        for tenth in 1...15 {
            pause(0.1)
            guard menuIsOnScreen(around: steady) else {
                throw CheckFailure(description: "menu around \(names(item)) closed by itself after \(tenth) tenths of a second")
            }
        }
        try expect("menu that stays open under the pointer", menuIsOnScreen(around: steady))
    }

    private func writeNote(for title: String, in store: TrackerStore) throws {
        try click(try named(title), with: .right)
        try click(try menuItem("Write a note"))
        _ = try named("Note for \(title)")
        try require("focus in the note") { focused.map(names)?.contains("Note") == true ? true : nil }
        type("Ask Mina")
        press(36, [])
        try require("saved note") {
            (try? store.load())?.tasks.last { $0.title == title }?.note == "Ask Mina" ? true : nil
        }
        try click(try named("Edit the note of \(title)"))
        try require("focus in the saved note") { focusedValue == "Ask Mina" ? true : nil }
        press(124, [.maskCommand])
        type(" at 3")
        press(36, [])
        try require("changed note") {
            (try? store.load())?.tasks.last { $0.title == title }?.note == "Ask Mina at 3" ? true : nil
        }
        Self.report("note written with the keyboard")
    }

    private func tickStep(of title: String, in store: TrackerStore) throws {
        let before = try store.load().activeTaskID
        try click(try named("Edit the note of \(title)"))
        try require("focus in the note with a step") { focusedValue == "Ask Mina at 3" ? true : nil }
        press(124, [.maskCommand])
        press(36, [.maskAlternate])
        type("- Pack")
        press(36, [])
        try require("note with a step") { note(of: title, in: store) == "Ask Mina at 3\n- Pack" ? true : nil }
        try click(try named(title))
        let step = try named("Mark Pack as done")
        try scroll(to: step, above: try named("Restart Cycle"))
        try click(step)
        try require("ticked step") { note(of: title, in: store) == "Ask Mina at 3\n- [x] Pack" ? true : nil }
        Self.report("step ticked with a click")
        try click(try named("Add steps to \(title)"))
        var expected = "Ask Mina at 3\n- [x] Pack"
        for step in ["Seal", "Ship"] {
            try require("empty field for a step") { isInEmptyStepField(of: title) ? true : nil }
            type(step)
            press(36, [])
            expected += "\n- [ ] \(step)"
            try require("added step \(step)") { note(of: title, in: store) == expected ? true : nil }
        }
        try require("empty field after the last step") { isInEmptyStepField(of: title) ? true : nil }
        press(36, [])
        _ = try named("Add steps to \(title)")
        Self.report("steps typed one after another")
        guard let before, let earlier = try store.load().tasks.first(where: { $0.id == before })?.title else { return }
        let row = try named(earlier)
        try scroll(to: row, below: 40)
        try click(row)
        try require("task that was picked before the step") { (try? store.load())?.activeTaskID == before ? true : nil }
    }

    private func isInEmptyStepField(of title: String) -> Bool {
        guard let focused, names(focused).contains("Next step of \(title)") else { return false }
        return (focusedValue ?? "").isEmpty
    }

    private func note(of title: String, in store: TrackerStore) -> String? {
        (try? store.load())?.tasks.last { $0.title == title }?.note
    }

    private func rename(_ title: String, in store: TrackerStore) throws {
        let before = try store.load().activeTaskID
        try click(try named(title), times: 2)
        try require("focus in the task name") { focusedValue == title ? true : nil }
        type("New name")
        press(36, [])
        let renamed = try require("renamed task") { (try? store.load())?.tasks.first { $0.title.contains("New name") } }
        try expect("task that is renamed and picked by a double click", try store.load().activeTaskID == renamed.id)
        try click(try named("Edit \(renamed.title)"))
        try require("focus in the new name") { focusedValue == renamed.title ? true : nil }
        press(0, [.maskCommand])
        type(title)
        press(36, [])
        try require("earlier name") { (try? store.load())?.tasks.contains { $0.title == title } == true ? true : nil }
        if let before, let earlier = try store.load().tasks.first(where: { $0.id == before })?.title {
            try click(try named(earlier))
            try require("task that was picked before renaming") { (try? store.load())?.activeTaskID == before ? true : nil }
        }
    }

    private func addTaskFromAnotherApp() throws {
        let store = TrackerStore.applicationSupport()
        try bringFinderForward()
        press(45, [.maskControl, .maskAlternate, .maskCommand])
        try require("quick entry") { smallTimerFrame }
        try require("focus in the quick entry") { focused.flatMap(role) == kAXTextFieldRole ? true : nil }
        type("From Finder /2")
        press(36, [])
        try require("saved task from another app") {
            (try? store.load())?.tasks.last.map { $0.title == "From Finder" && $0.estimatedFocuses == 2 } == true ? true : nil
        }
        try require("closed quick entry") { smallTimerFrame == nil ? true : nil }
        try expect("task added with \(frontApp) in front", frontApp == "Finder")
        let original = try store.load().tasks.map(\.title)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("- Plan trip\n  - Book hotel\n- Water plants\n", forType: .string)
        try chooseFromMenuBar("Add a task")
        try require("quick entry for a list") { smallTimerFrame }
        try require("focus in the quick entry for a list") { focused.flatMap(role) == kAXTextFieldRole ? true : nil }
        press(9, [.maskCommand])
        try require("list pasted from another app") {
            (try? store.load())?.tasks.map(\.title) == original + ["Plan trip", "Water plants"] ? true : nil
        }
        try require("quick entry that closed after the list") { smallTimerFrame == nil ? true : nil }
        try expect(
            "list pasted with \(frontApp) in front",
            frontApp == "Finder" && note(of: "Plan trip", in: store) == "- [ ] Book hotel"
        )
        let picked = try store.load()
        try open("pomodorobar://pause")
        try require("timer paused before starting from another app") {
            menuBarText.contains { $0.contains("Paused") } ? true : nil
        }
        press(45, [.maskControl, .maskAlternate, .maskCommand])
        try require("quick entry for a task to start") { smallTimerFrame }
        try require("focus in the quick entry for a task to start") { focused.flatMap(role) == kAXTextFieldRole ? true : nil }
        type("Start from Finder")
        press(36, [.maskCommand])
        try require("task that focus started on from another app") { () -> Bool? in
            guard let data = try? store.load(), let last = data.tasks.last else { return nil }
            return last.title == "Start from Finder" && data.activeTaskID == last.id ? true : nil
        }
        try require("timer started from another app") { menuBarText.contains { $0.contains("Paused") } ? nil : true }
        try require("quick entry that closed after starting") { smallTimerFrame == nil ? true : nil }
        try expect("focus started with \(frontApp) in front", isCounting && frontApp == "Finder")
        if let earlier = picked.tasks.first(where: { $0.id == picked.activeTaskID })?.title {
            try openPopover()
            let row = try named(earlier)
            try scroll(to: row, above: try named("Restart Cycle"))
            try click(row)
            try require("task that was picked before") {
                (try? store.load())?.activeTaskID == picked.activeTaskID ? true : nil
            }
            try click(try require("menu bar item") { menuBarItem })
            try require("popover that closed after picking") { popoverIsOpen ? nil : true }
        }
    }

    private func addFromTheServicesMenu() throws {
        let store = TrackerStore.applicationSupport()
        let original = try store.load().tasks.map(\.title)
        try bringFinderForward()
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString("- Read the contract\n- Send the invoice\n", forType: .string)
        NSUpdateDynamicServices()
        let started = Date()
        try expect("item in the Services menu", wait(upTo: 20) { NSPerformService("Add to PomodoroBar Tasks", pasteboard) })
        Self.report("the Services menu took \(Date().timeIntervalSince(started)) s to find the app")
        try require("tasks added by the Services menu") {
            (try? store.load())?.tasks.map(\.title) == original + ["Read the contract", "Send the invoice"] ? true : nil
        }
        pause(1.2)
        try expect("selected text sent with \(frontApp) in front", frontApp == "Finder")
        try openPopover()
        try click(try named("Undo"))
        try require("tasks from before the Services menu") { (try? store.load())?.tasks.map(\.title) == original ? true : nil }
        try click(try require("menu bar item") { menuBarItem })
        try require("closed popover") { popoverIsOpen ? nil : true }
    }

    private func openLinks() throws {
        let store = TrackerStore.applicationSupport()
        try bringFinderForward()
        try open("pomodorobar://pause")
        try require("timer that a link paused") { menuBarText.contains { $0.contains("Paused") } ? true : nil }
        try open("pomodorobar://start")
        try require("timer that a link started") { menuBarText.contains { $0.contains("Paused") } ? nil : true }
        try open("pomodorobar://add?title=From%20a%20link%20/2")
        try require("task that a link added") {
            (try? store.load())?.tasks.last.map { $0.title == "From a link" && $0.estimatedFocuses == 2 } == true ? true : nil
        }
        try expect("timer and task from links with \(frontApp) in front", isCounting && frontApp == "Finder")
    }

    private func coverTheScreen() throws {
        try set("Cover the screen during breaks", isOn: true)
        try openPopover()
        let store = TrackerStore.applicationSupport()
        let data = try store.load()
        let next = data.tasks.first { $0.id == data.activeTaskID && !$0.isDone }?.title
        if let next { try addStepFromMenu("Proofread", to: next, in: store) }
        try skip(to: "Break")
        try expect("screen before the break starts", coverFrame == nil)
        try startBreakFromFinder()
        if let next {
            _ = try named("Up next: \(next)")
            try click(try named("Mark Proofread as done"))
            try require("step ticked on the screen that covers everything") {
                note(of: next, in: store) == "- [x] Proofread" ? true : nil
            }
            Self.report("\(next) is up next on the screen that covers everything")
        } else {
            Self.report("no task is picked, so none is up next on the screen that covers everything")
        }
        press(53, [])
        try require("screen that comes back with Escape") { coverFrame == nil ? true : nil }
        try expect("break that goes on with \(frontApp) in front", isCounting && frontApp == "Finder" && coverFrame == nil)
        try openPopover()
        try skip(to: "Focus")
        try skip(to: "Break")
        try startBreakFromFinder()
        try click(try button("Skip the break"))
        try require("screen that comes back without the break") {
            coverFrame == nil && menuBarText.contains { $0.contains("Focus") } ? true : nil
        }
        Self.report("break is skipped from the screen that covers everything")
    }

    private func addStepFromMenu(_ step: String, to title: String, in store: TrackerStore) throws {
        let row = try named(title)
        try scroll(to: row, above: try named("Restart Cycle"))
        try click(row, with: .right)
        try click(try menuItem("Add steps"))
        try require("field for the first step") { isInEmptyStepField(of: title) ? true : nil }
        type(step)
        press(36, [])
        try require("first step of a task") { note(of: title, in: store) == "- [ ] \(step)" ? true : nil }
        try require("empty field after the first step") { isInEmptyStepField(of: title) ? true : nil }
        press(36, [])
        _ = try named("Add steps to \(title)")
        try click(try require("menu bar item") { menuBarItem })
        try require("closed popover") { popoverIsOpen ? nil : true }
        try openPopover()
    }

    private func playDuringFocus() throws {
        let defaults = UserDefaults(suiteName: app.bundleIdentifier)
        try openPopover()
        let popover = try require("open popover") { popoverFrame }
        try click(try named("Soft noise during focus"), with: .right)
        let menu = try require("volume menu of the noise button") {
            appWindows.first { (101...102).contains($0.layer) && $0.bounds != popover && $0.bounds.width > 40 && $0.bounds.height > 40 }
        }
        Self.report("volume menu is open at \(menu.bounds), choosing its first volume with the keyboard")
        pause(0.5)
        press(125, [])
        press(36, [])
        try require("quiet noise that is turned on") {
            defaults?.string(forKey: "focusSoundLevel") == "quiet" && defaults?.bool(forKey: "playsFocusSound") == true ? true : nil
        }
        guard SoundOutput.hasDevice, #available(macOS 14.4, *) else {
            try click(try named("Soft noise during focus"))
            try require("noise that is turned off") { defaults?.bool(forKey: "playsFocusSound") == false ? true : nil }
            return Self.report("sound is not checked, this Mac has no sound output")
        }
        try expect("quiet timer before focus starts", SoundOutput.isRunning(for: app.processIdentifier) != true)
        press(35, [.maskCommand])
        try require("running focus") { isCounting ? true : nil }
        try require("sound during focus") { SoundOutput.isRunning(for: app.processIdentifier) == true ? true : nil }
        press(35, [.maskCommand])
        try require("silence during a pause") { SoundOutput.isRunning(for: app.processIdentifier) == false ? true : nil }
        try expect("sound that follows focus", isStill)
    }

    private func runShortcutAtTheStart() throws {
        try require("app that finished launching") { app.isFinishedLaunching && secondsSinceLaunch > 1.5 ? true : nil }
        try bringFinderForward()
        let paused = menuBarText
        press(35, [.maskControl, .maskAlternate, .maskCommand])
        try require("running focus") { menuBarText != paused ? true : nil }
        press(35, [.maskControl, .maskAlternate, .maskCommand])
        try openPopover()
        press(43, [.maskCommand])
        try expectSettingsWindow("before the shortcuts")
        let section = try require("shortcuts in the settings") {
            find(in: root) { names($0).contains("Run shortcuts: 1 on") }
        }
        try bringIntoSettingsWindow(section)
        try click(section)
        try expect("shortcut that the Mac could not run", wait(upTo: 20) {
            find(in: root) { names($0).contains("Could not run No Such Shortcut") } != nil
        })
        let isEmpty = wait(upTo: 5) { find(in: root) { names($0).contains("Make one in the Shortcuts app") } != nil }
        Self.report("the Shortcuts app has \(isEmpty ? "no shortcuts" : "shortcuts or did not answer")")
        try closeWithTheKeyboard()
    }

    private func skip(to phase: String) throws {
        try click(try button("Skip"))
        try require("\(phase) in the menu bar") { menuBarText.contains { $0.contains(phase) } ? true : nil }
    }

    private func startBreakFromFinder() throws {
        try click(try require("menu bar item") { menuBarItem })
        try require("closed popover") { popoverIsOpen ? nil : true }
        try bringFinderForward()
        press(35, [.maskControl, .maskAlternate, .maskCommand])
        let screen = NSScreen.screens.first?.frame.size ?? .zero
        let first = try require("covered screen") { coverFrame }
        let isWhole = wait { coverFrame == CGRect(origin: .zero, size: screen) }
        Self.report("cover opened at \(first), then \(coverFrame ?? .zero) on a screen of \(screen)")
        try expect("cover over the whole screen", isWhole)
    }

    private func open(_ link: String) throws {
        guard let url = URL(string: link) else { throw CheckFailure(description: "wrong link \(link)") }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.open(url, configuration: configuration) { _, error in
            if let error { print("[window check] \(link) did not open: \(error)") }
        }
        pause(0.1)
    }

    private func pickEndTime() throws {
        try openPopover()
        press(15, [.maskCommand])
        try click(try named("Focus until…"))
        let choice = try require("end time in the menu") {
            find(in: root) { role($0) == kAXMenuItemRole && names($0).contains { $0.hasSuffix(" min") } }
        }
        let title = names(choice).first { $0.hasSuffix(" min") } ?? ""
        let time = title.components(separatedBy: ", ")[0]
        try rest(on: choice)
        try click(choice)
        _ = try named("Ends at \(time)")
        try require("menu bar without a pause") { menuBarText.contains { $0.contains("Paused") } ? nil : true }
        try expect("focus that ends at the picked time", isCounting)
        try click(try require("menu bar item") { menuBarItem })
        try require("closed popover") { popoverIsOpen ? nil : true }
    }

    private func useTheWindow() throws {
        try openPopover()
        try click(try button("Open in a window"))
        try require("timer window in front of a closed popover") {
            popoverFrame == nil && frontApp == "PomodoroBar" && focusedWindowTitle == "PomodoroBar" ? true : nil
        }
        press(35, [.maskCommand])
        try expect("timer started in the window", isCounting)
        press(35, [.maskCommand])
        pause(0.5)
        try expect("timer paused in the window", isStill)
        try bringFinderForward()
        try expect("window that stays open behind Finder", window(titled: "PomodoroBar") != nil && popoverIsOpen)
        try click(try require("menu bar item") { menuBarItem })
        try require("popover beside the window") { popoverFrame }
        pause(0.5)
        try click(try button("Open in a window"))
        try require("the same window in front again") { focusedWindowTitle == "PomodoroBar" && popoverFrame == nil ? true : nil }
        press(13, [.maskCommand])
        try require("closed timer window") { window(titled: "PomodoroBar") == nil ? true : nil }
        try chooseFromMenuBar("Open in a window")
        try require("timer window from the menu") { focusedWindowTitle == "PomodoroBar" ? true : nil }
        press(13, [.maskCommand])
        try require("timer window closed again") { window(titled: "PomodoroBar") == nil ? true : nil }
        try require("closed popover") { popoverIsOpen ? nil : true }
    }

    private func pickPeriod() throws {
        try openPopover()
        let section = try named("Focus by task")
        try scroll(to: section, above: try named("Restart Cycle"))
        let row = try steadyFrame(of: section).height
        try toggle(section, row: row) { popUpMenu("Today") != nil }
        let period = try require("period of the focus by task") { popUpMenu("Today") }
        try scroll(to: period, above: try named("Restart Cycle"))
        try click(period)
        let week = try menuItem("Last 7 days")
        try rest(on: week)
        try click(week)
        try require("picked period") { popUpMenu("Last 7 days") }
        Self.report("period picked from the menu")
        try scroll(to: section, below: 40)
        try toggle(section, row: row, atRight: true) { popoverIsOpen && popUpMenu("Last 7 days") == nil }
        Self.report("focus by task opens and closes with its title")
        try click(try require("menu bar item") { menuBarItem })
        try require("closed popover") { popoverIsOpen ? nil : true }
    }

    private func popUpMenu(_ choice: String) -> AXUIElement? {
        find(in: root) { role($0) == kAXPopUpButtonRole && names($0).contains(choice) }
    }

    private func toggle(_ section: AXUIElement, row: CGFloat, atRight: Bool = false, until isDone: () -> Bool) throws {
        let steady = try steadyFrame(of: section)
        let popover = try require("open popover") { popoverFrame }
        let x = atRight ? popover.maxX - 40 : popover.minX + 76
        let point = CGPoint(x: x, y: steady.minY + min(row, steady.height) / 2)
        Self.report("\(names(section)) is at \(steady), clicking its title row at \(point)")
        click(at: point)
        try require("title of \(names(section)) that folds it") { isDone() ? true : nil }
    }

    private func drag(from start: CGPoint, by distance: CGVector, holding hold: TimeInterval = 0.3) {
        let steps = 20
        let points = (0...steps).map { step -> CGPoint in
            let part = CGFloat(step) / CGFloat(steps)
            return CGPoint(x: start.x + distance.dx * part, y: start.y + distance.dy * part)
        }
        var events: [(CGEventType, CGPoint)] = [(.mouseMoved, start), (.leftMouseDown, start)]
        for point in points { events.append((.leftMouseDragged, point)) }
        events.append((.leftMouseUp, points[steps]))
        for (type, point) in events {
            if type == .leftMouseUp { pause(0.4) }
            let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
            event?.flags = []
            event?.post(tap: .cghidEventTap)
            pause(type == .leftMouseDown ? hold : 0.03)
        }
    }

    private func set(_ settings: String..., isOn: Bool) throws {
        try openPopover()
        press(43, [.maskCommand])
        try expectSettingsWindow("before the setting")
        for setting in settings {
            let box = try require("setting") {
                find(in: root) { role($0) == kAXCheckBoxRole && names($0).contains(setting) }
            }
            try bringIntoSettingsWindow(box)
            try click(box)
            try require("changed setting") { attribute(kAXValueAttribute, of: box) == (isOn ? 1 : 0) ? true : nil }
        }
        try closeWithTheKeyboard()
    }

    private func bringFinderForward() throws {
        NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }?.activate()
        try require("Finder in front") { frontApp == "Finder" ? true : nil }
    }

    private func openDayFromChart() throws {
        try openPopover()
        let day = try require("day in the chart") {
            find(in: root) { role($0) == kAXButtonRole && names($0).contains("1 session, 25 min") }
        }
        try scroll(to: day, above: try named("Restart Cycle"))
        NSPasteboard.general.clearContents()
        try click(try button("Copy these 7 days as an image"))
        let image = try require("copied image") { NSPasteboard.general.data(forType: .png).flatMap { NSBitmapImageRep(data: $0) } }
        try expect("copied image of \(image.pixelsWide) by \(image.pixelsHigh) pixels", image.pixelsWide == 720 && image.pixelsHigh > 400)
        try click(day)
        let title = try require("opened day") {
            find(in: root) { role($0) == kAXButtonRole && names($0).contains("Earlier day") }
        }
        Self.report("clicking \(names(day)) in the chart opened its sessions, found \(names(title))")
        try click(try require("menu bar item") { menuBarItem })
        try require("closed popover") { popoverIsOpen ? nil : true }
        try openPopover()
        try require("timer at the top of the reopened popover") { () -> Bool? in
            guard
                let timer = find(in: root, where: { names($0).contains("Time left") }).flatMap({ frame(of: $0) }),
                let popover = popoverFrame
            else { return nil }
            return timer.minY > popover.minY ? true : nil
        }
        Self.report("the reopened popover starts at the timer")
        try click(try require("menu bar item") { menuBarItem })
        try require("closed popover") { popoverIsOpen ? nil : true }
    }

    private func scroll(to element: AXUIElement, below margin: CGFloat) throws {
        try require("visible \(names(element))") { () -> Bool? in
            guard let target = frame(of: element), let popover = popoverFrame else { return nil }
            if target.minY >= popover.minY + margin { return true }
            turnWheel(by: 40, at: CGPoint(x: target.midX, y: popover.midY))
            return nil
        }
    }

    private func scroll(to element: AXUIElement, above footer: AXUIElement) throws {
        try require("visible \(names(element))") { () -> Bool? in
            guard let target = frame(of: element), let edge = frame(of: footer)?.minY else { return nil }
            if target.maxY < edge - 24 { return true }
            turnWheel(by: -40, at: CGPoint(x: target.midX, y: edge - 60))
            return nil
        }
    }

    private func turnWheel(by distance: Int32, at point: CGPoint) {
        let event = CGEvent(
            scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: distance, wheel2: 0, wheel3: 0
        )
        event?.location = point
        event?.post(tap: .cghidEventTap)
        pause(0.2)
    }

    private func clickInSettingsWindow(_ name: String) throws {
        let element = try named(name)
        try bringIntoSettingsWindow(element)
        try click(element)
    }

    private func bringIntoSettingsWindow(_ element: AXUIElement) throws {
        try require("\(names(element)) inside the settings window") { () -> Bool? in
            guard let target = frame(of: element), let window = settingsWindow.flatMap({ frame(of: $0) }) else { return nil }
            if target.minY >= window.minY + 28, target.maxY <= window.maxY { return true }
            turnWheel(by: target.maxY > window.maxY ? -40 : 40, at: CGPoint(x: window.midX, y: window.midY))
            return nil
        }
    }

    private var settingsWindowIsOnScreen: Bool {
        guard let window = settingsWindow.flatMap({ frame(of: $0) }), let screen = NSScreen.screens.first else { return false }
        return window.maxY <= screen.frame.maxY - screen.visibleFrame.minY
    }

    private func saveAndRestoreFiles(in folder: URL) throws {
        let store = TrackerStore.applicationSupport()
        let original = try store.load()
        try openPopover()
        try click(try named("Export"))
        try choose(folder.path, in: "Save")
        let csv = try String(contentsOf: try savedFile("csv", in: folder), encoding: .utf8)
        try expect("CSV file", csv.contains("2026-09-02T09:00:00+09:00,Asia/Seoul,Focus,25,Write report,,\r\n"))
        try openPopover()
        try click(try named("Export"))
        try click(try require("format of the exported file") { popUpMenu("Spreadsheet (CSV)") })
        try click(try menuItem("Calendar (ICS)"))
        try require("calendar format") { popUpMenu("Calendar (ICS)") }
        try require("folder of the last export") { popUpMenu(folder.lastPathComponent) }
        try finish("Save")
        let events = try String(contentsOf: try savedFile("ics", in: folder), encoding: .utf8)
        try expect("calendar file", events.contains("DTSTART:20260901T233500Z\r\nDTEND:20260902T000000Z\r\nSUMMARY:Write report\r\n"))

        try openPopover()
        press(43, [.maskCommand])
        try expectSettingsWindow("before the backup")
        try clickInSettingsWindow("Back up")
        try choose(folder.path, in: "Save")
        let file = try savedFile("json", in: folder)
        try expect("backup file", try Backup(fileContents: Data(contentsOf: file)).records == original)

        try openPopover()
        try click(try named("Add a task"))
        type("Added after the backup")
        press(36, [])
        try require("saved new task") { (try? store.load())?.tasks.count == original.tasks.count + 1 ? true : nil }
        let changed = try store.load()
        press(43, [.maskCommand])
        try expectSettingsWindow("before restoring")
        try clickInSettingsWindow("Restore from a backup")
        try choose(file.path, in: "Open")
        try require("confirmation") { find(in: root) { names($0).contains("Restore this backup?") } }
        try click(try button("Restore"))
        try require("restored records") { savedRecords(match: original, in: store) ? true : nil }
        _ = try named("Backup restored.")
        Self.report("restored records are right")
        try expect("settings window that stays above the Dock", settingsWindowIsOnScreen)
        try clickInSettingsWindow("Undo")
        try require("records from before the restore") { savedRecords(match: changed, in: store) ? true : nil }
        Self.report("undo brought the earlier records back")
    }

    private func savedRecords(match expected: TrackerData, in store: TrackerStore) -> Bool {
        guard let saved = try? store.load() else { return false }
        return saved.tasks == expected.tasks && saved.sessions == expected.sessions
    }

    private func choose(_ path: String, in action: String) throws {
        _ = try button(action)
        Self.report("\(action) panel open, front app \(frontApp), popover open: \(popoverIsOpen)")
        let before = focusedFrame
        press(5, [.maskCommand, .maskShift])
        try require("folder field") { focusedFrame != before && focusedFrame != nil ? true : nil }
        press(0, [.maskCommand])
        type(path)
        try require("typed path") { focusedValue?.hasSuffix(path) == true ? true : nil }
        pause(0.3)
        let field = focusedFrame
        press(36, [])
        try require("closed folder field") { focusedFrame != field ? true : nil }
        try finish(action)
    }

    private func finish(_ action: String) throws {
        try click(try button(action))
        try require("closed \(action) panel") { find(in: root) { isButton(action, $0) } == nil ? true : nil }
    }

    private func savedFile(_ kind: String, in folder: URL) throws -> URL {
        try require("\(kind) file") {
            try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                .first { $0.pathExtension == kind }
        }
    }

    private func expect(_ name: String, _ isRight: Bool) throws {
        guard isRight else { throw CheckFailure(description: "wrong \(name)") }
        Self.report("\(name) is right")
    }

    private func named(_ name: String) throws -> AXUIElement {
        try require(name) { find(in: root) { names($0).contains(name) } }
    }

    private func button(_ name: String) throws -> AXUIElement {
        try require("\(name) button") { find(in: root) { isButton(name, $0) } }
    }

    private func isButton(_ name: String, _ element: AXUIElement) -> Bool {
        role(element) == kAXButtonRole && names(element).contains(name)
    }

    private var focused: AXUIElement? { attribute(kAXFocusedUIElementAttribute, of: root) }

    private var focusedFrame: CGRect? { focused.flatMap { frame(of: $0) } }

    private var focusedValue: String? { focused.flatMap { attribute(kAXValueAttribute, of: $0) } }

    private func closeWithTheKeyboard() throws {
        press(13, [.maskCommand])
        try require("closed window") { settingsWindow == nil ? true : nil }
        guard !app.isTerminated, menuBarItem != nil else { throw CheckFailure(description: "the app left the menu bar") }
        Self.report("closed with Command-W, still in the menu bar")
    }

    private func openPopover() throws {
        try click(try require("menu bar item") { menuBarItem })
        try require("popover") { popoverIsOpen ? true : nil }
    }

    private var popoverIsOpen: Bool { find(in: root) { names($0).contains("Restart Cycle") } != nil }

    private func expectSettingsWindow(_ moment: String) throws {
        try require("settings window \(moment)") { settingsWindow }
        try require("settings window in front \(moment)") {
            !popoverIsOpen && frontApp == "PomodoroBar" && focusedWindowTitle == "Settings" && topWindowOwner == app.processIdentifier
                ? true : nil
        }
        Self.report("\(moment): front app \(frontApp), focused window \(focusedWindowTitle ?? "none")")
    }

    private var secondsSinceLaunch: TimeInterval { app.launchDate.map { -$0.timeIntervalSinceNow } ?? .infinity }

    private var frontApp: String { NSWorkspace.shared.frontmostApplication?.localizedName ?? "none" }

    private var menuBarItem: AXUIElement? {
        let bar: AXUIElement? = attribute("AXExtrasMenuBar", of: root)
        return bar.flatMap { children($0).first }
    }

    private var settingsWindow: AXUIElement? { window(titled: "Settings") }

    private func window(titled title: String) -> AXUIElement? {
        let windows: [AXUIElement] = attribute(kAXWindowsAttribute, of: root) ?? []
        return windows.first { attribute(kAXTitleAttribute, of: $0) == title }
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

    private var popoverFrame: CGRect? { windowFrame(onLayer: 101) }

    private var smallTimerFrame: CGRect? { windowFrame(onLayer: 3) }

    private var coverFrame: CGRect? { windowFrame(onLayer: 1000) }

    private func windowFrame(onLayer layer: Int) -> CGRect? {
        windowList
            .first { window in
                window[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier
                    && window[kCGWindowLayer as String] as? Int == layer
            }
            .flatMap { $0[kCGWindowBounds as String] as? NSDictionary }
            .flatMap { CGRect(dictionaryRepresentation: $0 as CFDictionary) }
    }

    private var appWindows: [(layer: Int, bounds: CGRect)] {
        windowList
            .filter { $0[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier }
            .map { window in
                let bounds = (window[kCGWindowBounds as String] as? NSDictionary)
                    .flatMap { CGRect(dictionaryRepresentation: $0 as CFDictionary) } ?? .zero
                return (window[kCGWindowLayer as String] as? Int ?? 0, bounds)
            }
    }

    private var windowsOnScreen: [String] {
        appWindows.map { "layer \($0.layer) \($0.bounds)" }
    }

    private func menuIsOnScreen(around item: CGRect) -> Bool {
        appWindows.contains { layer, bounds in
            abs(bounds.midX - item.midX) < 20 && bounds.minY <= item.minY && item.maxY <= bounds.maxY
                && (layer == 102 || (layer == 101 && !popoverIsOpen))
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
        let attributes = [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, kAXPlaceholderValueAttribute]
        var values: CFArray?
        AXUIElementCopyMultipleAttributeValues(element, attributes as CFArray, AXCopyMultipleAttributeOptions(), &values)
        return (values as? [Any] ?? []).compactMap { $0 as? String }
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

    private func steadyFrame(of element: AXUIElement) throws -> CGRect {
        var last: CGRect?
        return try require("steady position for \(names(element))") {
            let previous = last
            pause(0.1)
            last = frame(of: element)
            return last == previous ? last : nil
        }
    }

    private func click(_ element: AXUIElement, with button: CGMouseButton = .left, times: Int = 1) throws {
        let steady = try steadyFrame(of: element)
        if role(element) == kAXMenuItemRole {
            try require("menu on screen around \(names(element)) at \(steady)") { menuIsOnScreen(around: steady) ? true : nil }
        }
        let point = CGPoint(x: steady.midX, y: steady.midY)
        Self.report("clicking \(names(element)) at \(point), app windows \(windowsOnScreen)")
        click(at: point, with: button, times: times)
    }

    private func click(at point: CGPoint, with button: CGMouseButton = .left, times: Int = 1) {
        let presses: [CGEventType] = button == .right ? [.rightMouseDown, .rightMouseUp] : [.leftMouseDown, .leftMouseUp]
        let steps = [(CGEventType.mouseMoved, 0)] + (1...times).flatMap { count in presses.map { ($0, count) } }
        for (type, count) in steps { mouse(type, at: point, with: button, count: count) }
    }

    private func click(at point: CGPoint, holding modifier: CGEventFlags) {
        mouse(.mouseMoved, at: point)
        hold(modifier, isDown: true)
        mouse(.leftMouseDown, at: point, count: 1, holding: modifier)
        mouse(.leftMouseUp, at: point, count: 1, holding: modifier)
        pause(0.2)
        hold(modifier, isDown: false)
    }

    private func mouse(
        _ type: CGEventType, at point: CGPoint, with button: CGMouseButton = .left, count: Int = 0, holding flags: CGEventFlags = []
    ) {
        let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: button)
        event?.flags = flags
        event?.setIntegerValueField(.mouseEventClickState, value: Int64(count))
        event?.post(tap: .cghidEventTap)
        pause(0.05)
    }

    private func hold(_ modifier: CGEventFlags, isDown: Bool) {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode(of: modifier), keyDown: isDown)
        event?.flags = isDown ? modifier : []
        event?.post(tap: .cghidEventTap)
        pause(0.05)
    }

    private func keyCode(of modifier: CGEventFlags) -> CGKeyCode {
        switch modifier {
        case .maskCommand: return 55
        case .maskShift: return 56
        case .maskAlternate: return 58
        default: return 59
        }
    }

    private func press(_ key: CGKeyCode, _ modifiers: [CGEventFlags]) {
        let codes = modifiers.map(keyCode)
        let all = CGEventFlags(modifiers)
        var steps: [(CGKeyCode, Bool, CGEventFlags)] = codes.indices.map { (codes[$0], true, CGEventFlags(modifiers.prefix($0 + 1))) }
        steps += [(key, true, all), (key, false, all)]
        steps += codes.indices.reversed().map { (codes[$0], false, CGEventFlags(modifiers.prefix($0))) }
        for (code, isDown, flags) in steps {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: isDown)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
            pause(0.03)
        }
    }

    private func type(_ text: String) {
        for character in text {
            let units = Array(String(character).utf16)
            for isDown in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: isDown)
                event?.flags = []
                event?.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
                event?.post(tap: .cghidEventTap)
                pause(0.005)
            }
        }
    }

    private func pause(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
    }

    private func wait(upTo seconds: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date(timeIntervalSinceNow: seconds)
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
            Self.report("focused element \(focused.flatMap(role) ?? "none") \(focused.map(names) ?? [])")
            children(root).filter { role($0) != kAXMenuBarRole }.forEach { print(outline($0)) }
            throw CheckFailure(description: "no \(name)")
        }
        return found
    }

    private static func report(_ message: String) {
        print("[window check] \(message)")
        fflush(stdout)
    }
}
