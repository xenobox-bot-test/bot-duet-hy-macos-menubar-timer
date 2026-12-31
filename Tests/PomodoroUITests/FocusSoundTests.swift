import AVFoundation
import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class FocusSoundTests: XCTestCase {
    private final class Sound: LoopingSound {
        var isPlaying = false
        var steps: [String] = []
        var volumes: [Float] = []

        func fadeIn(to volume: Float) {
            isPlaying = true
            volumes.append(volume)
            steps.append("in")
        }

        func fadeOut() { steps.append("out") }

        func stop() {
            isPlaying = false
            steps.append("stop")
        }
    }

    private let suite = "FocusSoundTests-\(UUID().uuidString)"
    private lazy var sound = Sound()
    private var timesMade = 0
    private var isOn = true
    private var level = FocusSoundLevel.loud
    private lazy var controller = TimerController()
    private lazy var focusSound = FocusSound(
        controller: controller,
        isOn: { [unowned self] in self.isOn },
        level: { [unowned self] in self.level },
        makeSound: { [unowned self] in
            self.timesMade += 1
            return self.sound
        }
    )

    override func tearDown() async throws {
        UserDefaults().removePersistentDomain(forName: suite)
    }

    private func update(times: Int = 3) {
        for _ in 0..<times { focusSound.update() }
    }

    func testPlaysOnlyWhileFocusRuns() {
        update()
        XCTAssertEqual(timesMade, 0)
        controller.toggle()
        update()
        XCTAssertEqual(sound.steps, ["in"])
        controller.toggle()
        update()
        XCTAssertEqual(sound.steps, ["in", "out", "stop"])
        controller.toggle()
        update()
        controller.skip()
        update()
        XCTAssertTrue(controller.timer.phase.isBreak)
        controller.toggle()
        update()
        XCTAssertEqual(sound.steps, ["in", "out", "stop", "in", "out", "stop"])
        XCTAssertEqual(timesMade, 1)
    }

    func testComesBackWhileItFadesOut() {
        controller.toggle()
        update()
        isOn = false
        update(times: 1)
        isOn = true
        update()
        XCTAssertEqual(sound.steps, ["in", "out", "in"])
        XCTAssertTrue(sound.isPlaying)
    }

    func testTheVolumeChangesWhileItPlaysAndIsKeptForTheNextFocus() {
        controller.toggle()
        update()
        level = .quiet
        update()
        XCTAssertEqual(sound.steps, ["in", "in"])
        XCTAssertEqual(sound.volumes, [1, 0.25])
        controller.toggle()
        update()
        controller.toggle()
        update()
        XCTAssertEqual(sound.steps, ["in", "in", "out", "stop", "in"])
        XCTAssertEqual(sound.volumes, [1, 0.25, 0.25])
    }

    func testStaysSilentWhenTurnedOff() {
        isOn = false
        controller.toggle()
        update()
        XCTAssertEqual(timesMade, 0)
    }

    func testTheMacCanReadTheNoise() throws {
        let player = try XCTUnwrap(AVAudioPlayer.softNoise())
        XCTAssertEqual(player.duration, TimeInterval(SoftNoise.seconds), accuracy: 0.01)
        XCTAssertEqual(player.numberOfLoops, -1)
        XCTAssertEqual(player.volume, 0)
    }

    func testButtonTurnsTheSoundOnAndKeepsIt() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let preferences = AppPreferences(defaults: defaults)
        XCTAssertFalse(preferences.playsFocusSound)
        let lines = AccessibilityReader.read(
            "focus sound",
            FocusSoundButton(preferences: preferences),
            after: [.press("Soft noise during focus")]
        )
        XCTAssertTrue(lines.contains { $0.contains("Soft noise during focus") }, "\(lines)")
        XCTAssertTrue(AppPreferences(defaults: defaults).playsFocusSound)
        XCTAssertEqual(AppPreferences(defaults: defaults).focusSoundLevel, .loud)
        preferences.setFocusSoundLevel(.quiet)
        XCTAssertEqual(AppPreferences(defaults: defaults).focusSoundLevel, .quiet)
        for symbol in ["speaker.wave.2.fill", "speaker.slash"] {
            XCTAssertNotNil(NSImage(systemSymbolName: symbol, accessibilityDescription: nil))
        }
    }
}
