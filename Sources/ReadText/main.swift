import AppKit
import ScreenText

guard
    let path = CommandLine.arguments.dropFirst().first,
    let image = NSImage(contentsOfFile: path)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
else { fatalError("usage: ReadText <image>") }

for line in try TextRecognizer.lines(in: image) {
    print("x\(Int(line.left * 100))% y\(Int(line.top * 100))% \(line.text)")
}
