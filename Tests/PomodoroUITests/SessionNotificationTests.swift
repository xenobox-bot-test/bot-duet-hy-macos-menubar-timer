import PomodoroCore
@testable import PomodoroUI
import UserNotifications
import XCTest

final class SessionNotificationTests: XCTestCase {
    private let offer = StartOffer(phase: .shortBreak, madeAt: Date(timeIntervalSinceReferenceDate: 800_000_000))

    private func korean() throws -> Strings {
        let resources = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Resources/ko.lproj")
        return Strings(bundle: try XCTUnwrap(Bundle(url: resources)))
    }

    private func button(for phase: SessionPhase, in strings: Strings) throws -> UNNotificationAction {
        let alert = SessionAlert(
            completed: .focus,
            next: phase,
            startOffer: StartOffer(phase: phase, madeAt: offer.madeAt)
        )
        let identifier = SessionNotification.content(for: alert).categoryIdentifier
        let category = SessionNotification.categories(in: strings).first { $0.identifier == identifier }
        let actions = try XCTUnwrap(category).actions
        XCTAssertEqual(actions.count, 1)
        return try XCTUnwrap(actions.first)
    }

    func testEachPhaseGetsItsOwnStartButton() throws {
        for (strings, focus, rest) in [(Strings.main, "Start focus", "Start break"), (try korean(), "집중 시작", "휴식 시작")] {
            XCTAssertEqual(try button(for: .focus, in: strings).title, focus)
            XCTAssertEqual(try button(for: .shortBreak, in: strings).title, rest)
            XCTAssertEqual(try button(for: .longBreak, in: strings).title, rest)
        }
    }

    func testOnlyTheButtonStartsThePhase() throws {
        let content = SessionNotification.content(
            for: SessionAlert(completed: .focus, next: .shortBreak, startOffer: offer)
        )
        XCTAssertEqual(content.body, "Time for a short break.")
        let action = try button(for: .shortBreak, in: .main).identifier
        XCTAssertEqual(SessionNotification.acceptedOffer(action: action, userInfo: content.userInfo), offer)
        for other in [UNNotificationDefaultActionIdentifier, UNNotificationDismissActionIdentifier] {
            XCTAssertNil(SessionNotification.acceptedOffer(action: other, userInfo: content.userInfo))
        }
    }

    func testTurningSoundOffChangesOnlyTheSound() {
        let alert = SessionAlert(completed: .focus, next: .shortBreak, startOffer: offer)
        let loud = SessionNotification.content(for: alert)
        let quiet = SessionNotification.content(for: alert, playsSound: false)
        XCTAssertEqual(loud.sound, .default)
        XCTAssertNil(quiet.sound)
        XCTAssertEqual(SessionNotification.presentation(of: loud), [.banner, .sound])
        XCTAssertEqual(SessionNotification.presentation(of: quiet), [.banner])
        XCTAssertEqual(quiet.title, loud.title)
        XCTAssertEqual(quiet.body, loud.body)
        XCTAssertEqual(quiet.categoryIdentifier, loud.categoryIdentifier)
        XCTAssertEqual(StartOffer(userInfo: quiet.userInfo), offer)
    }

    func testNoButtonWithoutAnOffer() {
        let content = SessionNotification.content(
            for: SessionAlert(completed: .shortBreak, next: .focus, nextHasStarted: true)
        )
        XCTAssertEqual(content.categoryIdentifier, "")
        XCTAssertNil(SessionNotification.acceptedOffer(action: "start", userInfo: content.userInfo))
    }
}
