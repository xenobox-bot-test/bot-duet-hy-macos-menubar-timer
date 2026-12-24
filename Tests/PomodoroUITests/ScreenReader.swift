import AppKit
import SwiftUI
import Vision
import XCTest

@MainActor
enum ScreenReader {
    static func read(_ name: String, _ view: some View) throws -> String {
        let host = NSHostingView(rootView: view.padding(12).background(Color.white))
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

        let scale = 3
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

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: XCTUnwrap(bitmap.cgImage)).perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        print("[screen] \(name) \(Int(host.bounds.width))x\(Int(host.bounds.height)): \(lines.joined(separator: " | "))")
        return lines.joined(separator: "\n")
    }
}

func assertShows(_ screen: String, _ expected: [String], file: StaticString = #filePath, line: UInt = #line) {
    for text in expected {
        XCTAssertTrue(screen.contains(text), "\"\(text)\" is not on screen:\n\(screen)", file: file, line: line)
    }
}
