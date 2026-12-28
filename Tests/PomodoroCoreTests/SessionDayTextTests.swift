import XCTest
@testable import PomodoroCore

final class SessionDayTextTests: XCTestCase {
    private let report = TaskItem(title: "Write report")
    private let nine = Date(timeIntervalSince1970: 1_798_156_800)

    private func session(
        _ phase: SessionPhase = .focus,
        endingAfter minutes: Double,
        length: Double = 25,
        _ taskID: UUID? = nil,
        zone: String = "Asia/Seoul",
        note: String? = nil,
        interruptions: Int? = nil
    ) -> SessionRecord {
        SessionRecord(
            phase: phase,
            duration: length * 60,
            endedAt: nine + minutes * 60,
            taskID: taskID,
            timeZoneIdentifier: zone,
            note: note,
            interruptions: interruptions
        )
    }

    private func text(_ sessions: [SessionRecord]) -> String? {
        SessionDayText.text(of: sessions, tasks: [report], date: "Fri, Dec 25, 2026", locale: Locale(identifier: "en_US"))?
            .replacingOccurrences(of: "\u{202F}", with: " ")
    }

    func testListsFocusInTheOrderOfTheDay() {
        XCTAssertEqual(text([
            session(endingAfter: 25, report.id, note: "Outline"),
            session(.shortBreak, endingAfter: 30, length: 5),
            session(endingAfter: 95, length: 65, UUID(), interruptions: 2),
            session(endingAfter: 125)
        ]), """
        Fri, Dec 25, 2026: 3 sessions, 1 h 55 min
        - 9:00 AM–9:25 AM Write report (25 min)
          - Outline
        - 9:30 AM–10:35 AM Deleted task (1 h 5 min, Interrupted: 2)
        - 10:40 AM–11:05 AM No task (25 min)
        """)
    }

    func testTimesAreTheOnesWhereTheSessionHappened() {
        XCTAssertEqual(text([session(endingAfter: 25, zone: "America/New_York")]), """
        Fri, Dec 25, 2026: 1 session, 25 min
        - 7:00 PM–7:25 PM No task (25 min)
        """)
    }

    func testADayWithoutFocusHasNoText() {
        XCTAssertNil(text([]))
        XCTAssertNil(text([session(.longBreak, endingAfter: 15, length: 15)]))
    }
}
