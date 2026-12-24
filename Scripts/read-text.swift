import Foundation
import Vision

let request = VNRecognizeTextRequest()
request.recognitionLevel = .accurate
request.recognitionLanguages = ["en-US"]
request.usesLanguageCorrection = false
try VNImageRequestHandler(url: URL(fileURLWithPath: CommandLine.arguments[1])).perform([request])
for result in request.results ?? [] {
    guard let text = result.topCandidates(1).first?.string else { continue }
    let left = Int(result.boundingBox.minX * 100)
    let top = Int((1 - result.boundingBox.maxY) * 100)
    print("x\(left)% y\(top)% \(text)")
}
