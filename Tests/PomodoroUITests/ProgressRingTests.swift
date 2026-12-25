import AppKit
import PomodoroCore
@testable import PomodoroUI
import XCTest

final class ProgressRingTests: XCTestCase {
    private let scale = 4

    private func alpha(_ image: NSImage) throws -> (Double, Double) -> CGFloat {
        let pixels = Int(ProgressRing.side) * scale
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixels,
            pixelsHigh: pixels,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: pixels * 4,
            bitsPerPixel: 32
        ))
        bitmap.size = image.size
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(in: NSRect(origin: .zero, size: image.size))
        return { x, y in
            bitmap.colorAt(x: Int(x * Double(pixels)), y: Int(y * Double(pixels)))?.alphaComponent ?? -1
        }
    }

    private func quarters(at progress: Double) throws -> [Bool] {
        let ink = try alpha(ProgressRing.image(progress: progress, center: .empty))
        let near = 0.5 - 0.42 * 0.5.squareRoot()
        let far = 1 - near
        return [(far, near), (far, far), (near, far), (near, near)].map { ink($0.0, $0.1) > 0.9 }
    }

    func testRingFillsClockwiseFromTheTop() throws {
        XCTAssertEqual(try quarters(at: 0), [false, false, false, false])
        XCTAssertEqual(try quarters(at: 0.25), [true, false, false, false])
        XCTAssertEqual(try quarters(at: 0.5), [true, true, false, false])
        XCTAssertEqual(try quarters(at: 0.75), [true, true, true, false])
        XCTAssertEqual(try quarters(at: 1), [true, true, true, true])
        XCTAssertEqual(try quarters(at: 7), [true, true, true, true])
        XCTAssertEqual(try quarters(at: -1), [false, false, false, false])
    }

    func testCenterTellsFocusBreakAndPauseApart() throws {
        let dot = try alpha(ProgressRing.image(progress: 0.5, center: .dot))
        let empty = try alpha(ProgressRing.image(progress: 0.5, center: .empty))
        let pause = try alpha(ProgressRing.image(progress: 0.5, center: .pause))
        XCTAssertGreaterThan(dot(0.5, 0.5), 0.9)
        XCTAssertEqual(empty(0.5, 0.5), 0)
        XCTAssertEqual(pause(0.5, 0.5), 0)
        XCTAssertGreaterThan(pause(0.39, 0.5), 0.9)
        XCTAssertGreaterThan(pause(0.6, 0.5), 0.9)
    }

    func testCenterFollowsTheTimer() {
        let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var timer = PomodoroTimer()
        timer.start(at: now)
        XCTAssertEqual(ProgressRing.center(for: timer), .dot)
        timer.pause(at: now + 60)
        XCTAssertEqual(ProgressRing.center(for: timer), .pause)
        timer.skip(at: now + 61)
        timer.start(at: now + 62)
        XCTAssertEqual(ProgressRing.center(for: timer), .empty)
    }

    func testRingFollowsTheMenuBarColor() {
        XCTAssertTrue(ProgressRing.image(progress: 0.5, center: .dot).isTemplate)
    }
}
