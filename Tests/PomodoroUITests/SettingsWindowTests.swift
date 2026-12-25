import AppKit
import Observation
import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
@Observable
private final class Notice {
    var isShown = false
}

private struct NoticeView: View {
    let notice: Notice

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(width: 308, height: 200)
            if notice.isShown { Color.clear.frame(width: 308, height: 50) }
        }
        .fixedSize()
    }
}

@MainActor
final class SettingsWindowTests: XCTestCase {
    func testWindowGrowsWithItsContent() {
        let notice = Notice()
        let settings = SettingsWindow(NoticeView(notice: notice))
        settings.open()
        let window = settings.window
        defer { window.close() }
        XCTAssertEqual(window.contentLayoutRect.size, CGSize(width: 308, height: 200))
        notice.isShown = true
        let deadline = Date(timeIntervalSinceNow: 2)
        while window.contentLayoutRect.height != 250, Date() < deadline {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
        }
        XCTAssertEqual(window.contentLayoutRect.size, CGSize(width: 308, height: 250))
        XCTAssertEqual(window.contentViewController?.view.frame.size, CGSize(width: 308, height: 250))
    }

    private func press(_ characters: String, _ key: UInt16, in window: NSWindow) throws -> Bool {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: .command,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: key
        ))
        return window.performKeyEquivalent(with: event)
    }

    func testWindowOpensClosesAndOpensAgain() throws {
        let settings = SettingsWindow(Text("Content").frame(width: 308, height: 200))
        settings.open()
        let window = settings.window
        defer { window.close() }
        XCTAssertTrue(window.isVisible)
        XCTAssertEqual(window.title, "Settings")
        XCTAssertEqual(window.contentLayoutRect.width, 308)
        settings.open()
        XCTAssertTrue(settings.window === window)
        XCTAssertFalse(try press("e", 14, in: window))
        XCTAssertTrue(window.isVisible)
        XCTAssertTrue(try press("w", 13, in: window))
        XCTAssertFalse(window.isVisible)
        settings.open()
        XCTAssertTrue(settings.window === window)
        XCTAssertTrue(window.isVisible)
    }

    func testTitleIsKorean() throws {
        let resources = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Resources/ko.lproj")
        let strings = Strings(bundle: try XCTUnwrap(Bundle(url: resources)))
        XCTAssertEqual(SettingsWindow(Text("Content"), strings: strings).window.title, "설정")
    }
}
