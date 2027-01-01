import AppKit
import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class PopoverWindowTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PopoverWindowTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private let suite = "PopoverWindowTests-\(UUID().uuidString)"

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        UserDefaults().removePersistentDomain(forName: suite)
    }

    func testPopoverKeepsItsPlaceWhenTheKeyboardReturnsAndStartsAtTheTopOnceHidden() throws {
        let window = try popoverWindow(TimerController()) { [] }
        defer { window.close() }
        let scroll = try XCTUnwrap(window.contentView.flatMap(scrollView))
        let top = settledPosition(of: scroll)

        scroll.contentView.scroll(to: CGPoint(x: 0, y: top + 120))
        scroll.reflectScrolledClipView(scroll.contentView)
        XCTAssertEqual(settledPosition(of: scroll), top + 120, accuracy: 1)

        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        XCTAssertEqual(settledPosition(of: scroll), top + 120, accuracy: 1)

        XCTAssertFalse(window.occlusionState.contains(.visible))
        NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: window)
        XCTAssertEqual(settledPosition(of: scroll), top, accuracy: 1)
    }

    func testPopoverOpenedWithOptionStartsAndPausesInstead() throws {
        let controller = TimerController()
        var keys: NSEvent.ModifierFlags = []
        let window = try popoverWindow(controller) { keys }
        defer { window.close() }

        for held: NSEvent.ModifierFlags in [[], [.control, .option], [.command, .option]] {
            keys = held
            NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
            XCTAssertFalse(controller.timer.isRunning)
            XCTAssertEqual(window.alphaValue, 1)
        }

        keys = [.option, .capsLock]
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertEqual(window.alphaValue, 0)
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        XCTAssertTrue(controller.timer.isPaused)

        let deadline = Date(timeIntervalSinceNow: 3)
        while window.alphaValue < 1, Date() < deadline { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02)) }
        XCTAssertEqual(window.alphaValue, 1)
    }

    func testTimerInItsOwnWindowIgnoresAHeldOption() throws {
        let controller = TimerController()
        let window = try popoverWindow(controller, place: .window) { .option }
        defer { window.close() }
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        XCTAssertFalse(controller.timer.isRunning)
        XCTAssertEqual(window.alphaValue, 1)
    }

    private func popoverWindow(
        _ controller: TimerController,
        place: TimerPopover.Place = .popover(openWindow: nil),
        holding keys: @escaping () -> NSEvent.ModifierFlags
    ) throws -> NSWindow {
        var popover = TimerPopover(
            controller: controller,
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            goal: DailyGoal(defaults: try XCTUnwrap(UserDefaults(suiteName: suite))),
            maxHeight: 300,
            place: place,
            openSettings: {}
        )
        popover.heldKeys = keys
        let host = NSHostingView(rootView: popover)
        let frame = CGRect(x: -3000, y: -3000, width: 300, height: 300)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        return window
    }

    private func settledPosition(of scroll: NSScrollView) -> CGFloat {
        Settling.wait("popover position", isReady: { (_: CGFloat) in true }) { scroll.contentView.bounds.minY }
        return scroll.contentView.bounds.minY
    }

    private func scrollView(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView, (scroll.documentView?.frame.height ?? 0) > scroll.frame.height { return scroll }
        return view.subviews.lazy.compactMap { self.scrollView(in: $0) }.first
    }
}
