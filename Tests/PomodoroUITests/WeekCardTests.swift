import AppKit
import PomodoroCore
@testable import PomodoroUI
import ScreenText
import SwiftUI
import XCTest

@MainActor
final class WeekCardTests: XCTestCase {
    private let date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let english = Locale(identifier: "en_US")
    private let gmt = TimeZone(identifier: "GMT")!

    private func sessions(_ daysAgo: [Double]) -> [SessionRecord] {
        daysAgo.map { SessionRecord(phase: .focus, duration: 3000, endedAt: date - $0 * 24 * 3600) }
    }

    private func chart(_ sessions: [SessionRecord], copy: @escaping (CGImage) -> Void) -> some View {
        WeekChart(sessions: sessions, now: date, focusesPerDay: 2, copyImage: copy)
            .frame(width: 268)
            .environment(\.locale, english)
            .environment(\.timeZone, gmt)
    }

    func testButtonCopiesTheShownWeekWithoutTaskNames() throws {
        var images: [CGImage] = []
        let view = chart(sessions([0, 0, 2, 9])) { images.append($0) }
        let after = AccessibilityReader.read("week image", view, after: [.press("Copy these 7 days as an image")])
        XCTAssertTrue(after.contains { $0.contains("Copied") })
        let image = try XCTUnwrap(images.first)
        XCTAssertEqual(images.count, 1)
        XCTAssertEqual(image.width, 720)
        let shown = try TextRecognizer.lines(in: image).map(\.text).joined(separator: "\n")
        print("[screen] week image \(image.width)x\(image.height): \(shown)")
        assertShows(shown, ["3 sessions", "May 3", "Goal reached on 1 of 7 days", "more than the 7 days before"])
    }

    func testEarlierWeekIsCopiedAfterTurningToIt() throws {
        var images: [CGImage] = []
        let view = chart(sessions([0, 9])) { images.append($0) }
        let after = AccessibilityReader.read("earlier week image", view, after: [
            .press("Copy these 7 days as an image"), .press("Previous 7 days")
        ])
        XCTAssertTrue(after.contains { $0.contains("Copy these 7 days as an image") })
        _ = AccessibilityReader.read("earlier week image copied", view, after: [
            .press("Previous 7 days"), .press("Copy these 7 days as an image")
        ])
        let shown = try TextRecognizer.lines(in: try XCTUnwrap(images.last)).map(\.text).joined(separator: "\n")
        assertShows(shown, ["Apr 26", "1 session"])
    }

    func testCopiedImageHasTheSizeItIsShownAt() throws {
        let days = DailyStatistics.recentDays(7, endingAt: date, sessions: sessions([0]))
        let card = WeekCard(days: days, focusesPerDay: 0, notes: [])
        let image = try XCTUnwrap(card.image(strings: .main, locale: english, timeZone: gmt))
        let corner = try XCTUnwrap(NSBitmapImageRep(cgImage: image).colorAt(x: 2, y: 2)?.usingColorSpace(.sRGB))
        XCTAssertGreaterThan(min(corner.redComponent, corner.greenComponent, corner.blueComponent, corner.alphaComponent), 0.98)
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        Clipboard.copy(image, to: pasteboard)
        XCTAssertNotNil(pasteboard.data(forType: .png))
        let pasted = try XCTUnwrap(NSImage(pasteboard: pasteboard))
        XCTAssertEqual(pasted.size.width, 360, accuracy: 1)
    }

    func testWeekWithoutFocusHasNothingToCopy() {
        var count = 0
        _ = AccessibilityReader.read("empty week image", chart([]) { _ in count += 1 }, after: [.press("Copy these 7 days as an image")])
        XCTAssertEqual(count, 0)
    }
}
