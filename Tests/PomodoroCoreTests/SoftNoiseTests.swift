import XCTest
@testable import PomodoroCore

final class SoftNoiseTests: XCTestCase {
    private lazy var samples = SoftNoise.samples()

    private func strength(_ values: some Collection<Float>) -> Float {
        (values.reduce(0) { $0 + $1 * $1 } / Float(values.count)).squareRoot()
    }

    func testStaysSoftFromStartToEnd() {
        let values = samples.map { Float($0) / Float(Int16.max) }
        XCTAssertEqual(values.count, SoftNoise.sampleRate * SoftNoise.seconds)
        for second in 0..<SoftNoise.seconds {
            let part = strength(values[second * SoftNoise.sampleRate..<(second + 1) * SoftNoise.sampleRate])
            XCTAssertGreaterThan(part, 0.05, "second \(second)")
            XCTAssertLessThan(part, 0.2, "second \(second)")
        }
        XCTAssertLessThan(abs(values.reduce(0, +) / Float(values.count)), 0.02)
    }

    func testRumblesInsteadOfHissing() {
        let values = samples.map { Float($0) / Float(Int16.max) }
        let changes = zip(values.dropFirst(), values).map { $0 - $1 }
        XCTAssertLessThan(strength(changes), strength(values) / 4)
    }

    func testRepeatsWithoutAClick() throws {
        let steps = zip(samples.dropFirst(), samples).map { abs(Int($0) - Int($1)) }
        let seam = abs(Int(try XCTUnwrap(samples.first)) - Int(try XCTUnwrap(samples.last)))
        XCTAssertLessThanOrEqual(seam, try XCTUnwrap(steps.max()))
    }

    func testFileHoldsEverySample() {
        let wave = SoftNoise.wave(of: [1, -2])
        XCTAssertEqual(wave.count, 48)
        XCTAssertEqual(Array(wave[0..<4]), Array("RIFF".utf8))
        XCTAssertEqual(Array(wave[4..<8]), [40, 0, 0, 0])
        XCTAssertEqual(Array(wave[24..<28]), [0x22, 0x56, 0, 0])
        XCTAssertEqual(Array(wave[40..<48]), [4, 0, 0, 0, 1, 0, 0xFE, 0xFF])
        XCTAssertEqual(SoftNoise.wave().count, 44 + samples.count * 2)
    }
}
