import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class AccessibilityTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "AccessibilityTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var tracker = Tracker(
        store: TrackerStore(fileURL: folder.appending(path: "tracker.json")),
        timeZone: { TimeZone(identifier: "Asia/Seoul")! }
    )
    private lazy var controller = TimerController(timeSource: TimeSource(
        date: { [unowned self] in self.date },
        uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
    ))

    private struct Language {
        let locale: Locale
        let strings: Strings
    }

    private let english = Language(locale: Locale(identifier: "en_US"), strings: .main)

    private func korean() throws -> Language {
        let resources = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Resources/ko.lproj")
        return Language(
            locale: Locale(identifier: "ko_KR"),
            strings: Strings(bundle: try XCTUnwrap(Bundle(url: resources)))
        )
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func pass(_ seconds: TimeInterval) {
        date += seconds
        controller.refresh()
    }

    private func read(_ name: String, _ view: some View, in language: Language) -> [String] {
        AccessibilityReader.read(
            name,
            view.environment(\.strings, language.strings).environment(\.locale, language.locale)
        )
    }

    private func assertReads(
        _ lines: [String],
        _ expected: [String],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        for text in expected {
            XCTAssertTrue(
                lines.contains { $0.contains(text) },
                "\"\(text)\" is not read:\n\(lines.joined(separator: "\n"))",
                file: file,
                line: line
            )
        }
    }

    private func popover() throws -> TimerPopover {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: folder.lastPathComponent))
        return TimerPopover(
            controller: controller,
            tracker: tracker,
            settings: ConfigurationStore(defaults: defaults),
            goal: DailyGoal(defaults: defaults),
            loginItem: LoginItem(service: LoginItemService(status: { .off }, register: {}, unregister: {})),
            maxHeight: 2000
        )
    }

    func testTimerIsReadAsTimeLeft() throws {
        controller.toggle()
        pass(30)
        assertReads(read("popover en", try popover(), in: english), [
            "Time left, 24 minutes, 30 seconds", "0 of 4 focus sessions done", "Reset", "Pause", "Skip"
        ])
        assertReads(read("popover ko", try popover(), in: try korean()), [
            "남은 시간, 24분 30초", "집중 4회 중 0회 완료", "초기화", "일시정지", "넘기기"
        ])
    }

    func testMenuBarLabelReadsPhaseAndTimeLeft() throws {
        let label = MenuBarLabel(controller: controller)
        assertReads(read("menu bar en", label, in: english), ["Focus, 25 minutes"])
        assertReads(read("menu bar ko", label, in: try korean()), ["집중, 25분"])
    }

    func testTaskButtonsNameTheirTask() throws {
        tracker.addTask(titled: "Write report")
        controller.onCompletion = tracker.record
        controller.toggle()
        pass(1500)
        let list = TaskListView(tracker: tracker).frame(width: 268)
        assertReads(read("tasks en", list, in: english), [
            "Write report, 1 focus session", "Mark Write report as done", "Rename Write report", "Delete Write report"
        ])
        assertReads(read("tasks ko", list, in: try korean()), [
            "Write report, 집중 1회", "Write report 완료로 표시", "Write report 이름 바꾸기", "Write report 지우기"
        ])
    }

    func testSessionRowsAreReadAsOneItemWithTheirOwnDeleteButton() throws {
        tracker.addTask(titled: "Write report")
        controller.onCompletion = tracker.record
        controller.toggle()
        pass(1500)
        let log = SessionLogList(tracker: tracker).frame(width: 268)
        assertReads(read("log en", log, in: english), ["Focus: Write report, May 9, 2026", "Delete Focus: Write report, May 9, 2026"])
        assertReads(read("log ko", log, in: try korean()), ["집중: Write report, 2026년 5월 9일", "집중: Write report 지우기, 2026년 5월 9일"])
    }

    func testFocusByTaskRowsAreReadWithTheirTotals() throws {
        let data = TrackerData(sessions: [SessionRecord(phase: .focus, duration: 1500, endedAt: date)])
        let list = TaskFocusList(items: TaskFocus.breakdown(of: data, days: 1, endingAt: date)).frame(width: 268)
        assertReads(read("focus by task en", list, in: english), ["No task, 1 session, 25 min"])
        assertReads(read("focus by task ko", list, in: try korean()), ["작업 없음, 집중 1회, 25분"])
    }
}
