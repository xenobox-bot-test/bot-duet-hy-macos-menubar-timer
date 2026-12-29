import Foundation

public enum SoftNoise {
    public static let sampleRate = 22_050
    public static let seconds = 20
    static let loudness: Float = 1.75

    public static func wave() -> Data {
        wave(of: samples())
    }

    static func samples(count: Int = sampleRate * seconds, overlap: Int = sampleRate) -> [Int16] {
        var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
        var level: Float = 0
        let raw = (0..<count + overlap).map { _ in
            seed ^= seed << 13
            seed ^= seed >> 7
            seed ^= seed << 17
            let white = Float(seed >> 40) / Float(1 << 23) - 1
            level = (level + 0.02 * white) / 1.02
            return level
        }
        return (0..<count).map { index in
            var sample = raw[index]
            if index < overlap {
                let share = Float(index) / Float(overlap)
                sample = raw[count + index] * (1 - share).squareRoot() + sample * share.squareRoot()
            }
            return Int16(max(-1, min(1, sample * loudness)) * Float(Int16.max))
        }
    }

    static func wave(of samples: [Int16]) -> Data {
        let size = UInt32(samples.count * 2)
        var data = Data()
        func add(_ number: some FixedWidthInteger) {
            withUnsafeBytes(of: number.littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: "RIFF".utf8)
        add(36 + size)
        data.append(contentsOf: "WAVEfmt ".utf8)
        add(UInt32(16))
        add(UInt16(1))
        add(UInt16(1))
        add(UInt32(sampleRate))
        add(UInt32(sampleRate * 2))
        add(UInt16(2))
        add(UInt16(16))
        data.append(contentsOf: "data".utf8)
        add(size)
        samples.map(\.littleEndian).withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }
}
