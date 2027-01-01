import XCTest
@testable import PomodoroCore

final class SessionCalendarTests: XCTestCase {
    private let endedAt = Date(timeIntervalSince1970: 1_798_156_800)

    private func lines(_ data: TrackerData) -> [String] {
        SessionCalendar.text(from: data).components(separatedBy: "\r\n")
    }

    func testEachFocusBecomesAnEventAndBreaksAreLeftOut() throws {
        let task = TaskItem(title: "보고서 쓰기")
        let sessions = [
            SessionRecord(phase: .focus, duration: 1500, endedAt: endedAt, taskID: task.id, timeZoneIdentifier: "Asia/Seoul"),
            SessionRecord(phase: .shortBreak, duration: 300, endedAt: endedAt + 300),
            SessionRecord(phase: .focus, duration: 3000, endedAt: endedAt + 3300),
            SessionRecord(phase: .focus, duration: 60, endedAt: endedAt + 3600, taskID: UUID())
        ]
        let text = SessionCalendar.text(from: TrackerData(tasks: [task], sessions: sessions))
        XCTAssertTrue(text.hasPrefix("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:"))
        XCTAssertTrue(text.hasSuffix("END:VEVENT\r\nEND:VCALENDAR\r\n"))
        XCTAssertTrue(text.contains("""
            BEGIN:VEVENT
            UID:focus-1798155300@pomodorobar
            DTSTAMP:20261225T000000Z
            DTSTART:20261224T233500Z
            DTEND:20261225T000000Z
            SUMMARY:보고서 쓰기
            TRANSP:TRANSPARENT
            END:VEVENT

            """.replacingOccurrences(of: "\n", with: "\r\n")))
        let all = lines(TrackerData(tasks: [task], sessions: sessions))
        XCTAssertEqual(all.filter { $0 == "BEGIN:VEVENT" }.count, 3)
        XCTAssertEqual(all.filter { $0.hasPrefix("SUMMARY:") }, ["SUMMARY:보고서 쓰기", "SUMMARY:Focus", "SUMMARY:Deleted task"])
        XCTAssertEqual(Set(all.filter { $0.hasPrefix("UID:") }).count, 3)
    }

    func testSpecialCharactersAreEscaped() {
        let task = TaskItem(title: "Plan, then write; C:\\notes")
        let session = SessionRecord(phase: .focus, duration: 1500, endedAt: endedAt, taskID: task.id, note: "One\r\ntwo, three")
        let all = lines(TrackerData(tasks: [task], sessions: [session]))
        XCTAssertTrue(all.contains("SUMMARY:Plan\\, then write\\; C:\\\\notes"))
        XCTAssertTrue(all.contains("DESCRIPTION:One\\ntwo\\, three"))
    }

    func testLongLinesAreFoldedBetweenCharacters() {
        let title = String(repeating: "가나다라마 👨‍👩‍👧 ", count: 12)
        let task = TaskItem(title: title)
        let text = SessionCalendar.text(from: TrackerData(
            tasks: [task],
            sessions: [SessionRecord(phase: .focus, duration: 1500, endedAt: endedAt, taskID: task.id)]
        ))
        XCTAssertTrue(text.components(separatedBy: "\r\n").allSatisfy { $0.utf8.count <= 75 })
        XCTAssertTrue(text.contains("\r\n "))
        XCTAssertTrue(text.replacingOccurrences(of: "\r\n ", with: "").contains("SUMMARY:\(title)\r\n"))
    }

    func testFormatsWriteTheirOwnFile() {
        let data = TrackerData(sessions: [SessionRecord(phase: .focus, duration: 1500, endedAt: endedAt)])
        XCTAssertEqual(ExportFormat.allCases.map(\.fileExtension), ["csv", "ics"])
        XCTAssertEqual(ExportFormat.csv.fileContents(from: data), SessionCSV.fileContents(from: data))
        XCTAssertEqual(ExportFormat.calendar.fileContents(from: data), Data(SessionCalendar.text(from: data).utf8))
    }
}
