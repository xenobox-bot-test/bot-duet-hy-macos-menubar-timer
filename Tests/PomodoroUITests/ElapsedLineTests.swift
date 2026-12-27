import AppKit
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class ElapsedLineTests: XCTestCase {
    private func filledTenths(at progress: Double) throws -> Int {
        let line = ElapsedLine(progress: progress, tint: .red).frame(width: 100)
        let image = try XCTUnwrap(ImageRenderer(content: line).cgImage)
        let bitmap = NSBitmapImageRep(cgImage: image)
        XCTAssertEqual(image.width, 100)
        XCTAssertEqual(image.height, 3)
        return stride(from: 5, to: 100, by: 10).filter { x in
            (bitmap.colorAt(x: x, y: 1)?.alphaComponent ?? 0) > 0.9
        }.count
    }

    func testLineGrowsFromTheLeftWithTheTimeThatHasPassed() throws {
        for (progress, tenths) in [(0, 0), (0.3, 3), (0.5, 5), (1, 10), (-1, 0), (7, 10)] {
            let filled = try filledTenths(at: progress)
            XCTAssertEqual(filled, tenths, "\(progress)")
        }
    }
}
