import XCTest
@testable import PomodoroCore

final class SessionCSVTests: XCTestCase {
    private let seoul = TimeZone(identifier: "Asia/Seoul")!
    private let endedAt = Date(timeIntervalSince1970: 1_798_156_800)
    private let header = "Ended at,Time zone,Type,Minutes,Task,Note,Interruptions\r\n"

    private func text(_ titles: [String]) -> String {
        let tasks = titles.map { TaskItem(title: $0) }
        let sessions = tasks.map {
            SessionRecord(
                phase: .focus,
                duration: 1500,
                endedAt: endedAt,
                taskID: $0.id,
                timeZoneIdentifier: "Asia/Seoul"
            )
        }
        return SessionCSV.text(from: TrackerData(tasks: tasks, sessions: sessions))
    }

    func testNoSessionsWritesOnlyTheHeader() {
        XCTAssertEqual(SessionCSV.text(from: TrackerData()), header)
    }

    func testTaskNamesWithSpecialCharactersAreQuoted() {
        let prefix = "2026-12-25T09:00:00+09:00,Asia/Seoul,Focus,25,"
        XCTAssertEqual(
            text(["보고서 쓰기", "Plan, then write", "Say \"hi\"", "Two\nlines", "Windows\r\nlines"]),
            header
                + prefix + "보고서 쓰기,,\r\n"
                + prefix + "\"Plan, then write\",,\r\n"
                + prefix + "\"Say \"\"hi\"\"\",,\r\n"
                + prefix + "\"Two\nlines\",,\r\n"
                + prefix + "\"Windows\r\nlines\",,\r\n"
        )
    }

    func testEachSessionUsesTheTimeZoneItWasSavedWith() {
        let sessions = ["Asia/Seoul", "America/New_York", nil, "Asia/Seoul"].map {
            SessionRecord(phase: .longBreak, duration: 900, endedAt: endedAt, timeZoneIdentifier: $0)
        }
        XCTAssertEqual(
            SessionCSV.text(
                from: TrackerData(sessions: sessions),
                currentTimeZone: TimeZone(identifier: "Asia/Kolkata")!
            ),
            header
                + "2026-12-25T09:00:00+09:00,Asia/Seoul,Long break,15,,,\r\n"
                + "2026-12-24T19:00:00-05:00,America/New_York,Long break,15,,,\r\n"
                + "2026-12-25T05:30:00+05:30,Asia/Kolkata,Long break,15,,,\r\n"
                + "2026-12-25T09:00:00+09:00,Asia/Seoul,Long break,15,,,\r\n"
        )
    }

    func testRenamedDeletedAndPartialMinuteSessions() {
        let task = TaskItem(title: "New name")
        let sessions = [
            SessionRecord(phase: .focus, duration: 90, endedAt: endedAt, taskID: task.id),
            SessionRecord(phase: .shortBreak, duration: 300, endedAt: endedAt),
            SessionRecord(phase: .focus, duration: 1500, endedAt: endedAt, taskID: UUID())
        ]
        let prefix = "2026-12-25T09:00:00+09:00,Asia/Seoul,"
        XCTAssertEqual(
            SessionCSV.text(from: TrackerData(tasks: [task], sessions: sessions), currentTimeZone: seoul),
            header
                + prefix + "Focus,1.5,New name,,\r\n"
                + prefix + "Short break,5,,,\r\n"
                + prefix + "Focus,25,Deleted task,,\r\n"
        )
    }

    func testNotesHaveTheirOwnColumn() {
        let sessions = ["Outline, first draft", nil].map {
            SessionRecord(phase: .focus, duration: 1500, endedAt: endedAt, timeZoneIdentifier: "Asia/Seoul", note: $0)
        }
        let prefix = "2026-12-25T09:00:00+09:00,Asia/Seoul,Focus,25,,"
        XCTAssertEqual(
            SessionCSV.text(from: TrackerData(sessions: sessions)),
            header + prefix + "\"Outline, first draft\",\r\n" + prefix + ",\r\n"
        )
    }

    func testInterruptionsAreTheLastColumn() {
        let sessions = [3, nil].map {
            SessionRecord(phase: .focus, duration: 1500, endedAt: endedAt, timeZoneIdentifier: "Asia/Seoul", interruptions: $0)
        }
        let prefix = "2026-12-25T09:00:00+09:00,Asia/Seoul,Focus,25,,,"
        XCTAssertEqual(SessionCSV.text(from: TrackerData(sessions: sessions)), header + prefix + "3\r\n" + prefix + "\r\n")
    }

    func testFileStartsWithAByteOrderMarkSoSpreadsheetsReadKorean() {
        let contents = SessionCSV.fileContents(from: TrackerData())
        XCTAssertEqual(Array(contents.prefix(3)), [0xEF, 0xBB, 0xBF])
        XCTAssertEqual(String(decoding: contents.dropFirst(3), as: UTF8.self), header)
    }
}
