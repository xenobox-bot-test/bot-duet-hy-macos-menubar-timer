import PomodoroCore
@testable import PomodoroUI
import SwiftUI
import XCTest

@MainActor
final class KoreanTests: XCTestCase {
    private let root = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func table(_ language: String) throws -> [String: String] {
        let file = root.appending(path: "Resources/\(language).lproj/Localizable.strings")
        return try XCTUnwrap(NSDictionary(contentsOf: file) as? [String: String])
    }

    private func korean() throws -> Strings {
        Strings(bundle: try XCTUnwrap(Bundle(url: root.appending(path: "Resources/ko.lproj"))))
    }

    private func keysInSources() throws -> Set<String> {
        let sources = root.appending(path: "Sources")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var keys: Set<String> = []
        for case let file as URL in files where file.pathExtension == "swift" {
            let code = try String(contentsOf: file, encoding: .utf8)
            for match in code.matches(of: #/strings\("([^"]*)"\)/#) {
                keys.insert(String(match.1).replacing(#/\\\([^()]*\)/#, with: "%"))
            }
        }
        return keys
    }

    private func withoutTypes(_ key: String) -> String {
        key.replacing(#/%(lld|@)/#, with: "%")
    }

    private func placeholders(in text: String) -> [String] {
        text.matches(of: #/%(?:\d\$)?(lld|@)/#).map { String($0.1) }.sorted()
    }

    func testEveryTextInTheSourcesHasAnEntryInBothLanguages() throws {
        let keys = try keysInSources()
        XCTAssertGreaterThan(keys.count, 30)
        for language in ["en", "ko"] {
            let entries = Set(try table(language).keys.map(withoutTypes))
            XCTAssertEqual(keys.subtracting(entries), [], "missing in \(language)")
            XCTAssertEqual(entries.subtracting(keys), [], "unused in \(language)")
        }
    }

    func testTranslationsKeepTheirPlaceholders() throws {
        for (key, value) in try table("ko") {
            XCTAssertEqual(placeholders(in: value), placeholders(in: key), key)
            XCTAssertNotNil(value.firstMatch(of: #/[가-힣]/#), key)
        }
        for (key, value) in try table("en") { XCTAssertEqual(key, value) }
    }

    func testAlertsAndSummariesAreKorean() throws {
        let strings = try korean()
        let toBreak = SessionAlert(completed: .focus, next: .longBreak, strings: strings)
        XCTAssertEqual(toBreak.title, "집중 시간이 끝났어요")
        XCTAssertEqual(toBreak.body, "길게 쉴 시간이에요.")
        let toFocus = SessionAlert(completed: .longBreak, next: .focus, taskTitle: "보고서", strings: strings)
        XCTAssertEqual(toFocus.title, "휴식이 끝났어요")
        XCTAssertEqual(toFocus.body, "다음 작업에 집중할까요? 보고서")
        let now = Date()
        let session = SessionRecord(phase: .focus, duration: 1500, endedAt: now)
        XCTAssertEqual(DailyStatistics(sessions: [session], day: now).summary(in: strings), "집중 1회, 25분")
        let long = [SessionRecord(phase: .focus, duration: 7500, endedAt: now), session]
        XCTAssertEqual(DailyStatistics(sessions: long, day: now).summary(in: strings), "집중 2회, 2시간 30분")
        XCTAssertEqual(DailyStatistics(sessions: Array(long.prefix(1)), day: now).summary(in: strings), "집중 1회, 2시간 5분")
        XCTAssertEqual(GoalProgress(completed: 3, target: 8)?.summary(in: strings), "8회 중 3회")
    }

    func testButtonRowsFitThePopoverInBothLanguages() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "KoreanTests-\(UUID().uuidString)")
        let tracker = Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json")))
        let controller = TimerController()
        let defaults = try XCTUnwrap(UserDefaults(suiteName: folder.lastPathComponent))
        defer { defaults.removePersistentDomain(forName: folder.lastPathComponent) }
        let preferences = AppPreferences(defaults: defaults)
        preferences.setMenuBarContent(.task)
        let manager = BackupManager(
            controller: controller,
            tracker: tracker,
            configurationStore: ConfigurationStore(defaults: defaults),
            goal: DailyGoal(defaults: defaults),
            preferences: preferences,
            folder: folder
        )
        let interrupted = Tracker(store: TrackerStore(fileURL: folder.appending(path: "interrupted.json")))
        for _ in 1...12 { interrupted.countInterruption() }
        for (language, strings) in [("en", Strings.main), ("ko", try korean())] {
            let backup = width(of: BackupView(backup: manager), strings)
            print("[width] \(language) backup \(backup)")
            XCTAssertLessThanOrEqual(backup, 268)
            let lengths = width(of: TimerLengthsForm(configuration: .standard) { _ in }, strings)
            print("[width] \(language) lengths \(lengths)")
            XCTAssertLessThanOrEqual(lengths, 268)
            let picker = width(of: PreferencesView(preferences: preferences, showsMoreAlerts: true), strings)
            print("[width] \(language) preferences \(picker)")
            let focusShortcuts = FocusShortcuts(
                app: ShortcutsApp(names: { [] }, run: { _ in }, runWhileQuitting: { _ in }),
                defaults: defaults
            )
            let shortcutPickers = width(of: FocusShortcutsView(shortcuts: focusShortcuts, isOpen: true), strings)
            print("[width] \(language) focus shortcuts \(shortcutPickers)")
            XCTAssertLessThanOrEqual(shortcutPickers, 268)
            let shortcuts = width(of: ShortcutList(preferences: preferences, isOpen: true), strings)
            print("[width] \(language) shortcuts \(shortcuts)")
            XCTAssertLessThanOrEqual(shortcuts, 268)
            XCTAssertLessThanOrEqual(picker, 268)
            for minutes in [0, 25] {
                let session = SessionEntry(taskID: nil, endedAt: Date(), minutes: minutes)
                let form = SessionForm(tracker: tracker, now: Date(), session: session, onClose: {})
                let missed = width(of: form, strings)
                print("[width] \(language) missed session \(minutes): \(missed)")
                XCTAssertLessThanOrEqual(missed, 268)
            }
            let away = width(of: AwayTimeNotice(minutes: 179, takeOut: {}, keep: {}), strings)
            XCTAssertLessThanOrEqual(away, 268)
            let unfinished = width(of: UnfinishedFocusNotice(minutes: 179, resume: {}, log: {}), strings)
            print("[width] \(language) unfinished \(unfinished)")
            XCTAssertLessThanOrEqual(unfinished, 268)
            XCTAssertLessThanOrEqual(width(of: FocusOvertimeNotice(minutes: 60) {}, strings), 268)
            let planned = TaskItem(title: "Write report", estimatedFocuses: 1)
            XCTAssertLessThanOrEqual(width(of: EstimateReachedNotice(task: planned, tracker: tracker), strings), 268)
            for daysAgo in 1...8 {
                let session = SessionRecord(phase: .focus, duration: 1500, endedAt: Date() - Double(daysAgo) * 24 * 3600)
                let tagged = TrackerData(tasks: [TaskItem(title: "Mail #work")], sessions: [session])
                let periods = TaskFocusDetails(data: tagged, now: Date(), period: .lastDay)
                    .environment(\.locale, Locale(identifier: language))
                let focus = width(of: periods, strings)
                print("[width] \(language) focus periods \(daysAgo) days ago: \(focus)")
                XCTAssertLessThanOrEqual(focus, 268)
            }
            for month in 1...12 {
                let now = try XCTUnwrap(Calendar.autoupdatingCurrent.date(from: DateComponents(year: 2027, month: month, day: 15)))
                let session = SessionRecord(phase: .focus, duration: 1500, endedAt: now - 30 * 24 * 3600)
                let tagged = TrackerData(tasks: [TaskItem(title: "Mail #work")], sessions: [session])
                let period = TaskFocusDetails(data: tagged, now: now, period: .lastMonth)
                    .environment(\.locale, Locale(identifier: language))
                XCTAssertLessThanOrEqual(width(of: period, strings), 268)
            }
            let weeks = [Double(60), 6060].map { minutes in
                [DailyStatistics(
                    sessions: [SessionRecord(phase: .focus, duration: minutes * 60 + 59 * 60, endedAt: Date())],
                    day: Date()
                )]
            }
            let comparison = try XCTUnwrap(DailyStatistics.comparison(of: weeks[0], with: weeks[1], in: strings))
            let compared = width(of: Text(comparison).font(.caption), strings)
            print("[width] \(language) comparison \(compared): \(comparison)")
            XCTAssertLessThanOrEqual(compared, 268)
            for isRunning in [false, true] {
                if controller.timer.isRunning != isRunning { controller.toggle() }
                let controls = width(of: TimerControls(controller: controller), strings)
                let actions = width(of: SessionActions(controller: controller, tracker: tracker, openSettings: {}), strings)
                print("[width] \(language) running \(isRunning): controls \(controls), actions \(actions)")
                XCTAssertLessThanOrEqual(controls, 268)
                XCTAssertLessThanOrEqual(actions, 268)
                controller.updateConfiguration(TimerConfiguration(
                    focusDuration: 1500,
                    shortBreakDuration: 300,
                    longBreakDuration: 900,
                    focusesPerLongBreak: 12
                ))
                let header = width(of: PhaseHeader(timer: controller.timer), strings)
                print("[width] \(language) running \(isRunning): header \(header)")
                XCTAssertLessThanOrEqual(header, 268)
                for phase in [SessionPhase.focus, .shortBreak, .longBreak] {
                    var timer = PomodoroTimer(configuration: TimerConfiguration(
                        focusDuration: 1500,
                        shortBreakDuration: 300,
                        longBreakDuration: 900,
                        focusesPerLongBreak: phase == .longBreak ? 1 : 4
                    ))
                    if phase.isBreak {
                        timer.start(at: controller.now)
                        timer.tick(at: controller.now + 1500)
                    }
                    XCTAssertEqual(timer.phase, phase)
                    let waiting = width(of: PhaseHeader(timer: timer, minutesWaiting: 60), strings)
                    print("[width] \(language) waiting \(phase): \(waiting)")
                    XCTAssertLessThanOrEqual(waiting, 268)
                    if phase == .focus { XCTAssertLessThanOrEqual(waiting, 268 - 2 * 24) }
                    let header = PhaseHeader(timer: timer, pausedSince: Date(timeIntervalSinceReferenceDate: 800_020_000))
                        .environment(\.locale, Locale(identifier: language))
                    let paused = width(of: header, strings)
                    print("[width] \(language) paused \(phase): \(paused)")
                    XCTAssertLessThanOrEqual(paused, phase == .focus ? 268 - 2 * 24 : 268)
                    let ready = PhaseHeader(timer: timer, now: Date(timeIntervalSinceReferenceDate: 800_020_000))
                        .environment(\.locale, Locale(identifier: language))
                    let planned = width(of: ready, strings)
                    print("[width] \(language) ready \(phase): \(planned)")
                    XCTAssertGreaterThan(planned, width(of: PhaseHeader(timer: timer), strings))
                    XCTAssertLessThanOrEqual(planned, phase == .focus ? 268 - 2 * 24 : 268)
                    let next = width(of: HStack {
                        NextPhaseText(timer: timer)
                        if phase == .focus { FocusEndMenu(now: controller.now) { _ in } }
                    }, strings)
                    let counting = width(of: HStack {
                        NextPhaseText(timer: timer)
                        if phase == .focus { InterruptionCounter(tracker: interrupted) }
                    }, strings)
                    print("[width] \(language) next while counting \(phase): \(counting)")
                    XCTAssertLessThanOrEqual(counting, 268)
                    print("[width] \(language) next after \(phase): \(next)")
                    XCTAssertLessThanOrEqual(next, 268)
                }
                let cycle = width(of: CycleRow(controller: controller), strings)
                print("[width] \(language) running \(isRunning): cycle \(cycle)")
                XCTAssertLessThanOrEqual(cycle, 268)
                XCTAssertLessThanOrEqual(width(of: SwitchBreakButton(controller: controller), strings), 268)
            }
        }
    }

    private func width(of view: some View, _ strings: Strings) -> CGFloat {
        NSHostingView(rootView: view.environment(\.strings, strings).fixedSize()).fittingSize.width
    }
}
