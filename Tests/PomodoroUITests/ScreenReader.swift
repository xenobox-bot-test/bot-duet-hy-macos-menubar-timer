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
        try Settling.wait(name, isReady: { $0.contains { $0 != 255 } }) { try pixels(host) }

        let lines = try [2, 3, 4].flatMap { scale in
            try TextRecognizer.lines(in: draw(host, scale: scale)).map(\.text)
        }
        print("[screen] \(name) \(Int(host.bounds.width))x\(Int(host.bounds.height)): \(lines.joined(separator: " | "))")
        return lines.joined(separator: "\n")
    }

    private static func pixels(_ host: NSView) throws -> Data {
        try XCTUnwrap(draw(host, scale: 1).dataProvider?.data as Data?)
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
            bytesPerRow: Int(host.bounds.width) * scale * 4,
            bitsPerPixel: 32
        ))
        bitmap.size = host.bounds.size
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return try XCTUnwrap(bitmap.cgImage)
    }
}

func assertShows(_ screen: String, _ expected: [String], file: StaticString = #filePath, line: UInt = #line) {
    let shown = comparable(screen)
    for text in expected {
        XCTAssertTrue(shown.contains(comparable(text)), "\"\(text)\" is not on screen:\n\(screen)", file: file, line: line)
    }
}

private func comparable(_ text: String) -> String {
    text.replacingOccurrences(of: "O", with: "0")
        .replacingOccurrences(of: "/", with: "1")
        .replacingOccurrences(of: " ", with: "")
}
