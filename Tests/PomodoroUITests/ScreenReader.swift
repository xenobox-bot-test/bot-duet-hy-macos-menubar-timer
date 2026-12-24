import AppKit
import ScreenText
import SwiftUI
import XCTest

@MainActor
enum ScreenReader {
    static func read(_ name: String, _ view: some View) throws -> String {
        let host = NSHostingView(rootView: view.padding(40).background(Color.white))
        host.appearance = NSAppearance(named: .aqua)
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        let window = NSWindow(
            contentRect: host.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))

        let lines = try [2, 3, 4].flatMap { scale in
            try TextRecognizer.lines(in: draw(host, scale: scale)).map(\.text)
        }
        print("[screen] \(name) \(Int(host.bounds.width))x\(Int(host.bounds.height)): \(lines.joined(separator: " | "))")
        return lines.joined(separator: "\n")
    }

    private static func draw(_ host: NSView, scale: Int) throws -> CGImage {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(host.bounds.width) * scale,
            pixelsHigh: Int(host.bounds.height) * scale,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ))
        bitmap.size = host.bounds.size
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return try XCTUnwrap(bitmap.cgImage)
    }
}

func assertShows(_ screen: String, _ expected: [String], file: StaticString = #filePath, line: UInt = #line) {
    let screenWithZeros = screen.replacingOccurrences(of: "O", with: "0")
    for text in expected {
        XCTAssertTrue(screenWithZeros.contains(text.replacingOccurrences(of: "O", with: "0")), "\"\(text)\" is not on screen:\n\(screen)", file: file, line: line)
    }
}
