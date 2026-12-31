import AppKit
import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class PopoverPositionTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PopoverPositionTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private let suite = "PopoverPositionTests-\(UUID().uuidString)"

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        UserDefaults().removePersistentDomain(forName: suite)
    }

    func testPopoverKeepsItsPlaceWhenTheKeyboardReturnsAndStartsAtTheTopOnceHidden() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let popover = TimerPopover(
            controller: TimerController(),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            goal: DailyGoal(defaults: defaults),
            maxHeight: 300,
            openSettings: {}
        )
        let host = NSHostingView(rootView: popover)
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 300, height: 300), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        let scroll = try XCTUnwrap(scrollView(in: host))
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

    private func settledPosition(of scroll: NSScrollView) -> CGFloat {
        Settling.wait("popover position", isReady: { (_: CGFloat) in true }) { scroll.contentView.bounds.minY }
        return scroll.contentView.bounds.minY
    }

    private func scrollView(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView, (scroll.documentView?.frame.height ?? 0) > scroll.frame.height { return scroll }
        return view.subviews.lazy.compactMap { self.scrollView(in: $0) }.first
    }
}
