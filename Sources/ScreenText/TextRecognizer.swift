import CoreGraphics
import Vision

public struct RecognizedLine {
    public let text: String
    public let left: CGFloat
    public let top: CGFloat
}

public enum TextRecognizer {
    private static var level = VNRequestTextRecognitionLevel.accurate

    public static func lines(in image: CGImage) throws -> [RecognizedLine] {
        do {
            return try lines(in: image, level: level)
        } catch where level == .accurate {
            print("[ocr] accurate failed: \(error), using fast")
            level = .fast
            return try lines(in: image, level: level)
        }
    }

    private static func lines(
        in image: CGImage,
        level: VNRequestTextRecognitionLevel
    ) throws -> [RecognizedLine] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = level
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).compactMap { result in
            result.topCandidates(1).first.map {
                RecognizedLine(
                    text: $0.string,
                    left: result.boundingBox.minX,
                    top: 1 - result.boundingBox.maxY
                )
            }
        }
    }
}
