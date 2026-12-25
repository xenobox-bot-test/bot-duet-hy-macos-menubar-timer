import AppKit
import PomodoroCore
@testable import PomodoroUI
import XCTest

@MainActor
final class BackupPanelsTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "BackupPanelsTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private lazy var defaults = UserDefaults(suiteName: folder.lastPathComponent)!
    private lazy var tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
    private lazy var goal = DailyGoal(defaults: defaults)
    private lazy var manager = BackupManager(
        controller: TimerController(),
        tracker: tracker,
        configurationStore: ConfigurationStore(defaults: defaults),
        goal: goal,
        preferences: AppPreferences(defaults: defaults),
        folder: folder
    )

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: folder.lastPathComponent)
    }

    private func korean() throws -> Strings {
        let resources = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Resources/ko.lproj")
        return Strings(bundle: try XCTUnwrap(Bundle(url: resources)))
    }

    func testConfirmationShowsWhatChangesBeforeRestoring() throws {
        let file = try manager.currentBackup().fileContents()
        tracker.addTask(titled: "Write report")
        goal.setTarget(4)
        let preview = try manager.preview(of: file)
        let english = BackupPanels.confirmation(of: preview, strings: .main)
        XCTAssertEqual(english.messageText, "Restore this backup?")
        XCTAssertEqual(english.buttons.map(\.title), ["Restore", "Cancel"])
        XCTAssertEqual(english.buttons.map(\.keyEquivalent), ["\r", "\u{1b}"])
        for line in ["Tasks: 1 now, 0 in the file", "tasks 1, sessions 0", "Settings that change: Daily goal"] {
            XCTAssertTrue(english.informativeText.contains(line), english.informativeText)
        }
        let korean = BackupPanels.confirmation(of: preview, strings: try korean())
        XCTAssertEqual(korean.buttons.map(\.title), ["복원하기", "취소"])
        for line in ["작업: 지금 1개, 파일 0개", "작업 1개, 세션 0개", "바뀌는 설정: 하루 목표", "되돌릴 수 있어요"] {
            XCTAssertTrue(korean.informativeText.contains(line), korean.informativeText)
        }
        XCTAssertEqual(tracker.data.tasks.count, 1)
    }

    func testSameBackupOnlyTellsThatNothingChanges() throws {
        tracker.addTask(titled: "Write report")
        let preview = try manager.preview(of: manager.currentBackup().fileContents())
        let alert = BackupPanels.confirmation(of: preview, strings: .main)
        XCTAssertEqual(alert.messageText, "This backup is the same as what you have now.")
        XCTAssertEqual(alert.informativeText, "")
    }

    func testFailuresAreToldInBothLanguages() throws {
        let failures: [(BackupError, String)] = [
            (.unreadable, "망가진 파일"), (.newerFormat, "더 새 버전"), (.currentRecordsNotKept, "따로 보관하지 못해서")
        ]
        for (error, text) in failures {
            XCTAssertTrue(BackupPanels.failure(error, strings: .main).messageText.contains("hing was changed"))
            XCTAssertTrue(BackupPanels.failure(error, strings: try korean()).messageText.contains(text))
        }
    }
}
