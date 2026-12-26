import XCTest
@testable import PomodoroCore

final class CustomLengthTests: XCTestCase {
    private let origin = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func configuration(focus: TimeInterval, perLongBreak: Int = 4) -> TimerConfiguration {
        TimerConfiguration(
            focusDuration: focus,
            shortBreakDuration: 20,
            longBreakDuration: 60,
            focusesPerLongBreak: perLongBreak
        )
    }

    func testPresetChangesOnlyTheThreeLengths() throws {
        let mine = TimerConfiguration(
            focusDuration: 40 * 60,
            shortBreakDuration: 7 * 60,
            longBreakDuration: 20 * 60,
            focusesPerLongBreak: 3,
            startsBreaksAutomatically: true,
            startsFocusAutomatically: false
        )
        XCTAssertFalse(LengthPreset.all.contains { $0.matches(mine) })
        let long = try XCTUnwrap(LengthPreset.all.last)
        let changed = long.applied(to: mine)
        XCTAssertEqual(changed, TimerConfiguration(
            focusDuration: 50 * 60,
            shortBreakDuration: 10 * 60,
            longBreakDuration: 30 * 60,
            focusesPerLongBreak: 3,
            startsBreaksAutomatically: true,
            startsFocusAutomatically: false
        ))
        XCTAssertEqual(LengthPreset.all.filter { $0.matches(changed) }, [long])
        XCTAssertEqual(LengthPreset.all.filter { $0.matches(.standard) }.map(\.focusMinutes), [25])
    }

    func testIdlePhaseUsesNewLengthImmediately() {
        var timer = PomodoroTimer(configuration: configuration(focus: 100))
        timer.updateConfiguration(configuration(focus: 40))
        XCTAssertEqual(timer.remaining(at: origin), 40)
    }

    func testRunningPhaseKeepsLengthItStartedWith() {
        var timer = PomodoroTimer(configuration: configuration(focus: 100))
        timer.start(at: origin)
        timer.updateConfiguration(configuration(focus: 40))
        XCTAssertEqual(timer.remaining(at: origin + 30), 70)
        XCTAssertNil(timer.tick(at: origin + 40))
        XCTAssertEqual(timer.tick(at: origin + 100)?.duration, 100)
        timer.skip(at: origin + 100)
        XCTAssertEqual(timer.remaining(at: origin + 100), 40)
    }

    func testPausedPhaseKeepsLengthUntilReset() {
        var timer = PomodoroTimer(configuration: configuration(focus: 100))
        timer.start(at: origin)
        timer.pause(at: origin + 10)
        timer.updateConfiguration(configuration(focus: 40))
        XCTAssertEqual(timer.remaining(at: origin + 10), 90)
        timer.resetPhase()
        XCTAssertEqual(timer.remaining(at: origin + 10), 40)
    }

    func testLoweringLongBreakCountTakesEffectOnNextFocus() {
        var timer = PomodoroTimer(configuration: configuration(focus: 100))
        timer.start(at: origin)
        timer.tick(at: origin + 100)
        timer.skip(at: origin + 100)
        timer.updateConfiguration(configuration(focus: 100, perLongBreak: 1))
        timer.start(at: origin + 100)
        timer.tick(at: origin + 200)
        XCTAssertEqual(timer.phase, .longBreak)
    }

    func testOneSecondPhaseBoundary() {
        var timer = PomodoroTimer(configuration: configuration(focus: 1))
        timer.start(at: origin)
        XCTAssertNil(timer.tick(at: origin + 0.999))
        XCTAssertEqual(RemainingTimeFormatter.string(from: timer.remaining(at: origin + 0.999)), "00:01")
        XCTAssertEqual(timer.tick(at: origin + 1)?.endedAt, origin + 1)
    }

    func testPauseAtExactEndCompletes() {
        var timer = PomodoroTimer(configuration: configuration(focus: 100))
        timer.start(at: origin)
        XCTAssertEqual(timer.pause(at: origin + 100)?.endedAt, origin + 100)
        XCTAssertEqual(timer.phase, .shortBreak)
    }

    func testConfigurationRoundTripsThroughDefaults() throws {
        let suite = "PomodoroCoreTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: suite) }
        let store = ConfigurationStore(defaults: defaults)
        XCTAssertEqual(store.load(), .standard)
        store.save(configuration(focus: 3000, perLongBreak: 3))
        XCTAssertEqual(store.load(), configuration(focus: 3000, perLongBreak: 3))
    }

    func testDecodedConfigurationIsClamped() throws {
        let json = #"{"focusDuration":-1,"shortBreakDuration":0,"longBreakDuration":5,"focusesPerLongBreak":0}"#
        let decoded = try JSONDecoder().decode(TimerConfiguration.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.focusDuration, 1)
        XCTAssertEqual(decoded.shortBreakDuration, 1)
        XCTAssertEqual(decoded.longBreakDuration, 5)
        XCTAssertEqual(decoded.focusesPerLongBreak, 1)
    }
}
