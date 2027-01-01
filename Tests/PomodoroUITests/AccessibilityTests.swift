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
        defaults.removePersistentDomain(forName: folder.lastPathComponent)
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

    private lazy var defaults = UserDefaults(suiteName: folder.lastPathComponent)!
    private lazy var goal = DailyGoal(defaults: defaults)
    private lazy var preferences = AppPreferences(defaults: defaults)

    private func backup(_ tracker: Tracker) -> BackupManager {
        BackupManager(
            controller: controller,
            tracker: tracker,
            configurationStore: ConfigurationStore(defaults: defaults),
            goal: goal,
            preferences: preferences,
            folder: folder
        )
    }

    private var settingsOpened = 0

    private func popover() -> TimerPopover {
        TimerPopover(
            controller: controller,
            tracker: tracker,
            goal: goal,
            preferences: preferences,
            maxHeight: 2000,
            openSettings: { [unowned self] in self.settingsOpened += 1 }
        )
    }

    func testPopoverOpensInAWindowThatHasNoSuchButton() throws {
        var opened = 0
        func view(_ place: TimerPopover.Place) -> TimerPopover {
            TimerPopover(
                controller: controller, tracker: tracker, goal: goal, preferences: preferences,
                maxHeight: 2000, place: place, openSettings: {}
            )
        }
        let popover = view(.popover(openWindow: { opened += 1 }))
        _ = read("open in a window", popover, in: english, after: [.press("Open in a window")])
        XCTAssertEqual(opened, 1)
        assertReads(read("open in a window ko", popover, in: try korean()), ["창으로 열기", "집중하는 동안 잔잔한 소리 내기"])
        let window = read("timer window", view(.window), in: english)
        assertReads(window, ["Time left, 25 minutes", "Show 12 weeks", "Restart Cycle"])
        XCTAssertFalse(window.contains { $0.contains("Open in a window") })
    }

    func testTimerIsReadAsTimeLeft() throws {
        controller.toggle()
        pass(30)
        assertReads(read("popover en", popover(), in: english), [
            "Time left, 24 minutes, 30 seconds", "0 of 4 focus sessions done", "Reset", "Pause", "Skip"
        ])
        assertReads(read("popover ko", popover(), in: try korean()), [
            "남은 시간, 24분 30초", "집중 4회 중 0회 완료", "초기화", "일시정지", "넘기기"
        ])
    }

    func testTheNextPhaseIsShownBeforeThisOneEnds() throws {
        assertReads(read("next focus en", popover(), in: english), ["Next: Short break, 5 min"])
        assertReads(read("next focus ko", popover(), in: try korean()), ["다음은 짧은 휴식 5분이에요"])
        for _ in 1...3 {
            controller.toggle()
            pass(1500)
            assertReads(read("next break en", popover(), in: english), ["Next: Focus, 25 min"])
            controller.skip()
        }
        assertReads(read("next long en", popover(), in: english), ["Next: Long break, 15 min"])
        assertReads(read("next long ko", popover(), in: try korean()), ["다음은 긴 휴식 15분이에요"])
    }

    func testInterruptionsAreCountedDuringFocusAndShownInTheLog() throws {
        controller.onCompletion = tracker.record
        XCTAssertFalse(read("interrupted idle", popover(), in: english).contains { $0.contains("Interrupted") })
        controller.toggle()
        let once = read("interrupted once", popover(), in: english, after: [.key(34, 0x69, .command)])
        assertReads(once, ["Interrupted: 1", "Take back 1 interruption"])
        let twice = read("interrupted twice", popover(), in: english, after: [.press("Interrupted: 1")])
        assertReads(twice, ["Interrupted: 2"])
        assertReads(read("interrupted ko", popover(), in: try korean()), ["방해받음: 2회", "방해받은 횟수 하나 빼기"])
        _ = read("interrupted back", popover(), in: english, after: [.press("Take back 1 interruption")])
        XCTAssertEqual(tracker.data.interruptions, 1)
        pass(1500)
        XCTAssertFalse(read("interrupted break", popover(), in: english).contains { $0.contains("Take back 1") })
        let log = SessionLogList(tracker: tracker, selection: SessionLogSelection()).frame(width: 268)
        assertReads(read("interrupted log en", log, in: english), ["25 min, Interrupted: 1"])
        assertReads(read("interrupted log ko", log, in: try korean()), ["25분, 방해받음: 1회"])
        let day = read("interrupted day en", log, in: english, after: [.press("Earlier day")])
        assertReads(day, ["1 session, 25 min · Interrupted: 1"])
    }

    func testAnEndTimeIsOfferedOnlyBeforeFocusStarts() throws {
        assertReads(read("focus until en", popover(), in: english), ["MenuButton: Focus until…"])
        assertReads(read("focus until ko", popover(), in: try korean()), ["MenuButton: 끝낼 시각 고르기"])
        controller.startFocus(until: date + 40 * 60)
        let running = read("focus until running", popover(), in: english)
        assertReads(running, ["Time left, 40 minutes"])
        XCTAssertFalse(running.contains { $0.contains("Focus until") })
        pass(2400)
        XCTAssertEqual(controller.timer.phase, .shortBreak)
        XCTAssertFalse(read("focus until break", popover(), in: english).contains { $0.contains("Focus until") })
        XCTAssertEqual(controller.lastCompletion?.duration, 2400)
    }

    func testAShortBreakBecomesALongOneWithOneButton() throws {
        XCTAssertFalse(read("switch in focus", popover(), in: english).contains { $0.contains("instead") })
        controller.toggle()
        pass(1500)
        controller.toggle()
        pass(120)
        assertReads(read("switch ko", popover(), in: try korean()), ["긴 휴식으로 바꾸기(15분)"])
        let long = read("switch pressed", popover(), in: english, after: [.press("Take a long break instead (15 min)")])
        assertReads(long, ["Long Break", "Time left, 13 minutes", "Take a short break instead (5 min)"])
        XCTAssertTrue(controller.timer.isRunning)
        assertReads(read("switch back ko", popover(), in: try korean()), ["짧은 휴식으로 바꾸기(5분)"])
        pass(240)
        XCTAssertFalse(controller.canSwitchBreak)
        XCTAssertEqual(controller.timer.phase, .longBreak)
    }

    func testEndTimeIsReadOnlyWhileTheTimerRuns() throws {
        let seoul = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        let view = popover().environment(\.timeZone, seoul)
        let idle = read("no end en", view, in: english)
        assertReads(idle, ["Would end at 3:38"])
        XCTAssertFalse(idle.contains { $0.contains("Ends at") })
        assertReads(read("no end ko", view, in: try korean()), ["시작하면 오후 3:38까지"])
        controller.toggle()
        assertReads(read("end en", view, in: english), ["Ends at 3:38"])
        assertReads(read("end ko", view, in: try korean()), ["오후 3:38에 끝나요"])
        controller.skip()
        controller.toggle()
        assertReads(read("break end en", view, in: english), ["Short Break", "Ends at 3:18"])
        controller.toggle()
        let paused = read("paused end en", view, in: english)
        XCTAssertFalse(paused.contains { $0.contains("Ends at") || $0.contains("Would end") })
        pass(40 * 60)
        assertReads(read("paused en", view, in: english), ["Paused at 3:13"])
        assertReads(read("paused ko", view, in: try korean()), ["오후 3:13에 멈췄어요"])
        assertShows(try ScreenReader.read("paused", view), ["Paused at"])
        controller.toggle()
        XCTAssertFalse(read("resumed en", view, in: english).contains { $0.contains("Paused at") })
    }

    func testWaitingTimeIsReadUntilTheNextPhaseStarts() throws {
        controller.toggle()
        pass(1500 + 59)
        XCTAssertFalse(read("wait short", popover(), in: english).contains { $0.contains("ago") })
        pass(121)
        assertReads(read("wait break en", popover(), in: english), ["Short Break", "Focus ended 3 min ago"])
        assertReads(read("wait break ko", popover(), in: try korean()), ["집중이 끝난 지 3분 됐어요"])
        assertShows(try ScreenReader.read("wait break", popover()), ["Focus ended 3 min ago"])
        controller.toggle()
        XCTAssertFalse(read("wait over", popover(), in: english).contains { $0.contains("ago") })
        pass(300 + 60)
        assertReads(read("wait focus en", popover(), in: english), ["Break ended 1 min ago"])
        assertReads(read("wait focus ko", popover(), in: try korean()), ["휴식이 끝난 지 1분 됐어요"])
    }

    func testFocusThatWentOnIsMadeLongerByItsButton() throws {
        controller.onCompletion = tracker.record
        controller.toggle()
        pass(1500 + 30)
        XCTAssertFalse(read("overtime early", popover(), in: english).contains { $0.contains("Kept focusing?") })
        pass(7 * 60)
        assertReads(read("overtime ko", popover(), in: try korean()), ["계속 집중했나요?", "7분 더하기"])
        assertReads(read("overtime en", popover(), in: english), ["Kept focusing?", "Add 7 min"])
        assertShows(try ScreenReader.read("overtime", popover()), ["Kept focusing", "Add 7 min"])
        let added = read("overtime added", popover(), in: english, after: [.press("Add 7 min")])
        assertReads(added, ["Today, 1 session, 32 min"])
        XCTAssertFalse(added.contains { $0.contains("Kept focusing?") || $0.contains("ago") })
    }

    func testBreakAsksWhatToDoWithATaskAtItsEstimate() throws {
        controller.onPhaseStart = { [tracker] in if $0 == .focus { tracker.beginFocus() } }
        controller.onCompletion = tracker.record
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        tracker.setEstimate(2, for: task.id)
        controller.toggle()
        pass(1500)
        XCTAssertFalse(read("estimate open", popover(), in: english).contains { $0.contains("Estimate reached") })
        controller.skip()
        controller.toggle()
        pass(1500)
        assertReads(read("estimate used ko", popover(), in: try korean()), [
            "예상 횟수를 채웠어요", "Write report 작업을 1회 더 하기", "Write report 작업 끝내기"
        ])
        assertShows(try ScreenReader.read("estimate used", popover()), ["Estimate reached", "1 more", "Finish task"])
        let more = read("estimate more", popover(), in: english, after: [.press("Plan 1 more session for Write report")])
        XCTAssertEqual(tracker.activeTask?.estimatedFocuses, 3)
        XCTAssertFalse(more.contains { $0.contains("Estimate reached") })
        tracker.setEstimate(1, for: task.id)
        let finished = read("estimate finished", popover(), in: english, after: [.press("Finish Write report")])
        XCTAssertTrue(tracker.data.tasks[0].isDone)
        XCTAssertFalse(finished.contains { $0.contains("Estimate reached") })
    }

    func testUnfinishedFocusIsReadAndLoggedByItsButton() throws {
        controller.onUnfinishedFocus = tracker.offerUnfinishedFocus
        controller.toggle()
        pass(720)
        controller.resetPhase()
        assertReads(read("unfinished ko", popover(), in: try korean()), ["12분 집중했어요", "이어서 하기", "기록에 넣기"])
        assertShows(try ScreenReader.read("unfinished", popover()), ["Focused for 12 min", "Continue", "Add to log"])
        let resumed = read("unfinished resumed", popover(), in: english, after: [.press("Continue")])
        assertReads(resumed, ["Time left, 13 minutes", "Pause"])
        XCTAssertFalse(resumed.contains { $0.contains("Focused for") })
        controller.resetPhase()
        let logged = read("unfinished logged", popover(), in: english, after: [.press("Add to log")])
        assertReads(logged, ["Today, 1 session, 12 min"])
        XCTAssertFalse(logged.contains { $0.contains("Focused for") })
    }

    func testRunningSessionChangesLengthByButtonAndShortcut() throws {
        let command = NSEvent.ModifierFlags.command
        controller.toggle()
        pass(30)
        assertReads(read("extend en", popover(), in: english), ["Shorten by 5 minutes", "Extend by 5 minutes"])
        assertReads(read("extend ko", popover(), in: try korean()), ["5분 줄이기", "5분 늘리기"])
        let extended = read("extended", popover(), in: english, after: [.press("Extend by 5 minutes")])
        assertReads(extended, ["Time left, 29 minutes, 30 seconds"])
        XCTAssertTrue(AccessibilityReader.press(24, 0x3D, command, in: popover()))
        XCTAssertEqual(controller.remainingText, "34:30")
        XCTAssertTrue(AccessibilityReader.press(27, 0x2D, command, in: popover()))
        XCTAssertEqual(controller.remainingText, "29:30")
    }

    func testPopoverShortcutsStillWork() {
        let command = NSEvent.ModifierFlags.command
        XCTAssertTrue(AccessibilityReader.press(43, 0x2C, command, in: popover()))
        XCTAssertEqual(settingsOpened, 1)
        XCTAssertTrue(AccessibilityReader.press(35, 0x70, command, in: popover()))
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertTrue(AccessibilityReader.press(15, 0x72, command, in: popover()))
        XCTAssertEqual(controller.timer.status, .idle)
        XCTAssertTrue(AccessibilityReader.press(40, 0x6B, command, in: popover()))
        XCTAssertEqual(controller.timer.phase, .shortBreak)
    }

    func testCommandZBringsADeletedTaskBack() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        tracker.removeTask(id)
        XCTAssertTrue(AccessibilityReader.press(6, 0x7A, .command, in: popover()))
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Write report"])
    }

    func testMenuBarLabelReadsPhaseAndTimeLeft() throws {
        let label = MenuBarLabel(controller: controller, tracker: tracker, preferences: preferences)
        tracker.addTask(titled: "Write the quarterly report for the board")
        assertReads(read("menu bar en", label, in: english), ["Focus, 25 minutes"])
        assertReads(read("menu bar ko", label, in: try korean()), ["집중, 25분"])
        XCTAssertFalse(read("menu bar time", label, in: english).contains { $0.contains("quarterly") })
        preferences.setMenuBarContent(.icon)
        assertReads(read("menu bar icon en", label, in: english), ["Focus, 25 minutes"])
        controller.toggle()
        pass(60)
        assertReads(read("menu bar ring en", label, in: english), ["Focus, 24 minutes"])
        controller.resetPhase()
        preferences.setMenuBarContent(.task)
        assertReads(read("menu bar task en", label, in: english), [
            "Focus, 25 minutes, Write the quarterly report for the board"
        ])
        assertReads(read("menu bar task ko", label, in: try korean()), [
            "집중, 25분, Write the quarterly report for the board"
        ])
    }

    func testMenuBarLabelCountsTheSessionsOfToday() throws {
        preferences.setMenuBarContent(.today)
        let goal = DailyGoal(defaults: defaults)
        let label = MenuBarLabel(controller: controller, tracker: tracker, preferences: preferences, goal: goal)
        for daysAgo in [2.0, 0, 0] {
            tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - daysAgo * 24 * 3600))
        }
        assertReads(read("menu bar today en", label, in: english), ["Focus, 25 minutes, Today 2 sessions, 50 min"])
        goal.setTarget(8)
        assertReads(read("menu bar goal en", label, in: english), ["Focus, 25 minutes, Today 2 of 8 sessions"])
        assertReads(read("menu bar goal ko", label, in: try korean()), ["집중, 25분, 오늘 8회 중 2회"])
        assertShows(try ScreenReader.read("menu bar goal", label), ["25:00", "2/8"])
        preferences.setMenuBarContent(.timeLeft)
        XCTAssertFalse(read("menu bar without today", label, in: english).contains { $0.contains("Today") })
    }

    func testMenuBarLabelTellsAPausedTimerFromARunningOne() throws {
        for content in MenuBarContent.allCases {
            preferences.setMenuBarContent(content)
            let label = MenuBarLabel(controller: controller, tracker: tracker, preferences: preferences)
            XCTAssertEqual(label.symbolName, SessionPhase.focus.symbolName)
            controller.toggle()
            pass(60)
            XCTAssertEqual(label.symbolName, SessionPhase.focus.symbolName)
            XCTAssertFalse(read("menu bar runs \(content)", label, in: english).contains { $0.contains("Paused") })
            controller.toggle()
            XCTAssertEqual(label.symbolName, "pause.circle")
            XCTAssertNotNil(NSImage(systemSymbolName: label.symbolName, accessibilityDescription: nil))
            assertReads(read("menu bar paused en \(content)", label, in: english), ["Focus, Paused, 24 minutes"])
            assertReads(read("menu bar paused ko \(content)", label, in: try korean()), ["집중, 멈춤, 24분"])
            controller.resetPhase()
        }
    }

    func testPreferencesAreRead() throws {
        let view = PreferencesView(preferences: preferences, showsMoreAlerts: true).frame(width: 268)
        assertReads(read("preferences en", view, in: english), ["Menu bar", "Icon and time left", "Keep a small timer on screen, 0", "Play a sound with alerts, 1", "Alert 1 minute before focus ends, 0", "Remind me 5 minutes after a break, 0", "Remind me after a 10-minute pause, 0", "Remind me at 9 AM of tasks due, 0", "Sum up the day at 6 PM, 0", "Pause focus when the screen locks, 0", "Keep the screen on during focus, 0", "Cover the screen during breaks, 0", "Keep the streak over weekends, 0", "Use ⌃⌥⌘P and ⌃⌥⌘N in any app, 1"])
        preferences.setMenuBarContent(.task)
        preferences.setPlaysAlertSound(false)
        preferences.setWarnsBeforeEnd(true)
        preferences.setUsesGlobalShortcut(false)
        assertReads(read("preferences ko", view, in: try korean()), ["메뉴바 표시", "아이콘, 남은 시간, 작업", "알림 소리 내기, 0", "집중이 끝나기 1분 전에 알리기, 1", "집중하는 동안 화면 켜 두기, 0", "어느 앱에서나 쓰기: ⌃⌥⌘P, ⌃⌥⌘N, 0"])
    }

    func testTheFoldedAlertsSayHowManyAreOn() throws {
        let view = PreferencesView(preferences: preferences).frame(width: 268)
        let folded = read("alerts folded", view, in: english)
        assertReads(folded, ["More alerts, 0"])
        XCTAssertFalse(folded.contains { $0.contains("Remind me") })
        preferences.setWarnsBeforeEnd(true)
        preferences.setRemindsOfDueTasks(true)
        assertReads(read("alerts folded en", view, in: english), ["More alerts: 2 on, 0"])
        assertReads(read("alerts folded ko", view, in: try korean()), ["알림 더 받기: 2개 켜짐, 0"])
        let open = PreferencesView(preferences: preferences, showsMoreAlerts: true).frame(width: 268)
        assertReads(read("alert turned on", open, in: english, after: [.press("Remind me 5 minutes after a break")]), ["More alerts: 3 on, 1"])
        XCTAssertTrue(preferences.remindsAfterBreak)
    }

    func testShortcutsForFocusArePickedInTheSettings() async throws {
        let shortcuts = FocusShortcuts(
            app: ShortcutsApp(names: { ["Quiet on", "Quiet off"] }, run: { _ in throw CocoaError(.fileNoSuchFile) }, runWhileQuitting: { _ in }),
            defaults: defaults
        )
        let folded = FocusShortcutsView(shortcuts: shortcuts).frame(width: 268)
        assertReads(read("focus shortcuts folded", folded, in: english), ["Run shortcuts, 0"])
        shortcuts.choose("Quiet on", for: .start)
        assertReads(read("focus shortcuts one", folded, in: english), ["Run shortcuts: 1 on, 0"])
        shortcuts.update(isFocusing: true)
        await shortcuts.lastRun?.value
        let view = FocusShortcutsView(shortcuts: shortcuts, isOpen: true).frame(width: 268)
        assertReads(read("focus shortcuts en", view, in: english), [
            "When focus starts", "Quiet on", "When focus stops or pauses", "None", "Could not run Quiet on", "For example, turn Do Not Disturb on and off"
        ])
        assertReads(read("focus shortcuts ko", view, in: try korean()), [
            "단축어 실행: 1개 켜짐, 1", "집중을 시작할 때", "멈추거나 끝날 때", "없음", "Quiet on 단축어를 실행하지 못했어요"
        ])
    }

    func testTheShortcutsAppOpensWhenThereIsNothingToRun() async throws {
        let shortcuts = FocusShortcuts(app: ShortcutsApp(names: { [""] }, run: { _ in }, runWhileQuitting: { _ in }), defaults: defaults)
        await shortcuts.refresh()
        let view = FocusShortcutsView(shortcuts: shortcuts, isOpen: true).frame(width: 268)
        assertReads(read("no shortcuts en", view, in: english), ["Make one in the Shortcuts app"])
        assertReads(read("no shortcuts ko", view, in: try korean()), ["단축어 앱에서 만들기"])
    }

    func testShortcutsAreListedInTheSettings() throws {
        let list = ShortcutList(preferences: preferences, isOpen: true).frame(width: 268)
        assertReads(read("shortcuts en", list, in: english), [
            "Keyboard shortcuts", "Start or pause, ⌘P", "Start or pause from any app, ⌃⌥⌘P", "Pick a task, ⌘1",
            "The first two work in any app. Press one to change it."
        ])
        assertReads(read("shortcuts ko", list, in: try korean()), ["단축키", "시작하거나 멈추기, ⌘P", "작업 고르기, ⌘1"])
        assertShows(try ScreenReader.read("shortcuts", list), ["Keyboard shortcuts", "Skip to the next phase"])
        preferences.setUsesGlobalShortcut(false)
        let without = read("shortcuts without global", list, in: english)
        assertReads(without, ["They work while the timer is open"])
        XCTAssertFalse(without.contains { $0.contains("⌃⌥⌘P") })
        let folded = read("shortcuts folded", ShortcutList(preferences: preferences).frame(width: 268), in: english)
        XCTAssertFalse(folded.contains { $0.contains("Skip to the next phase") })
    }

    func testAChangedShortcutIsShownAndCanBePutBack() throws {
        preferences.setKeys(try XCTUnwrap(ShortcutKeys(keyCode: 40, modifiers: [.control, .command], characters: "k")), for: .timer)
        assertReads(read("changed shortcut", PreferencesView(preferences: preferences).frame(width: 268), in: english), ["Use ⌃⌘K and ⌃⌥⌘N in any app, 1"])
        let list = ShortcutList(preferences: preferences, isOpen: true).frame(width: 268)
        assertReads(read("changed shortcut ko", list, in: try korean()), ["⌃⌘K", "⌃⌥⌘P로 되돌리기"])
        let recording = read("shortcut that is recorded", list, in: english, after: [.press("Start or pause from any app")])
        assertReads(recording, ["Start or pause from any app, Press new keys"])
        let cancelled = read("cancelled recording", list, in: english, after: [.press("Start or pause from any app")])
        assertReads(cancelled, ["Start or pause from any app, ⌃⌘K", "Use ⌃⌥⌘P again"])
        let usual = read("usual shortcut", list, in: english, after: [.press("Use ⌃⌥⌘P again")])
        assertReads(usual, ["Start or pause from any app, ⌃⌥⌘P"])
        XCTAssertFalse(usual.contains { $0.contains("again") })
        XCTAssertEqual(preferences.keys(for: .timer), .timer)
    }

    func testTaskButtonsNameTheirTask() throws {
        tracker.addTask(titled: "Write report")
        controller.onCompletion = tracker.record
        controller.toggle()
        pass(1500)
        let list = TaskListView(tracker: tracker).frame(width: 268)
        assertReads(read("tasks en", list, in: english), [
            "Write report, 1 focus session", "Mark Write report as done", "Edit Write report", "Delete Write report"
        ])
        assertReads(read("tasks ko", list, in: try korean()), [
            "Write report, 집중 1회", "Write report 완료로 표시", "Write report 고치기", "Write report 지우기"
        ])
    }

    func testPlayButtonStartsFocusOnThatTask() throws {
        controller.onPhaseStart = { [tracker] in if $0 == .focus { tracker.beginFocus() } }
        tracker.addTask(titled: "Write report")
        let book = try XCTUnwrap(tracker.addTask(titled: "Read book"))
        let list = TaskListView(tracker: tracker, controller: controller).frame(width: 268)
        assertReads(read("play ko", list, in: try korean()), ["Write report 집중 시작", "Read book 집중 시작"])
        let started = read("play pressed", list, in: english, after: [.press("Start focus on Read book")])
        XCTAssertTrue(controller.timer.isRunning)
        XCTAssertEqual(tracker.data.activeTaskID, book.id)
        XCTAssertEqual(tracker.data.focusTaskID, book.id)
        assertReads(started, ["Start focus on Write report"])
        XCTAssertFalse(started.contains { $0.contains("Start focus on Read book") })
    }

    func testNewTaskIsAddedAndStartedAtOnce() throws {
        controller.onPhaseStart = { [tracker] in if $0 == .focus { tracker.beginFocus() } }
        tracker.addTask(titled: "Write report")
        let label = "Add this task and start focus"
        let blank = TaskListView(tracker: tracker, controller: controller, newTitle: "  ").frame(width: 268)
        XCTAssertFalse(read("add blank", blank, in: english).contains { $0.contains(label) })
        let typed = TaskListView(tracker: tracker, controller: controller, newTitle: " Read book ")
            .frame(width: 268, height: 300, alignment: .top)
        assertReads(read("add ko", typed, in: try korean()), ["작업을 더하고 바로 집중 시작"])
        XCTAssertEqual(tracker.data.tasks.count, 1)
        let added = read("add pressed", typed, in: english, after: [.press(label)])
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Write report", "Read book"])
        XCTAssertEqual(tracker.activeTask?.title, "Read book")
        XCTAssertEqual(tracker.data.focusTaskID, tracker.data.tasks[1].id)
        XCTAssertTrue(controller.timer.isRunning)
        assertReads(added, ["Mark Read book as done"])
        XCTAssertFalse(added.contains { $0.contains(label) })
        let call = TaskListView(tracker: tracker, controller: controller, newTitle: "Call bank").frame(width: 268)
        XCTAssertTrue(AccessibilityReader.press(36, 13, .command, in: call))
        XCTAssertEqual(tracker.activeTask?.title, "Call bank")
    }

    func testATagIsFinishedWithOnePress() throws {
        for title in ["Write #work", "Plan #workshop", "Read #book"] { tracker.addTask(titled: title) }
        let typed = TaskListView(tracker: tracker, controller: controller, newTitle: "Call bank #w")
            .frame(width: 268, height: 300, alignment: .top)
        let offered = read("tags offered", typed, in: english)
        assertReads(offered, ["#work", "#workshop"])
        XCTAssertFalse(offered.contains { $0.hasSuffix("#book") && !$0.contains("Read") })
        let finished = read("tag finished", typed, in: english, after: [.press("#work")])
        assertReads(finished, ["Call bank #work"])
        _ = read("tag added", typed, in: english, after: [.press("#work"), .press("Add this task and start focus")])
        XCTAssertEqual(tracker.data.tasks.last?.title, "Call bank #work")
    }

    func testAFinishedTaskIsOfferedWhileTyping() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Weekly report /3 /50m")).id
        tracker.setNote("- [x] Numbers\n- Send", for: id)
        tracker.toggleDone(id)
        tracker.forgetFinish()
        tracker.addTask(titled: "Read book")
        let typed = TaskListView(tracker: tracker, controller: controller, newTitle: "week")
            .frame(width: 268, height: 300, alignment: .top)
        assertReads(read("suggested ko", typed, in: try korean()), ["Weekly report 다시 더하기"])
        assertShows(try ScreenReader.read("suggested", typed), ["Weekly report"])
        let other = TaskListView(tracker: tracker, controller: controller, newTitle: "milk").frame(width: 268)
        XCTAssertFalse(read("not suggested", other, in: english).contains { $0.contains("again") })
        let detailed = TaskListView(tracker: tracker, controller: controller, newTitle: "week /2").frame(width: 268)
        XCTAssertFalse(read("suggested with details", detailed, in: english).contains { $0.contains("again") })
        let added = read("suggested pressed", typed, in: english, after: [.press("Add Weekly report again")])
        assertReads(added, ["Added Weekly report", "Mark Weekly report as done"])
        XCTAssertFalse(added.contains { $0.contains("again") })
        let task = try XCTUnwrap(tracker.data.tasks.last)
        XCTAssertEqual(task.title, "Weekly report")
        XCTAssertEqual(task.estimatedFocuses, 3)
        XCTAssertEqual(task.focusMinutes, 50)
        XCTAssertEqual(task.note, "- [ ] Numbers\n- Send")
        XCTAssertFalse(task.isDone)
    }

    func testTheTaskListIsCopiedWithAShortcut() throws {
        var copied: [String] = []
        let list = TaskListView(tracker: tracker) { copied.append($0) }
            .frame(width: 268, height: 300, alignment: .top)
        let empty = TaskListView(tracker: tracker, newTitle: "Write report") { copied.append($0) }.frame(width: 268)
        XCTAssertFalse(read("copy nothing", empty, in: english, after: [.key(8, 0x63, [.command, .option])])
            .contains { $0.contains("Tasks copied") })
        XCTAssertEqual(copied, [])
        for title in ["Write report /2", "Read book"] { tracker.addTask(titled: title) }
        let keys = [AccessibilityReader.Step.key(8, 0x63, [.command, .option])]
        assertReads(read("copy en", list, in: english, after: keys), ["Tasks copied: 2"])
        assertReads(read("copy ko", list, in: try korean(), after: keys), ["작업 2개를 복사했어요"])
        XCTAssertEqual(copied, Array(repeating: "- [ ] Write report (0/2)\n- [ ] Read book", count: 2))
    }

    func testALinkInATaskOpensWithAButton() throws {
        let title = "Review https://example.com/pull/12"
        tracker.addTask(titled: title)
        tracker.addTask(titled: "Read book")
        var opened: [String] = []
        let list = TaskListView(tracker: tracker)
            .environment(\.openURL, OpenURLAction { opened.append($0.absoluteString); return .handled })
            .frame(width: 268)
        assertReads(read("link ko", list, in: try korean()), ["\(title)의 링크 열기"])
        let lines = read("link pressed", list, in: english, after: [.press("Open the link of \(title)")])
        XCTAssertEqual(lines.filter { $0.contains("Open the link of") }.count, 1)
        XCTAssertEqual(opened, ["https://example.com/pull/12"])
        XCTAssertEqual(tracker.activeTask?.title, title)
    }

    func testLinksInANoteOpenWithAButton() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        var opened: [String] = []
        let list = TaskListView(tracker: tracker)
            .environment(\.openURL, OpenURLAction { opened.append($0.absoluteString); return .handled })
            .frame(width: 268)
        tracker.setNote("Call Mina", for: id)
        XCTAssertFalse(read("note without links", list, in: english).contains { $0.contains("the note") && $0.contains("ink") })
        tracker.setNote("Outline\n- [ ] Read https://example.com/spec", for: id)
        _ = read("note link pressed", list, in: english, after: [.press("Open the link in the note")])
        XCTAssertEqual(opened, ["https://example.com/spec"])
        assertReads(read("note link ko", list, in: try korean()), ["메모의 링크 열기"])
        tracker.setNote("https://example.com/spec and https://example.org", for: id)
        assertReads(read("note links en", list, in: english), ["MenuButton: 2 links"])
        assertReads(read("note links ko", list, in: try korean()), ["MenuButton: 링크 2개"])
        XCTAssertEqual(opened.count, 1)
    }

    func testTheEstimateIsTypedWithTheTask() throws {
        let plain = TaskListView(tracker: tracker, controller: controller, newTitle: "Read book").frame(width: 268)
        XCTAssertFalse(read("typed plain", plain, in: english).contains { $0.contains("Estimated") })
        let typed = TaskListView(tracker: tracker, controller: controller, newTitle: "Read book /3")
            .frame(width: 268, height: 300, alignment: .top)
        assertReads(read("typed estimate en", typed, in: english), ["Estimated focus sessions: 3"])
        assertReads(read("typed estimate ko", typed, in: try korean()), ["예상 집중 횟수 3회"])
        let today = DueDay(year: 2026, month: 12, day: 30)
        let due = TaskListView(tracker: tracker, today: today, newTitle: "Read book /3 @fri").frame(width: 268)
        assertReads(read("typed due en", due, in: english), ["Estimated focus sessions: 3, Due Fri, Jan 1"])
        assertReads(read("typed due ko", due, in: try korean()), ["예상 집중 횟수 3회, 1월 1일"])
        let dated = TaskListView(tracker: tracker, today: today, newTitle: "Pay rent @1/15").frame(width: 268)
        assertReads(read("typed date en", dated, in: english), ["Due Fri, Jan 15"])
        let added = read("typed added", typed, in: english, after: [.press("Add this task and start focus")])
        assertReads(added, ["Read book, 0 of 3 focus sessions done"])
        XCTAssertFalse(added.contains { $0.contains("Estimated") })
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Read book"])
    }

    func testTasksDoneTodayAreShownUnderToday() throws {
        for title in ["Write report", "Read book", "Call bank"] { tracker.addTask(titled: title) }
        tracker.toggleDone(tracker.data.tasks[0].id, at: date - 48 * 3600)
        XCTAssertFalse(read("done today none", popover(), in: english).contains { $0.contains("done today") })
        tracker.toggleDone(tracker.data.tasks[1].id, at: date)
        assertReads(read("done today one", popover(), in: english), ["1 task done today"])
        tracker.toggleDone(tracker.data.tasks[2].id, at: date)
        assertReads(read("done today en", popover(), in: english), ["2 tasks done today"])
        assertReads(read("done today ko", popover(), in: try korean()), ["오늘 작업 2개를 끝냈어요"])
        assertShows(try ScreenReader.read("done today", popover()), ["2 tasks done today"])
    }

    func testForecastIsReadUnderTheTasks() throws {
        let view = FocusForecastView(controller: controller, tracker: tracker)
            .environment(\.timeZone, TimeZone(identifier: "UTC")!)
            .frame(width: 268)
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        XCTAssertFalse(read("forecast none", popover(), in: english).contains { $0.contains("sessions left") })
        tracker.setEstimate(2, for: task.id)
        assertReads(read("forecast en", view, in: english), ["2 sessions left, done around 7:08"])
        assertReads(read("forecast ko", view, in: try korean()), ["집중 2회 남았어요. 오전 7:08쯤 끝나요"])
        assertReads(read("forecast popover", popover(), in: english), ["2 sessions left, done around"])
    }

    func testTheFocusOfTheChosenTaskIsAddedUp() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        XCTAssertEqual(tracker.activeTask?.id, task.id)
        XCTAssertFalse(read("effort none", popover(), in: english).contains { $0.contains("This task") })
        tracker.beginFocus()
        for daysAgo in [2.0, 1, 0] {
            tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - daysAgo * 24 * 3600))
        }
        assertReads(read("effort en", popover(), in: english), ["This task: 25 min today, 1 h 15 min in total"])
        assertReads(read("effort ko", popover(), in: try korean()), ["이 작업에 오늘 25분, 모두 1시간 15분 집중했어요"])

        let list = TaskListView(tracker: tracker).frame(width: 268)
        let finished = read("effort finished", list, in: english, after: [.press("Mark Write report as done")])
        assertReads(finished, ["Finished Write report", "It took 1 h 15 min of focus"])
        assertReads(read("effort finished ko", list, in: try korean()), ["모두 1시간 15분 집중했어요"])
        XCTAssertFalse(read("effort undone", list, in: english, after: [.press("Undo")]).contains { $0.contains("It took") })
    }

    func testDeletedTaskCanBeBroughtBackOrDismissedInTheList() throws {
        tracker.addTask(titled: "Write report")
        tracker.addTask(titled: "Read book")
        let list = TaskListView(tracker: tracker).frame(width: 268)

        let deleted = read("task deleted", list, in: english, after: [.press("Delete Write report")])
        assertReads(deleted, ["Deleted Write report", "Undo", "Dismiss", "Edit Read book"])
        XCTAssertFalse(deleted.contains { $0.contains("Edit Write report") })
        assertReads(read("task deleted ko", list, in: try korean()), ["Write report 작업을 지웠어요", "되돌리기"])

        let undone = read("task undone", list, in: english, after: [.press("Undo")])
        assertReads(undone, ["Edit Write report", "Edit Read book"])
        XCTAssertFalse(undone.contains { $0.contains("Undo") })
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Write report", "Read book"])

        let dismissed = read("task dismissed", list, in: english, after: [.press("Delete Read book"), .press("Dismiss")])
        assertReads(dismissed, ["Edit Write report"])
        XCTAssertFalse(dismissed.contains { $0.contains("Undo") })
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Write report"])
    }

    func testRepeatingTasksSayHowTheyRepeat() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Read mail"))
        func row(draft: String? = nil) -> some View {
            TaskRow(task: tracker.data.tasks[0], isActive: true, tracker: tracker, draft: draft).frame(width: 268)
        }
        assertReads(read("repeat off en", row(draft: "Read mail"), in: english), ["MenuButton: Does not repeat", "MenuButton: not set"])
        tracker.setRepetition(.weekdays, for: task.id)
        assertReads(read("repeat weekdays en", row(draft: "Read mail"), in: english), ["MenuButton: Repeats on weekdays"])
        assertReads(read("weekday row en", row(), in: english), ["Read mail, 0 focus sessions, Repeats on weekdays"])
        assertReads(read("weekday row ko", row(), in: try korean()), ["Read mail, 집중 0회, 평일마다 반복"])
        tracker.setRepetition(.everyDay, for: task.id)
        tracker.setRepetition(.weekly(on: 2), for: tracker.data.tasks[0].id)
        assertReads(read("weekly row en", row(), in: english), ["Read mail, 0 focus sessions, Repeats every Monday"])
        assertReads(read("weekly row ko", row(), in: try korean()), ["월요일마다 반복"])
        tracker.setRepetition(.everyDay, for: tracker.data.tasks[0].id)
        let editing = read("repeat every day en", row(draft: "Read mail"), in: english)
        assertReads(editing, ["MenuButton: Repeats every day"])
        XCTAssertFalse(editing.contains { $0.contains("MenuButton: not set") })
        assertReads(read("repeat every day ko", row(draft: "Read mail"), in: try korean()), ["MenuButton: 매일 반복"])
        assertReads(read("daily row en", row(), in: english), ["Read mail, 0 focus sessions, Repeats every day"])
        assertReads(read("daily row ko", row(), in: try korean()), ["Read mail, 집중 0회, 매일 반복"])
        for title in ["Write report", "Call bank"] {
            tracker.toggleDone(try XCTUnwrap(tracker.addTask(titled: title)).id)
        }
        tracker.toggleDone(task.id)
        let list = TaskListView(tracker: tracker, showsDone: true).frame(width: 268)
        _ = read("daily kept", list, in: english, after: [.press("Delete all completed")])
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Read mail"])
        XCTAssertFalse(read("daily alone", list, in: english).contains { $0.contains("Delete all completed") })
    }

    func testDueDatesAreShownAndRead() throws {
        let today = DueDay(year: 2026, month: 12, day: 30)
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        func row(draft: String? = nil) -> some View {
            TaskRow(task: tracker.data.tasks[0], isActive: true, tracker: tracker, today: today, draft: draft)
                .frame(width: 268)
        }
        assertReads(read("due unset en", row(draft: "Write report"), in: english), ["MenuButton: not set"])
        XCTAssertFalse(read("due none en", row(), in: english).contains { $0.contains("Due") })
        let days = [(-1, "Was due Tue, Dec 29", "12월 29일"), (0, "Due today", "오늘까지"), (1, "Due tomorrow", "내일까지"), (2, "Due Fri, Jan 1", "1월 1일")]
        for (offset, text, koreanText) in days {
            tracker.setDueDay(today.adding(days: offset), for: id)
            assertReads(read("due \(offset) en", row(), in: english), ["Write report, 0 focus sessions, \(text)"])
            assertReads(read("due \(offset) ko", row(), in: try korean()), [koreanText])
        }
        assertReads(read("due set en", row(draft: "Write report"), in: english), ["MenuButton: Fri, Jan 1"])
        assertReads(read("due set ko", row(draft: "Write report"), in: try korean()), ["MenuButton: 1월 1일"])
        tracker.setDueDay(today.adding(days: 1), for: id)
        let large = row().scaleEffect(2).frame(width: 536, height: 60)
        assertShows(try ScreenReader.read("due row", large), ["Write report", "Tomorrow"])
        assertShows(try ScreenReader.read("due row renaming", row(draft: "Send report")), ["Send report"])
        tracker.toggleDone(id)
        XCTAssertFalse(read("due done en", row(), in: english).contains { $0.contains("Due") })
    }

    func testALongListCanShowOnlyTheTasksThatAreDue() throws {
        let today = DueDay(year: 2026, month: 12, day: 30)
        let ids = try (1...5).map { try XCTUnwrap(tracker.addTask(titled: "Task \($0)")).id }
        tracker.setDueDay(today, for: ids[1])
        let list = TaskListView(tracker: tracker, today: today).frame(width: 268)
        XCTAssertFalse(read("due short list", list, in: english).contains { $0.contains("Show only these") })
        let last = try XCTUnwrap(tracker.addTask(titled: "Task 6")).id
        tracker.setDueDay(today.adding(days: -1), for: last)
        assertReads(read("due long list en", list, in: english), ["Due today or overdue: 2", "Show only these", "Task 1, "])
        assertReads(read("due long list ko", list, in: try korean()), ["오늘까지이거나 지난 작업 2개", "이 작업만 보기"])
        let filtered = read("due filtered", list, in: english, after: [.press("Show only these")])
        assertReads(filtered, ["Task 2, 0 focus sessions, Due today", "Task 6, 0 focus sessions, Was due", "Show all tasks"])
        XCTAssertFalse(filtered.contains { $0.contains("Task 1, ") })
        _ = read("due second picked", list, in: english, after: [.press("Show only these"), .key(19, 0x32, .command)])
        XCTAssertEqual(tracker.data.activeTaskID, last)
        let all = read("due all again", list, in: english, after: [.press("Show only these"), .press("Show all tasks")])
        assertReads(all, ["Task 1, ", "Show only these"])
    }

    func testOverdueTasksMoveToTodayWithOneButton() throws {
        let today = DueDay(year: 2026, month: 12, day: 30)
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        tracker.setDueDay(today, for: id)
        let list = TaskListView(tracker: tracker, today: today).frame(width: 268)
        XCTAssertFalse(read("overdue none", list, in: english).contains { $0.contains("Overdue") })
        tracker.setDueDay(today.adding(days: -1), for: id)
        assertReads(read("overdue en", list, in: english), ["Overdue tasks: 1", "Move to today"])
        assertReads(read("overdue ko", list, in: try korean()), ["마감일이 지난 작업 1개", "오늘로 옮기기"])
        let moved = read("overdue moved", list, in: english, after: [.press("Move to today")])
        assertReads(moved, ["Moved to today: 1", "Undo", "Write report, 0 focus sessions, Due today"])
        XCTAssertFalse(moved.contains { $0.contains("Overdue") })
        assertReads(read("overdue moved ko", list, in: try korean()), ["작업 1개를 오늘로 옮겼어요", "되돌리기"])
        assertReads(read("overdue undone", list, in: english, after: [.press("Undo")]), ["Overdue tasks: 1", "Was due"])
        XCTAssertEqual(tracker.data.tasks[0].dueDay, today.adding(days: -1))
    }

    func testCompletedTasksShowWhenTheyWereFinished() throws {
        for (title, days) in [("Write report", 0), ("Call bank", 1), ("Read book", 4)] {
            let id = try XCTUnwrap(tracker.addTask(titled: title)).id
            tracker.toggleDone(id, at: date - Double(days) * 86_400)
        }
        tracker.forgetFinish()
        let list = TaskListView(tracker: tracker, today: DueDay(date, timeZone: .gmt), showsDone: true)
            .environment(\.timeZone, .gmt)
            .frame(width: 268)
        let lines = read("done when en", list, in: english).map { $0.replacingOccurrences(of: "\u{202F}", with: " ") }
        assertReads(lines, [
            "Write report, 0 focus sessions, Finished: 6:13 AM",
            "Call bank, 0 focus sessions, Finished: Yesterday",
            "Read book, 0 focus sessions, Finished: Tue, May 5"
        ])
        assertReads(read("done when ko", list, in: try korean()), ["완료: 오전 6:13", "완료: 어제", "완료: 5월 5일"])
        assertShows(try ScreenReader.read("done when", list), ["Write report", "Call bank", "Read book"])
        tracker.toggleDone(tracker.data.tasks[0].id)
        XCTAssertEqual(read("done when undone", list, in: english).filter { $0.contains("Finished:") }.count, 2)
    }

    func testCompletedTasksCompareThePlanWithTheFocusTheyTook() throws {
        let done = [(2, 3), (3, 5), (3, 3)].map {
            TaskItem(title: "Write report", isDone: true, completedFocuses: $0.1, estimatedFocuses: $0.0, doneAt: date)
        }
        try TrackerStore(fileURL: folder.appending(path: "reviewed.json")).save(TrackerData(tasks: done))
        let reviewed = Tracker(store: TrackerStore(fileURL: folder.appending(path: "reviewed.json")))
        let list = TaskListView(tracker: reviewed, showsDone: true).frame(width: 268)
        assertReads(read("reviewed en", list, in: english), ["Planned 8 sessions, took 11, 38% more"])
        assertReads(read("reviewed ko", list, in: try korean()), ["예상 8회, 실제 11회로 38% 많아요"])
        let folded = TaskListView(tracker: reviewed).frame(width: 268)
        XCTAssertFalse(read("reviewed folded", folded, in: english).contains { $0.contains("Planned") })
    }

    func testTaskShowsItsOwnFocusLength() throws {
        tracker.addTask(titled: "Write report /50m")
        let list = TaskListView(tracker: tracker).frame(width: 268)
        assertReads(read("length en", list, in: english), ["Write report, 0 focus sessions, 50 min focus"])
        assertReads(read("length ko", list, in: try korean()), ["집중 50분"])
        let typing = TaskListView(tracker: tracker, newTitle: "Read book /45m /2").frame(width: 268)
        assertReads(read("length typed", typing, in: english), ["Estimated focus sessions: 2, 45 min focus"])
        assertShows(try ScreenReader.read("task length", list), ["Write report"])
    }

    func testTasksCanBeNarrowedToOneTag() throws {
        for index in 1...4 { tracker.addTask(titled: "Report \(index) #work") }
        for index in 1...4 { tracker.addTask(titled: "Chapter \(index) #book") }
        func list(_ tag: String? = nil, query: String = "") -> some View {
            TaskListView(tracker: tracker, query: query, chosenTag: tag).frame(width: 268)
        }
        let isMenu = { (line: String) in line.contains("MenuButton: ") }
        XCTAssertFalse(read("tags short list", list("work"), in: english).contains(where: isMenu))
        tracker.addTask(titled: "Walk")
        assertReads(read("tags all", list(), in: english), ["MenuButton: All tasks", "Report 1 #work", "Chapter 1 #book"])
        let work = read("tags work", list("work"), in: english)
        assertReads(work, ["MenuButton: work", "Report 1 #work", "Report 4 #work"])
        XCTAssertFalse(work.contains { $0.contains("Chapter") || $0.contains("Walk") })
        assertReads(read("tags ko", list("work"), in: try korean()), ["MenuButton: work", "Report 1 #work, 집중 0회"])
        let found = read("tags with a search", list("work", query: "Chapter"), in: english)
        assertReads(found, ["Chapter 1 #book"])
        XCTAssertFalse(found.contains(where: isMenu))
        assertShows(try ScreenReader.read("tags", list("work")), ["Report 1", "Report 4"])
        _ = read("tags number key", list("book"), in: english, after: [.key(19, 0x32, .command)])
        XCTAssertEqual(tracker.activeTask?.title, "Chapter 2 #book")
    }

    func testPickedTaskShowsItsNoteAndOpensItWithAShortcut() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Pay rent")).id
        let other = try XCTUnwrap(tracker.addTask(titled: "Read book")).id
        let list = TaskListView(tracker: tracker).frame(width: 268)
        XCTAssertFalse(read("no note", list, in: english).contains { $0.contains("ote") })
        let empty = read("new note", list, in: english, after: [.key(45, 0x6E, [.command, .option])])
        assertReads(empty, ["Note for Pay rent", "Save note", "Cancel"])
        tracker.setNote("Ask Mina about the deposit", for: id)
        assertReads(read("note en", list, in: english), ["Edit the note of Pay rent", "Edit note, Ask Mina about the deposit"])
        assertReads(read("note ko", list, in: try korean()), ["Pay rent 메모 고치기", "메모 고치기, Ask Mina about the deposit"])
        assertShows(try ScreenReader.read("note", list), ["Ask Mina about the deposit"])
        let opened = read("note opened", list, in: english, after: [.press("Edit note")])
        assertReads(opened, ["Note for Pay rent", "Note, Ask Mina about the deposit"])
        let cancelled = read("note cancelled", list, in: english, after: [.press("Edit note"), .press("Cancel")])
        assertReads(cancelled, ["Edit note, Ask Mina about the deposit"])
        _ = read("note saved", list, in: english, after: [.press("Edit note"), .press("Save note")])
        XCTAssertEqual(tracker.activeTask?.note, "Ask Mina about the deposit")
        tracker.selectTask(other)
        let elsewhere = read("other task", list, in: english)
        assertReads(elsewhere, ["Edit the note of Pay rent"])
        XCTAssertFalse(elsewhere.contains { $0.contains("Ask Mina") })
    }

    func testFoldingSectionsAreStillReadWithTheirState() throws {
        for (isOpen, state) in [(false, "0"), (true, "1")] {
            let section = FoldingSection(title: "Session log", isOpen: .constant(isOpen)) { Text("Inside") }.frame(width: 268)
            let lines = read("folding section \(state)", section, in: english)
            assertReads(lines, ["DisclosureTriangle: Session log, \(state)"])
            XCTAssertEqual(lines.contains { $0.contains("Inside") }, isOpen)
        }
    }

    func testStepsOfANoteAreTickedInTheList() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Move")).id
        tracker.setNote("- Pack books\n- Call Mina", for: id)
        let list = TaskListView(tracker: tracker).frame(width: 268)
        let steps = read("steps", list, in: english)
        assertReads(steps, ["Edit the note of Move, 0 of 2 steps done", "Edit note, 0 of 2 steps done", "Mark Pack books as done"])
        assertShows(try ScreenReader.read("steps", list), ["of 2 steps done", "Pack books", "Call Mina"])
        let ticked = read("step ticked", list, in: english, after: [.press("Mark Call Mina as done")])
        assertReads(ticked, ["Edit note, 1 of 2 steps done", "Mark Pack books as done", "Mark Call Mina as not done"])
        XCTAssertEqual(tracker.activeTask?.note, "- Pack books\n- [x] Call Mina")
        assertReads(read("steps ko", list, in: try korean()), ["메모 고치기, 단계 2개 중 1개 끝냄", "Pack books"])
        assertShows(try ScreenReader.read("step ticked", list), ["1 of 2 steps done", "Pack books"])
        tracker.setNote("Ring twice\n- Pack books", for: id)
        assertReads(read("steps and text", list, in: english), ["Edit note, Ring twice", "Mark Pack books as done"])
        let editing = read("steps edited", list, in: english, after: [.press("Edit note")])
        assertReads(editing, ["Note, Ring twice", "Start a line with - to make a step"])
    }

    func testStepsAreAddedBelowTheList() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Move")).id
        tracker.setNote("- Pack books", for: id)
        let list = TaskListView(tracker: tracker).frame(width: 268)
        let adding = read("adding steps en", list, in: english, after: [.press("Add steps to Move")])
        assertReads(adding, ["Next step of Move", "Done", "Mark Pack books as done"])
        XCTAssertFalse(adding.contains { $0.contains("Add steps to Move") })
        assertReads(read("adding steps ko", list, in: try korean()), ["Move 단계 더하기"])
        let done = read("adding steps done", list, in: english, after: [.press("Add steps to Move"), .press("Done")])
        assertReads(done, ["Add steps to Move"])
        XCTAssertFalse(done.contains { $0.contains("Next step of Move") })
        XCTAssertEqual(tracker.activeTask?.note, "- Pack books")
    }

    func testOlderCompletedTasksAreDeletedApartFromThoseOfToday() throws {
        let ids = try ["Read book", "Call bank", "Write report"].map { try XCTUnwrap(tracker.addTask(titled: $0)).id }
        for (id, daysAgo) in zip(ids, [3.0, 1, 0]) { tracker.toggleDone(id, at: date - daysAgo * 24 * 3600) }
        tracker.forgetFinish()
        let list = TaskListView(tracker: tracker, today: DueDay(date), showsDone: true).frame(width: 268)
        assertReads(read("older done ko", list, in: try korean()), ["어제까지 끝낸 작업 지우기", "완료한 작업 모두 지우기"])
        let button = "Delete those finished before today"
        let deleted = read("older done deleted", list, in: english, after: [.press(button)])
        assertReads(deleted, ["Deleted 2 tasks", "Undo", "Completed tasks: 1", "Write report"])
        XCTAssertFalse(deleted.contains { $0.contains(button) })
        XCTAssertEqual(tracker.doneTasks.map(\.id), [ids[2]])
    }

    func testCompletedTaskCanBeDoneAgain() throws {
        let id = try XCTUnwrap(tracker.addTask(titled: "Pay rent /2")).id
        let list = TaskListView(tracker: tracker, showsDone: true).frame(width: 268)
        XCTAssertFalse(AccessibilityReader.actions(on: "Pay rent", in: list).contains { $0.name == "Do it again" })
        tracker.toggleDone(id)
        XCTAssertTrue(AccessibilityReader.perform("Do it again", on: "Pay rent", in: list))
        XCTAssertEqual(tracker.openTasks.map(\.title), ["Pay rent"])
        assertReads(read("again en", list, in: english), ["Added Pay rent", "Undo", "Completed tasks: 1"])
        assertReads(read("again ko", list, in: try korean()), ["Pay rent 작업을 더했어요"])
        _ = read("again undone", list, in: english, after: [.press("Undo")])
        XCTAssertEqual(tracker.data.tasks.map(\.id), [id])
    }

    func testTasksAreSortedByDueDateWithAShortcut() throws {
        let today = DueDay(year: 2026, month: 12, day: 30)
        for title in ["Write report", "Read book"] { tracker.addTask(titled: title) }
        tracker.setDueDay(today, for: tracker.data.tasks[1].id)
        let list = TaskListView(tracker: tracker, today: today).frame(width: 268)
        let sorted = read("sorted en", list, in: english, after: [.key(1, 0x73, [.command, .option])])
        assertReads(sorted, ["Sorted by due date", "Undo"])
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Read book", "Write report"])
        assertReads(read("sorted ko", list, in: try korean()), ["마감일순으로 정렬했어요", "되돌리기"])
        _ = read("sorted undone", list, in: english, after: [.press("Undo")])
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Write report", "Read book"])
    }

    func testThePopoverCountsDueDatesFromItsOwnClock() throws {
        let seoul = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        tracker.setDueDay(DueDay(date, timeZone: seoul), for: id)
        let view = popover().environment(\.timeZone, seoul)
        assertReads(read("due popover", view, in: english), ["Due today"])
        pass(24 * 3600)
        assertReads(read("due popover next day", view, in: english), ["Was due"])
    }

    func testAllCompletedTasksCanBeDeletedAndBroughtBackAtOnce() throws {
        for title in ["Write report", "Read book", "Call bank"] {
            let task = try XCTUnwrap(tracker.addTask(titled: title))
            if title != "Read book" { tracker.toggleDone(task.id) }
        }
        let before = tracker.data
        let list = TaskListView(tracker: tracker, showsDone: true).frame(width: 268)
        assertReads(read("done tasks ko", list, in: try korean()), ["완료한 작업 모두 지우기"])
        let deleted = read("done tasks deleted", list, in: english, after: [.press("Delete all completed")])
        assertReads(deleted, ["Deleted 2 tasks", "Undo", "Edit Read book"])
        XCTAssertFalse(deleted.contains { $0.contains("Edit Write report") || $0.contains("Completed tasks") })
        assertReads(read("done tasks deleted ko", list, in: try korean()), ["작업 2개를 지웠어요"])
        _ = read("done tasks undone", list, in: english, after: [.press("Undo")])
        XCTAssertEqual(tracker.data, before)
    }

    func testPastedTasksCanBeTakenBack() throws {
        tracker.addTask(titled: "Write report")
        tracker.addTasks(titled: ["Read book", "Call bank"])
        let list = TaskListView(tracker: tracker).frame(width: 268)
        assertReads(read("tasks added ko", list, in: try korean()), ["작업 2개를 더했어요", "되돌리기"])
        let undone = read("tasks added", list, in: english, after: [.press("Undo")])
        XCTAssertFalse(undone.contains { $0.contains("Added") || $0.contains("Deleted") })
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Write report"])
    }

    func testSessionRowsAreReadAsOneItemWithTheirOwnDeleteButton() throws {
        tracker.addTask(titled: "Write report")
        controller.onCompletion = tracker.record
        controller.toggle()
        pass(1500)
        let log = SessionLogList(tracker: tracker, selection: SessionLogSelection()).frame(width: 268)
        assertReads(read("log en", log, in: english), ["Focus: Write report, May 9, 2026", "Delete Focus: Write report, May 9, 2026"])
        assertReads(read("log ko", log, in: try korean()), ["집중: Write report, 2026년 5월 9일", "집중: Write report 지우기, 2026년 5월 9일"])
    }

    func testSessionLogTurnsThroughDaysWithSessions() throws {
        let hour: TimeInterval = 3600
        for hoursAgo in [97.0, 96, 24, 0] {
            tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - hoursAgo * hour))
        }
        func log() -> some View {
            SessionLogList(tracker: tracker, selection: SessionLogSelection()).frame(width: 268)
        }
        let earlier = AccessibilityReader.Step.press("Earlier day")
        let later = AccessibilityReader.Step.press("Later day")
        XCTAssertTrue(read("log latest", log(), in: english).contains("StaticText: Latest sessions"))
        assertReads(read("log latest ko", log(), in: try korean()), ["이전 날짜", "최근 세션", "다음 날짜"])
        assertReads(read("log one day", log(), in: english, after: [earlier]), ["Sat, May 9, 2026", "1 session, 25 min"])
        let twoDays = read("log two days", log(), in: english, after: [earlier, earlier])
        assertReads(twoDays, ["Fri, May 8, 2026", "Delete Focus, May 8, 2026"])
        XCTAssertFalse(twoDays.contains { $0.contains("May 9") || $0.contains("May 5") })
        let oldest = read("log oldest day", log(), in: english, after: [earlier, earlier, earlier])
        assertReads(oldest, ["Tue, May 5, 2026", "2 sessions, 50 min"])
        XCTAssertEqual(read("log past oldest", log(), in: english, after: [earlier, earlier, earlier, earlier]), oldest)
        XCTAssertEqual(read("log back a day", log(), in: english, after: [earlier, earlier, earlier, later]), twoDays)
        assertReads(read("log back to latest", log(), in: english, after: [earlier, later]), ["Latest sessions"])
    }

    func testADayInTheLogIsCopiedAsText() throws {
        tracker.addTask(titled: "Write report")
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date))
        var copied: [String] = []
        let log = SessionLogList(tracker: tracker, selection: SessionLogSelection(), copy: { copied.append($0) })
            .frame(width: 268)
        XCTAssertFalse(read("day copy latest", log, in: english).contains { $0.contains("Copy as text") })
        let pressed = read("day copy en", log, in: english, after: [.press("Earlier day"), .press("Copy as text")])
        assertReads(pressed, ["Copied"])
        XCTAssertEqual(copied.map { $0.replacingOccurrences(of: "\u{202F}", with: " ") }, [
            "Sat, May 9, 2026: 1 session, 25 min\n- 2:48 PM–3:13 PM Write report (25 min)"
        ])
        _ = read("day copy ko", log, in: try korean(), after: [.press("글로 복사하기")])
        XCTAssertEqual(copied.last?.contains("오후 2:48–오후 3:13"), true)
    }

    func testPressingATaskShowsOnlyItsSessions() throws {
        tracker.addTask(titled: "Write report")
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - 9 * 24 * 3600))
        tracker.addTask(titled: "Read mail")
        let mail = try XCTUnwrap(tracker.data.tasks.last?.id)
        for (hoursAgo, task) in [(3.0, mail), (2, tracker.data.tasks[0].id), (1, nil)] {
            tracker.addMissedSession(SessionEntry(taskID: task, endedAt: date - hoursAgo * 3600, minutes: 25), at: date)
        }
        let selection = SessionLogSelection()
        func screen() -> some View {
            VStack {
                TaskFocusDetails(data: tracker.data, now: date, onOpen: { selection.open($0) })
                SessionLogList(tracker: tracker, selection: selection)
            }
            .frame(width: 268)
        }
        let report = read("task sessions en", screen(), in: english, after: [.press("Write report")])
        XCTAssertEqual(selection.task, .task(tracker.data.tasks[0].id))
        XCTAssertTrue(selection.isOpen)
        assertReads(report, ["Write report, 2 sessions, 50 min", "Delete Focus: Write report", "Show all tasks"])
        XCTAssertFalse(report.contains { $0.contains("Delete Focus: Read mail") || $0.contains("Earlier day") })
        assertReads(read("task sessions ko", screen(), in: try korean()), ["모든 작업 보기", "집중 2회, 50분"])
        assertShows(try ScreenReader.read("task sessions", screen()), ["Write report", "Show all tasks"])
        let none = read("sessions without a task", screen(), in: english, after: [.press("No task")])
        XCTAssertEqual(none.filter { $0.contains("No task, 1 session, 25 min") }.count, 2)
        XCTAssertFalse(none.contains { $0.contains("Delete Focus: ") })
        let all = read("task sessions closed", screen(), in: english, after: [.press("Show all tasks")])
        XCTAssertNil(selection.task)
        assertReads(all, ["Latest sessions", "Delete Focus: Read mail", "Delete Focus: Write report"])
        selection.open(.task(mail))
        selection.open(date)
        XCTAssertNil(selection.task)
        XCTAssertEqual(selection.timesOpened, 4)
    }

    func testALongLogIsSearchedByTaskAndNote() throws {
        tracker.addTask(titled: "Write report")
        for daysAgo in 1...9 {
            let entry = SessionEntry(taskID: nil, endedAt: date - Double(daysAgo) * 24 * 3600, minutes: 25)
            tracker.addMissedSession(entry, at: date)
        }
        let selection = SessionLogSelection()
        let log = SessionLogList(tracker: tracker, selection: selection).frame(width: 268)
        XCTAssertFalse(try ScreenReader.read("search short log", log).contains("Find by task"))
        let report = SessionEntry(
            taskID: tracker.data.tasks[0].id,
            endedAt: date - 3600,
            minutes: 50,
            note: "Budget numbers"
        )
        tracker.addMissedSession(report, at: date)
        XCTAssertTrue(try ScreenReader.read("search long log", log).contains("Find by task or note"))
        selection.query = "budget REP"
        let found = read("search found en", log, in: english)
        assertReads(found, ["1 session, 50 min", "Delete Focus: Write report", "Show all sessions"])
        XCTAssertEqual(found.filter { $0.contains("Delete Focus") }.count, 1)
        XCTAssertFalse(found.contains { $0.contains("Earlier day") })
        assertReads(read("search found ko", log, in: try korean()), ["집중 1회, 50분", "모든 세션 보기"])
        let cleared = read("search cleared", log, in: english, after: [.press("Show all sessions")])
        XCTAssertEqual(selection.query, "")
        assertReads(cleared, ["Latest sessions"])
        selection.query = "garden"
        assertReads(read("search missing en", log, in: english), ["No matching sessions"])
        assertReads(read("search missing ko", log, in: try korean()), ["찾는 세션이 없어요"])
        selection.open(date)
        XCTAssertEqual(selection.query, "")
    }

    func testADayInTheLogShowsWhenItsSessionsHappened() throws {
        let hour: TimeInterval = 3600
        for hoursAgo in [51.0, 26, 24] {
            tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - hoursAgo * hour))
        }
        tracker.record(PomodoroTimer.Completion(phase: .shortBreak, duration: 300, endedAt: date - 24 * hour + 300))
        func log() -> some View {
            SessionLogList(tracker: tracker, selection: SessionLogSelection()).frame(width: 268)
        }
        let earlier = AccessibilityReader.Step.press("Earlier day")
        XCTAssertFalse(read("band latest", log(), in: english).contains { $0.contains("Sessions from") })
        assertReads(read("band en", log(), in: english, after: [earlier]), ["StaticText: Sessions from 12:48", "to 3:18"])
        XCTAssertFalse(read("band one session", log(), in: english, after: [earlier, earlier]).contains { $0.contains("Sessions from") })
        let timeline = try XCTUnwrap(DayTimeline(sessions: Array(tracker.data.sessions.dropFirst())))
        let band = DayTimelineView(timeline: timeline).frame(width: 268)
        assertReads(read("band ko", band, in: try korean()), ["오후 12:48부터 오후 3:18까지의 세션이에요"])
        assertShows(try ScreenReader.read("band", band), ["12:48", "3:18"])
    }

    func testDeletingTheLastSessionOfADayCanBeUndoneThere() throws {
        for daysAgo in [2.0, 1, 0] {
            tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - daysAgo * 24 * 3600))
        }
        func log() -> some View {
            SessionLogList(tracker: tracker, selection: SessionLogSelection()).frame(width: 268)
        }
        let name = "Delete Focus, \(rowDate(date - 24 * 3600))"
        let earlier = AccessibilityReader.Step.press("Earlier day")
        let emptied = read("log day emptied", log(), in: english, after: [earlier, earlier, .press(name)])
        assertReads(emptied, ["Session deleted", "Undo", "Fri, May 8, 2026", "0 sessions, 0 min"])
        XCTAssertEqual(tracker.data.sessions.count, 2)
        tracker.restoreRemovedSession()
        let undone = read("log day restored", log(), in: english, after: [earlier, earlier, .press(name), .press("Undo")])
        assertReads(undone, ["Fri, May 8, 2026", "1 session, 25 min", name])
        XCTAssertEqual(tracker.data.sessions.count, 3)
    }

    func testMissedSessionFormIsReadAndAddsASession() throws {
        tracker.addTask(titled: "Write report")
        controller.onCompletion = tracker.record
        controller.toggle()
        pass(1500)
        pass(3600)
        func form(_ secondsAgo: TimeInterval, _ minutes: Int) -> some View {
            SessionForm(
                tracker: tracker,
                now: date,
                session: SessionEntry(
                    taskID: tracker.data.activeTaskID,
                    endedAt: date - secondsAgo,
                    minutes: minutes
                ),
                onClose: {}
            )
            .frame(width: 268)
        }
        assertReads(read("missed en", form(0, 30), in: english), ["PopUpButton: Task, Write report", "DateTimeArea: Ended at, 2026-05-09", "TextField: Length in minutes, 30", "Cancel", "Add session"])
        assertReads(read("missed ko", form(0, 30), in: try korean()), ["PopUpButton: 작업, Write report", "DateTimeArea: 끝난 시각, 2026-05-09", "TextField: 길이(분), 30", "취소", "세션 추가"])
        assertReads(read("missed overlap en", form(3600, 30), in: english), ["Overlaps a saved session: Focus, "])
        assertReads(read("missed overlap ko", form(3600, 30), in: try korean()), ["저장된 세션과 겹쳐요: 집중, "])
        assertReads(read("missed zero en", form(0, 0), in: english), ["Enter a length from 1 to 180 minutes"])
        assertReads(read("missed zero ko", form(0, 0), in: try korean()), ["길이는 1분에서 180분까지 넣을 수 있어요"])
        assertReads(read("missed future en", form(-3600, 30), in: english), ["The end time is in the future"])
        assertReads(read("missed future ko", form(-3600, 30), in: try korean()), ["끝난 시각이 지금보다 뒤예요"])
        _ = AccessibilityReader.read("missed zero pressed", form(0, 0), after: [.press("Add session")])
        XCTAssertEqual(tracker.data.sessions.count, 1)
        _ = AccessibilityReader.read("missed pressed", form(0, 30), after: [.press("Add session")])
        XCTAssertEqual(tracker.data.sessions.map(\.duration), [1500, 1800])
        XCTAssertEqual(tracker.data.sessions[1].taskID, tracker.data.tasks[0].id)
        let log = SessionLogList(tracker: tracker, selection: SessionLogSelection()).frame(width: 268)
        assertReads(read("added ko", log, in: try korean()), ["세션을 추가했어요", "되돌리기"])
        assertReads(AccessibilityReader.read("added undone", log, after: [.press("Undo")]), ["Focus: Write report"])
        XCTAssertEqual(tracker.data.sessions.map(\.duration), [1500])
    }

    func testNoteIsWrittenInTheFormAndReadInTheLog() throws {
        tracker.addTask(titled: "Write report")
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - 3600))
        let log = SessionLogList(tracker: tracker, selection: SessionLogSelection()).frame(width: 268)
        let height = NSHostingView(rootView: log).fittingSize.height
        let saved = SavedSession(session: tracker.data.sessions[0], index: 0)
        let form = SessionForm(tracker: tracker, now: date, editing: saved, onClose: {}).frame(width: 268)
        assertReads(read("note form en", form, in: english), ["TextField: Note"])
        assertReads(read("note form ko", form, in: try korean()), ["TextField: 메모"])
        assertShows(try ScreenReader.read("note form", form), ["Note", "What you did", "Length in minutes"])
        var entry = SessionEntry(of: saved.session)
        entry.note = "First draft"
        XCTAssertTrue(tracker.updateSession(saved, to: entry, at: date))
        tracker.record(PomodoroTimer.Completion(phase: .shortBreak, duration: 300, endedAt: date - 3300))
        assertReads(read("note log", log, in: english), ["Focus: Write report, ", "First draft"])
        assertShows(try ScreenReader.read("note log", log), ["Write report", "First draft", "Short Break"])
        XCTAssertGreaterThanOrEqual(NSHostingView(rootView: log).fittingSize.height, height + 56)
        let edited = SavedSession(session: tracker.data.sessions[0], index: 0)
        let again = SessionForm(tracker: tracker, now: date, editing: edited, onClose: {}).frame(width: 268)
        assertReads(read("note form again", again, in: english), ["TextField: Note, First draft"])
    }

    func testFocusThatJustEndedTakesANoteInThePopover() throws {
        controller.onCompletion = tracker.record
        controller.toggle()
        XCTAssertFalse(read("note while focusing", popover(), in: english).contains { $0.contains("TextField: Note") })
        pass(1500)
        let asked = read("note asked en", popover(), in: english)
        assertReads(asked, ["TextField: Note"])
        XCTAssertFalse(asked.contains { $0.contains("Add note") })
        assertReads(read("note asked ko", popover(), in: try korean()), ["TextField: 메모"])
        assertShows(try ScreenReader.read("note asked", popover()), ["What did you just do?"])
        let focus = try XCTUnwrap(tracker.focusWithoutNote(endedAt: date))
        let typed = FocusNoteField(tracker: tracker, now: date, focus: focus, note: " First draft ").frame(width: 268)
        assertReads(read("note typed ko", typed, in: try korean()), ["메모 넣기"])
        _ = read("note added", typed, in: english, after: [.press("Add note")])
        XCTAssertEqual(tracker.data.sessions.map(\.note), ["First draft"])
        XCTAssertFalse(read("note given", popover(), in: english).contains { $0.contains("TextField: Note") })
        controller.toggle()
        pass(300)
        XCTAssertFalse(read("note after break", popover(), in: english).contains { $0.contains("TextField: Note") })
    }

    func testSavedSessionIsEditedFromTheLog() throws {
        tracker.addTask(titled: "Write report")
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - 3600))
        tracker.record(PomodoroTimer.Completion(phase: .shortBreak, duration: 300, endedAt: date - 3300))
        let log = SessionLog(tracker: tracker, now: date, focusDuration: 1500, selection: SessionLogSelection())
            .frame(width: 268)
        let name = "Edit Focus: Write report, \(rowDate(date - 3600))"
        let opened = read("edit opened", log, in: english, after: [.press(name)])
        assertReads(opened, [
            "PopUpButton: Task, Write report", "DateTimeArea: Ended at, ", "TextField: Length in minutes, 25",
            "Button: Cancel", "Button: Save changes"
        ])
        XCTAssertFalse(opened.contains { $0.contains("Overlaps") || $0.contains("Add a missed session") })
        let brief = read("edit break", log, in: english, after: [.press("Edit Short Break, \(rowDate(date - 3300))")])
        assertReads(brief, ["TextField: Length in minutes, 5"])
        XCTAssertFalse(brief.contains { $0.contains("PopUpButton") })
        let korean = try korean()
        assertReads(read("edit ko", log, in: korean), ["집중: Write report 고치기, 2026년 5월 9일"])
        let saved = SavedSession(session: tracker.data.sessions[0], index: 0)
        assertReads(
            read("edit form ko", SessionForm(tracker: tracker, now: date, editing: saved, onClose: {}), in: korean),
            ["PopUpButton: 작업, Write report", "TextField: 길이(분), 25", "Button: 고친 내용 저장"]
        )
        XCTAssertTrue(tracker.updateSession(
            saved,
            to: SessionEntry(taskID: nil, endedAt: date - 7200, minutes: 50),
            at: date
        ))
        assertReads(read("edited ko", log, in: korean), ["세션을 고쳤어요", "되돌리기"])
        assertReads(read("edit undone", log, in: english, after: [.press("Undo")]), ["Focus: Write report, "])
        XCTAssertEqual(tracker.data.sessions.map(\.duration), [1500, 300])
    }

    private func rowDate(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(
            date: .abbreviated,
            time: .shortened,
            locale: english.locale,
            timeZone: TimeZone(identifier: "Asia/Seoul")!
        ))
    }

    private func read(
        _ name: String,
        _ view: some View,
        in language: Language,
        after steps: [AccessibilityReader.Step]
    ) -> [String] {
        AccessibilityReader.read(
            name,
            view.environment(\.strings, language.strings).environment(\.locale, language.locale),
            after: steps
        )
    }

    func testMissedSessionStartsFromNowAndTheFocusLength() {
        let entry = MissedSessionEntry(tracker: tracker, now: date, focusDuration: 3000).frame(width: 268)
        let opened = AccessibilityReader.read("missed opened", entry, after: [.press("Add a missed session")])
        assertReads(opened, ["PopUpButton: Task, No task", "TextField: Length in minutes, 50", "Add session"])
        XCTAssertFalse(opened.contains { $0.contains("future") })
        let closed = AccessibilityReader.read(
            "missed closed",
            entry,
            after: [.press("Add a missed session"), .press("Cancel")]
        )
        assertReads(closed, ["Add a missed session"])
        XCTAssertTrue(tracker.data.sessions.isEmpty)
    }

    func testFocusByTaskRowsAreReadWithTheirTotals() throws {
        let data = TrackerData(sessions: [SessionRecord(phase: .focus, duration: 1500, endedAt: date)])
        let list = TaskFocusList(items: TaskFocus.breakdown(of: data, days: 1, endingAt: date)).frame(width: 268)
        assertReads(read("focus by task en", list, in: english), ["No task, 1 session, 25 min"])
        assertReads(read("focus by task ko", list, in: try korean()), ["작업 없음, 집중 1회, 25분"])
        XCTAssertFalse(read("focus by one task", list, in: english).contains { $0.contains("%") })
    }

    func testFocusByTaskShowsHowTheTimeIsShared() throws {
        let task = TaskItem(title: "Write report")
        let data = TrackerData(tasks: [task], sessions: [
            SessionRecord(phase: .focus, duration: 4500, endedAt: date, taskID: task.id),
            SessionRecord(phase: .focus, duration: 1500, endedAt: date)
        ])
        let list = TaskFocusList(items: TaskFocus.breakdown(of: data, days: 1, endingAt: date)).frame(width: 268)
        assertReads(read("focus shares en", list, in: english), [
            "Write report, 1 session, 1 h 15 min, 75%", "No task, 1 session, 25 min, 25%"
        ])
        assertReads(read("focus shares ko", list, in: try korean()), ["집중 1회, 1시간 15분, 75%"])
        assertShows(try ScreenReader.read("focus shares", list), ["Write report", "No task"])
    }

    func testDailyGoalIsReadAndAdjusted() throws {
        let today = DailyStatistics(
            sessions: [SessionRecord(phase: .focus, duration: 1500, endedAt: date)],
            day: date
        )
        let view = DailyGoalView(goal: goal, today: today).frame(width: 268)
        assertReads(read("goal off en", view, in: english), ["Daily goal, off"])
        assertReads(read("goal off ko", view, in: try korean()), ["하루 목표, 꺼짐"])
        XCTAssertTrue(AccessibilityReader.increment("Daily goal", in: view))
        XCTAssertEqual(goal.target, 1)
        assertReads(read("goal reached en", view, in: english), ["Daily goal, 1 of 1 session, Goal reached"])
        assertReads(read("goal reached ko", view, in: try korean()), ["하루 목표, 1회 중 1회, 목표 달성"])
    }

    func testGoalSaysWhenItWillBeReached() throws {
        let seoul = try XCTUnwrap(TimeZone(identifier: "Asia/Seoul"))
        let today = DailyStatistics(
            sessions: [SessionRecord(phase: .focus, duration: 1500, endedAt: date)],
            day: date
        )
        func view() -> some View {
            DailyGoalView(goal: goal, today: today, timer: controller.timer, now: date)
                .frame(width: 268)
                .environment(\.timeZone, seoul)
        }
        XCTAssertFalse(read("goal time off", view(), in: english).contains { $0.contains("around") })
        goal.setTarget(3)
        assertReads(read("goal time en", view(), in: english), ["Goal reached around 4:08"])
        assertReads(read("goal time ko", view(), in: try korean()), ["오후 4:08쯤 목표를 채워요"])
        assertShows(try ScreenReader.read("goal time", view()), ["Daily goal: 1 of 3 sessions", "Goal reached around 4:08"])
        goal.setTarget(1)
        XCTAssertFalse(read("goal time reached", view(), in: english).contains { $0.contains("around") })
        goal.setTarget(3)
        assertReads(read("goal time popover", popover().environment(\.timeZone, seoul), in: english), ["Goal reached around"])
    }

    func testTimerLengthsAreReadAndAdjusted() throws {
        var changed: TimerConfiguration?
        let form = TimerLengthsForm(configuration: .standard) { changed = $0 }.frame(width: 268)
        assertReads(read("lengths en", form, in: english), [
            "Focus, 25 min", "Short break, 5 min", "Long break, 15 min", "Long break, after 4 sessions"
        ])
        assertReads(read("lengths ko", form, in: try korean()), [
            "집중, 25분", "짧은 휴식, 5분", "긴 휴식, 15분", "긴 휴식, 집중 4회 뒤",
            "휴식을 자동으로 시작, 0", "집중을 자동으로 시작, 0"
        ])
        XCTAssertTrue(AccessibilityReader.increment("Short break", in: form))
        XCTAssertEqual(changed?.shortBreakDuration, 360)
    }

    func testPresetIsReadAndSetsTheLengths() throws {
        var changed: TimerConfiguration?
        let form = TimerLengthsForm(configuration: .standard) { changed = $0 }.frame(width: 268)
        assertReads(read("presets en", form, in: english), [
            "Focus 15 min, short break 3 min, long break 10 min, 0",
            "Focus 25 min, short break 5 min, long break 15 min, 1",
            "Focus 50 min, short break 10 min, long break 30 min, 0"
        ])
        assertReads(read("presets ko", form, in: try korean()), ["집중 25분, 짧은 휴식 5분, 긴 휴식 15분, 1"])
        _ = read("preset pressed", form, in: english, after: [.press("Focus 50 min, short break 10 min, long break 30 min")])
        XCTAssertEqual(changed?.focusDuration, 3000)
        XCTAssertEqual(changed?.shortBreakDuration, 600)
        XCTAssertEqual(changed?.longBreakDuration, 1800)
        XCTAssertEqual(changed?.focusesPerLongBreak, 4)
        assertShows(try ScreenReader.read("presets", form), ["Presets", "15/3", "25/5", "50/10"])
    }

    func testFocusByTaskIsCopiedAsText() throws {
        tracker.addTask(titled: "Write report")
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date))
        var copied: [String] = []
        let view = TaskFocusDetails(data: tracker.data, now: date) { copied.append($0) }.frame(width: 268)
        let pressed = read("focus copied en", view, in: english, after: [.press("Copy as text")])
        XCTAssertEqual(copied, ["Sat, May 9, 2026: 1 session, 25 min\n- Write report: 1 session, 25 min"])
        assertReads(pressed, ["Copied"])
        XCTAssertFalse(pressed.contains { $0.contains("Copy as text") })
        assertReads(read("focus copy ko", view, in: try korean()), ["글로 복사하기"])
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - 29 * 24 * 3600))
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - 30 * 24 * 3600))
        let month = TaskFocusDetails(data: tracker.data, now: date, period: .month) { copied.append($0) }.frame(width: 268)
        assertReads(read("focus month en", month, in: english, after: [.press("Copy as text")]), ["2 sessions, 50 min"])
        XCTAssertEqual(copied.last?.hasSuffix("2026: 2 sessions, 50 min\n- Write report: 2 sessions, 50 min"), true)
        XCTAssertEqual(copied.last?.hasPrefix("Apr 10"), true)
        assertReads(read("focus month ko", month, in: try korean()), ["기간", "최근 30일"])
        assertShows(try ScreenReader.read("focus month", month), ["Write report", "Copy as text"])
        let empty = read("focus copy empty", TaskFocusDetails(data: TrackerData(), now: date), in: english)
        XCTAssertFalse(empty.contains { $0.contains("Copy as text") })

        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        Clipboard.copy(copied[0], to: pasteboard)
        XCTAssertEqual(pasteboard.string(forType: .string), copied[0])
    }

    func testFocusIsAddedUpAndCopiedByTag() throws {
        for title in ["Budget #work", "Mail #work", "Walk"] {
            let task = try XCTUnwrap(tracker.addTask(titled: title))
            tracker.addMissedSession(SessionEntry(taskID: task.id, endedAt: date, minutes: 25), at: date)
        }
        var copied: [String] = []
        var opened: [TaskFocus.ID] = []
        let view = TaskFocusDetails(
            data: tracker.data,
            now: date,
            copy: { copied.append($0) },
            onOpen: { opened.append($0) }
        )
        .frame(width: 268)
        assertReads(read("tags off", view, in: english), ["By tag, 0", "Budget #work, 1 session, 25 min, 34%"])
        let byTag = read("tags on", view, in: english, after: [.press("By tag"), .press("Copy as text")])
        assertReads(byTag, ["By tag, 1", "#work, 2 sessions, 50 min, 67%", "No tag, 1 session, 25 min, 33%"])
        XCTAssertFalse(byTag.contains { $0.contains("Budget") })
        XCTAssertEqual(copied, [
            "Sat, May 9, 2026: 3 sessions, 1 h 15 min\n- #work: 2 sessions, 50 min\n- No tag: 1 session, 25 min"
        ])
        _ = read("tag opened", view, in: english, after: [.press("By tag"), .press("#work")])
        XCTAssertEqual(opened, [.tag("work")])
        assertReads(read("tags ko", view, in: try korean(), after: [.press("태그별로")]), ["태그 없음, 집중 1회, 25분"])
    }

    func testTheLastDayWithFocusIsCopiedForTheMorningReport() throws {
        tracker.addTask(titled: "Write report")
        for daysAgo in [4.0, 2, 0] {
            tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - daysAgo * 24 * 3600))
        }
        var copied: [String] = []
        let view = TaskFocusDetails(data: tracker.data, now: date, period: .lastDay) { copied.append($0) }.frame(width: 268)
        assertReads(read("last day en", view, in: english, after: [.press("Copy as text")]), ["Thursday", "1 session, 25 min"])
        XCTAssertEqual(copied, ["Thu, May 7, 2026: 1 session, 25 min\n- Write report: 1 session, 25 min"])
        assertReads(read("last day ko", view, in: try korean()), ["목요일"])
        assertShows(try ScreenReader.read("last day", view), ["Write report", "Copy as text"])
    }

    func testLastWeekIsCopiedForTheWeeklyReport() throws {
        tracker.addTask(titled: "Write report")
        let thisWeek = try XCTUnwrap(Calendar.autoupdatingCurrent.dateInterval(of: .weekOfYear, for: date)).start
        for hours in [-200.0, -100, -20, 12] {
            tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: thisWeek + hours * 3600))
        }
        var copied: [String] = []
        let view = TaskFocusDetails(data: tracker.data, now: date, period: .lastWeek) { copied.append($0) }.frame(width: 268)
        assertReads(read("last week en", view, in: english, after: [.press("Copy as text")]), ["Last week", "2 sessions, 50 min"])
        XCTAssertEqual(copied.first?.components(separatedBy: "\n").last, "- Write report: 2 sessions, 50 min")
        assertReads(read("last week ko", view, in: try korean()), ["지난주"])
        let current = TaskFocusDetails(data: tracker.data, now: date, period: .thisWeek).frame(width: 268)
        assertReads(read("this week en", current, in: english), ["This week", "1 session, 25 min"])
    }

    func testLastMonthIsCopiedForAnInvoice() throws {
        tracker.addTask(titled: "Write report")
        for daysAgo in [40.0, 38, 20, 1, 0] {
            tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - daysAgo * 24 * 3600))
        }
        var copied: [String] = []
        let view = TaskFocusDetails(data: tracker.data, now: date, period: .lastMonth) { copied.append($0) }.frame(width: 268)
        assertReads(read("last month en", view, in: english, after: [.press("Copy as text")]), ["April", "2 sessions, 50 min"])
        XCTAssertEqual(copied.first?.components(separatedBy: "\n").last, "- Write report: 2 sessions, 50 min")
        XCTAssertTrue(copied.first?.hasPrefix("Apr 1") == true && copied.first?.contains("30, 2026: 2 sessions") == true)
        assertReads(read("last month ko", view, in: try korean()), ["4월"])
        let current = TaskFocusDetails(data: tracker.data, now: date, period: .thisMonth).frame(width: 268)
        assertReads(read("this month en", current, in: english), ["May", "2 sessions, 50 min"])
    }

    private func settings(_ configuration: TimerConfiguration) -> SettingsView {
        SettingsView(
            controller: TimerController(configuration: configuration),
            configurationStore: ConfigurationStore(defaults: defaults),
            preferences: AppPreferences(defaults: defaults),
            shortcuts: FocusShortcuts(app: ShortcutsApp(names: { [] }, run: { _ in }, runWhileQuitting: { _ in }), defaults: defaults),
            loginItem: LoginItem(service: LoginItemService(status: { .on }, register: {}, unregister: {})),
            backup: backup(tracker)
        )
    }

    func testSettingsWindowReadsTheValuesSavedBefore() throws {
        ConfigurationStore(defaults: defaults).save(TimerConfiguration(
            focusDuration: 3000,
            shortBreakDuration: 420,
            longBreakDuration: 1200,
            focusesPerLongBreak: 3,
            startsBreaksAutomatically: true
        ))
        preferences.setMenuBarContent(.icon)
        preferences.setPlaysAlertSound(false)
        let view = settings(ConfigurationStore(defaults: defaults).load())
        assertReads(read("settings en", view, in: english), [
            "Timer settings", "Focus, 50 min", "Short break, 7 min", "Long break, 20 min", "Long break, after 3 sessions",
            "Start breaks automatically, 1", "Start focus automatically, 0", "Menu bar", "Icon only",
            "Play a sound with alerts, 0", "Open at login, 1", "Back up", "Restore from a backup"
        ])
        assertReads(read("settings ko", view, in: try korean()), [
            "타이머 설정", "집중, 50분", "짧은 휴식, 7분", "긴 휴식, 20분", "긴 휴식, 집중 3회 뒤",
            "휴식을 자동으로 시작, 1", "집중을 자동으로 시작, 0", "메뉴바 표시", "아이콘만",
            "알림 소리 내기, 0", "로그인할 때 열기, 1", "백업하기", "백업에서 복원하기"
        ])
    }

    func testChangesInTheSettingsWindowAreSaved() {
        let view = settings(.standard)
        XCTAssertTrue(AccessibilityReader.increment("Short break", in: view))
        XCTAssertEqual(ConfigurationStore(defaults: defaults).load().shortBreakDuration, 360)
        XCTAssertEqual(view.controller.timer.configuration.shortBreakDuration, 360)
    }

    func testBackupButtonsAreRead() throws {
        let manager = backup(tracker)
        let empty = manager.currentBackup()
        tracker.addTask(titled: "Write report")
        try manager.restore(empty)
        let view = BackupView(backup: manager).frame(width: 268)
        assertReads(read("backup en", view, in: english), ["Back up", "Restore from a backup", "Backup restored.", "Undo", "Dismiss"])
        assertReads(read("backup ko", view, in: try korean()), ["백업하기", "백업에서 복원하기", "백업을 복원했어요.", "되돌리기", "닫기"])
    }

    func testChartReadsEachDayWithItsTotal() throws {
        let sessions = [SessionRecord(phase: .focus, duration: 1500, endedAt: date)]
        let view = DailyStatisticsView(sessions: sessions, goal: goal, now: date).frame(width: 268)
        assertReads(read("chart en", view, in: english), ["Saturday, May 9, 1 session, 25 min", "Friday, May 8, 0 sessions, 0 min"])
        assertReads(read("chart ko", view, in: try korean()), ["5월 9일 토요일, 집중 1회, 25분"])
    }

    func testDaysInARowAreShownFromTheSecondDay() throws {
        func view(days: Int) -> some View {
            let sessions = (0..<days).reversed().map {
                SessionRecord(phase: .focus, duration: 1500, endedAt: date - Double($0) * 24 * 3600)
            }
            return DailyStatisticsView(sessions: sessions, goal: goal, now: date).frame(width: 268)
        }
        XCTAssertFalse(read("streak one day", view(days: 1), in: english).contains { $0.contains("in a row") })
        assertReads(read("streak en", view(days: 3), in: english), ["Focused 3 days in a row"])
        assertReads(read("streak ko", view(days: 3), in: try korean()), ["3일 연속 집중"])
        assertShows(try ScreenReader.read("streak", view(days: 3)), ["Focused 3 days in a row"])
        goal.setTarget(1)
        assertReads(read("streak goal en", view(days: 3), in: english), ["Goal reached 3 days in a row"])
        assertReads(read("streak goal ko", view(days: 3), in: try korean()), ["3일 연속 목표 달성"])
        goal.setTarget(2)
        XCTAssertFalse(read("streak goal missed", view(days: 3), in: english).contains { $0.contains("in a row") })
    }

    func testWeekendOffKeepsTheStreakInThePopoverWhenAsked() {
        let sessions = [1.0, -2].map {
            SessionRecord(phase: .focus, duration: 1500, endedAt: date - $0 * 24 * 3600, timeZoneIdentifier: "UTC")
        }
        tracker.replaceData(with: TrackerData(sessions: sessions), keepsFocusTask: false)
        pass(2 * 24 * 3600)
        XCTAssertFalse(read("streak weekend", popover(), in: english).contains { $0.contains("in a row") })
        preferences.setKeepsStreakOverWeekends(true)
        assertReads(read("streak weekend kept", popover(), in: english), ["Focused 2 days in a row"])
    }

    private func chartWithTwoWeeks() -> some View {
        let sessions = [0, 10].map {
            SessionRecord(phase: .focus, duration: 1500, endedAt: date - Double($0) * 24 * 3600)
        }
        return WeekChart(sessions: sessions, now: date)
            .frame(width: 268)
            .environment(\.locale, english.locale)
    }

    func testPressingADayInTheChartOpensItsSessions() throws {
        for daysAgo in [2.0, 1, 0] {
            tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - daysAgo * 24 * 3600))
        }
        let closed = read("chart before press", popover(), in: english)
        XCTAssertFalse(closed.contains { $0.contains("Earlier day") })
        let opened = read("chart pressed", popover(), in: english, after: [.press("Friday, May 8")])
        assertReads(opened, ["Fri, May 8, 2026, 1 session, 25 min", "Earlier day", "Later day", "Delete Focus, May 8, 2026"])
        XCTAssertFalse(opened.contains { $0.contains("Delete Focus, May 9") })
        let turned = read("chart pressed and turned", popover(), in: english, after: [
            .press("Friday, May 8"), .press("Later day")
        ])
        assertReads(turned, ["Sat, May 9, 2026, 1 session, 25 min"])
    }

    func testChartMarksTheDaysThatReachedTheGoal() throws {
        let sessions = [3, 3, 1, 0, 0].map {
            SessionRecord(phase: .focus, duration: 1500, endedAt: date - Double($0) * 24 * 3600)
        }
        goal.setTarget(2)
        let view = DailyStatisticsView(sessions: sessions, goal: goal, now: date).frame(width: 268)
        let days = read("goal days en", view, in: english)
        assertReads(days, [
            "Goal reached on 2 of 7 days", "Wednesday, May 6, 2 sessions, 50 min, Goal reached",
            "Friday, May 8, 1 session, 25 min", "Saturday, May 9, 2 sessions, 50 min, Goal reached"
        ])
        XCTAssertFalse(days.contains { $0.contains("May 8") && $0.contains("Goal") })
        assertReads(read("goal days ko", view, in: try korean()), ["7일 중 2일 목표 달성", "집중 2회, 50분, 목표 달성"])
        assertShows(try ScreenReader.read("goal days", view), ["Goal reached on 2 of 7 days"])
        goal.setTarget(0)
        XCTAssertFalse(read("goal days off", view, in: english).contains { $0.contains("Goal reached") })
    }

    func testChartTurnsToEarlierWeeksWithVoiceOver() throws {
        let chart = chartWithTwoWeeks()
        let latest = AccessibilityReader.read("week latest", chart)
        assertReads(latest, ["Previous 7 days", "Next 7 days", "Last 7 days, 1 session, 25 min", "Same as the 7 days before", "Saturday, May 9, 1 session"])
        let earlier = AccessibilityReader.read("week earlier", chart, after: [.press("Previous 7 days")])
        assertReads(earlier, ["Apr 26", "May 2, 2026", "1 session, 25 min", "Wednesday, Apr 29, 1 session"])
        XCTAssertFalse(earlier.contains { $0.contains("May 9") || $0.contains("days before") })
        let oldest = AccessibilityReader.read("week oldest", chart, after: [
            .press("Previous 7 days"), .press("Previous 7 days")
        ])
        XCTAssertEqual(oldest, earlier)
        let back = AccessibilityReader.read("week back", chart, after: [
            .press("Previous 7 days"), .press("Next 7 days")
        ])
        XCTAssertEqual(back, latest)
        let korean = WeekChart(sessions: [], now: date).environment(\.strings, try korean().strings)
        assertReads(AccessibilityReader.read("week ko", korean), ["이전 7일", "다음 7일", "최근 7일", "집중 0회, 0분"])
    }

    func testTwelveWeeksShowTheDaysWithFocusAndOpenThem() throws {
        let sessions = [100, 30, 0].map {
            SessionRecord(phase: .focus, duration: 1500, endedAt: date - Double($0) * 24 * 3600)
        }
        var opened: [Date] = []
        let view = DailyStatisticsView(sessions: sessions, goal: goal, now: date) { opened.append($0) }
            .frame(width: 268)
        let weeks = read("12 weeks en", view, in: english, after: [.press("Show 12 weeks")])
        assertReads(weeks, [
            "Last 12 weeks, 2 sessions, 50 min", "Thursday, Apr 9, 1 session, 25 min",
            "Saturday, May 9, 1 session, 25 min", "Show 7 days"
        ])
        XCTAssertFalse(weeks.contains { $0.contains("0 sessions") || $0.contains("Jan 29") || $0.contains("Last 7 days") })
        _ = read("12 weeks pressed", view, in: english, after: [.press("Show 12 weeks"), .press("Thursday, Apr 9")])
        XCTAssertEqual(opened, [Calendar.autoupdatingCurrent.startOfDay(for: date - 30 * 24 * 3600)])
        let back = read("7 days again", view, in: english, after: [.press("Show 12 weeks"), .press("Show 7 days")])
        assertReads(back, ["Last 7 days, 1 session, 25 min", "Show 12 weeks"])
        assertReads(read("12 weeks ko", FocusCalendarView(sessions: sessions, now: date).frame(width: 268), in: try korean()), [
            "최근 12주, 집중 2회, 50분", "4월 9일 목요일, 집중 1회, 25분"
        ])
        assertShows(
            try ScreenReader.read("12 weeks", FocusCalendarView(sessions: sessions, now: date).frame(width: 268)),
            ["Last 12 weeks", "2 sessions, 50 min"]
        )
    }

    func testTwelveWeeksSayWhenFocusIsMostCommon() throws {
        let sessions = [3, 2, 1].map {
            SessionRecord(phase: .focus, duration: 780, endedAt: date - Double($0) * 24 * 3600, timeZoneIdentifier: "UTC")
        }
        let view = FocusCalendarView(sessions: sessions, now: date).frame(width: 268)
        assertReads(read("hours en", view, in: english), ["Most focus between 6", "and 8", "Longest streak: 3 days"])
        assertReads(read("hours ko", view, in: try korean()), ["오전 6시~오전 8시에 가장 많이 집중했어요", "가장 길게 이어 간 기록: 3일"])
        assertShows(try ScreenReader.read("hours", view), ["Most focus between", "Longest streak: 3 days"])
        let bars = read("hours chart", view, in: english).filter { $0.hasSuffix("AM, 39 min") || $0.hasSuffix("PM, 39 min") }
        XCTAssertEqual(bars.count, 1)
        XCTAssertTrue(bars.allSatisfy { $0.contains("6") })
        let few = FocusCalendarView(sessions: Array(sessions.dropFirst()), now: date).frame(width: 268)
        XCTAssertFalse(read("hours few", few, in: english).contains { $0.contains("Most focus") })
    }

    func testTheTwelveWeeksTurnBackToOlderOnes() throws {
        let sessions = [100.0, 99, 98, 1].map {
            SessionRecord(phase: .focus, duration: 1500, endedAt: date - $0 * 24 * 3600, timeZoneIdentifier: "UTC")
        }
        var opened: [Date] = []
        let view = FocusCalendarView(sessions: sessions, now: date, onOpen: { opened.append($0) }).frame(width: 268)
        assertReads(read("12 weeks first page", view, in: english), ["Last 12 weeks, 1 session, 25 min", "Longest streak: 3 days"])
        let earlier = AccessibilityReader.Step.press("Previous 12 weeks")
        let older = read("older 12 weeks", view, in: english, after: [earlier, .press("Friday, Jan 30")])
        assertReads(older, ["3 sessions, 1 h 15 min", "Most focus between"])
        XCTAssertFalse(older.contains { $0.contains("Last 12 weeks") || $0.contains("Longest streak") })
        XCTAssertEqual(opened, [Calendar.autoupdatingCurrent.startOfDay(for: date - 99 * 24 * 3600)])
        let back = read("newer 12 weeks", view, in: english, after: [earlier, .press("Next 12 weeks")])
        assertReads(back, ["Last 12 weeks"])
        assertReads(read("12 weeks buttons ko", view, in: try korean()), ["이전 12주"])
    }

    func testTwelveWeeksOpenTheBestDay() throws {
        let sessions = [100.0, 3, 1].map {
            SessionRecord(phase: .focus, duration: $0 * 60, endedAt: date - $0 * 24 * 3600)
        }
        var opened: [Date] = []
        let view = FocusCalendarView(sessions: sessions, now: date, onOpen: { opened.append($0) }).frame(width: 268)
        _ = read("best day en", view, in: english, after: [.press("Best day: Jan 29, 1 h 40 min")])
        XCTAssertEqual(opened, [Calendar.autoupdatingCurrent.startOfDay(for: date - 100 * 24 * 3600)])
        assertReads(read("best day ko", view, in: try korean()), ["가장 많이 집중한 날: 1월 29일, 1시간 40분"])
        let few = FocusCalendarView(sessions: Array(sessions.dropFirst()), now: date).frame(width: 268)
        XCTAssertFalse(read("best day few", few, in: english).contains { $0.contains("Best day") })
    }

    func testTwelveWeeksSayWhichWeekdayHasTheMostFocus() throws {
        let sessions = [17.0, 16, 10, 3].map {
            SessionRecord(phase: .focus, duration: 3000, endedAt: date - $0 * 24 * 3600)
        }
        let view = FocusCalendarView(sessions: sessions, now: date).frame(width: 268)
        assertReads(read("weekday en", view, in: english), ["Most focus on Wednesday, 50 min on average"])
        assertReads(read("weekday ko", view, in: try korean()), ["수요일에 가장 많이 집중했어요(평균 50분)"])
        let few = FocusCalendarView(sessions: Array(sessions.dropFirst(2)), now: date).frame(width: 268)
        XCTAssertFalse(read("weekday few", few, in: english).contains { $0.contains("on average") })
    }

    func testChartSaysHowTheWeekDiffersFromTheOneBefore() throws {
        func chart(minutes: Double) -> some View {
            WeekChart(sessions: [
                SessionRecord(phase: .focus, duration: 1500, endedAt: date - 10 * 24 * 3600),
                SessionRecord(phase: .focus, duration: minutes * 60, endedAt: date)
            ], now: date).frame(width: 268)
        }
        assertReads(read("week more en", chart(minutes: 100), in: english), ["1 h 15 min more than the 7 days before"])
        assertReads(read("week more ko", chart(minutes: 100), in: try korean()), ["그 전 7일보다 1시간 15분 더 집중했어요"])
        assertReads(read("week less en", chart(minutes: 5), in: english), ["20 min less than the 7 days before"])
        assertReads(read("week less ko", chart(minutes: 5), in: try korean()), ["그 전 7일보다 20분 덜 집중했어요"])
        assertShows(try ScreenReader.read("week more", chart(minutes: 100)), ["1 h 15 min more than the 7 days before"])
    }

    func testSmallTimerStartsPausesAndHides() throws {
        preferences.setShowsFloatingTimer(true)
        let view = FloatingTimerView(controller: controller, tracker: tracker, preferences: preferences)
        assertReads(read("small timer ko", view, in: try korean()), ["집중, 25분", "시작", "작은 타이머 숨기기"])
        assertShows(try ScreenReader.read("small timer", view), ["25:00"])
        assertReads(read("small timer en", view, in: english, after: [.press("Start")]), [
            "Focus, 25 minutes", "Pause", "Hide the small timer"
        ])
        XCTAssertTrue(controller.timer.isRunning)
        _ = read("small timer hidden", view, in: english, after: [.press("Hide the small timer")])
        XCTAssertFalse(preferences.showsFloatingTimer)
        XCTAssertTrue(controller.timer.isRunning)
    }

    func testSmallTimerIsMadeLargerFromItsMenu() throws {
        tracker.addTask(titled: "Write report")
        let view = FloatingTimerView(controller: controller, tracker: tracker, preferences: preferences)
        XCTAssertEqual(NSHostingView(rootView: view).fittingSize, FloatingTimerView.size(isLarge: false))
        XCTAssertTrue(AccessibilityReader.perform("Make it larger", on: "Focus", in: view))
        XCTAssertTrue(preferences.showsLargeFloatingTimer)
        XCTAssertEqual(NSHostingView(rootView: view).fittingSize, FloatingTimerView.size(isLarge: true))
        assertShows(try ScreenReader.read("large small timer", view), ["25:00", "Write report"])
        XCTAssertTrue(AccessibilityReader.perform("Back to the usual size", on: "Focus", in: view))
        XCTAssertFalse(preferences.showsLargeFloatingTimer)
    }

    func testSmallTimerMenuChangesTheTimerAndTheTask() throws {
        preferences.setShowsFloatingTimer(true)
        let view = FloatingTimerView(controller: controller, tracker: tracker, preferences: preferences)
        XCTAssertEqual(
            Set(AccessibilityReader.actions(on: "Focus", in: view).map(\.name)),
            ["Skip to the next phase", "Make it larger", "Hide the small timer"]
        )
        tracker.addTask(titled: "Write report")
        controller.toggle()
        XCTAssertTrue(AccessibilityReader.perform("Extend by 5 minutes", on: "Focus", in: view))
        XCTAssertEqual(controller.remainingText, "30:00")
        XCTAssertTrue(AccessibilityReader.perform("Finish Write report", on: "Focus", in: view))
        XCTAssertEqual(tracker.data.tasks.map(\.isDone), [true])
        XCTAssertTrue(AccessibilityReader.perform("Skip to the next phase", on: "Focus", in: view))
        XCTAssertTrue(controller.timer.phase.isBreak)
        XCTAssertTrue(AccessibilityReader.perform("Hide the small timer", on: "Short Break", in: view))
        XCTAssertFalse(preferences.showsFloatingTimer)
    }

    func testTimeAwayIsOfferedAndTakenOut() throws {
        var idle: TimeInterval = 0
        let model = AppModel(
            controller: controller,
            tracker: tracker,
            saveTimer: { _ in },
            postAlert: { _ in },
            setKeepAwake: { _ in },
            idleTime: { idle }
        )
        controller.toggle()
        date += 600
        idle = 600
        model.tick()
        XCTAssertFalse(read("still away", popover(), in: english).contains { $0.contains("Away for") })
        date += 1
        idle = 0
        model.tick()
        assertReads(read("away ko", popover(), in: try korean()), ["10분 자리를 비웠어요", "빼기", "그대로 두기"])
        assertShows(try ScreenReader.read("away", popover()), ["Away for 10 min", "Take it out", "Keep it"])
        let after = read("away en", popover(), in: english, after: [.press("Take it out")])
        XCTAssertFalse(after.contains { $0.contains("Away for") })
        XCTAssertEqual(controller.timer.remaining(at: date), 1499)
    }

    func testAFocusCanBeSplitBetweenTwoTasks() throws {
        let model = AppModel(
            controller: controller,
            tracker: tracker,
            saveTimer: { _ in },
            postAlert: { _ in },
            setKeepAwake: { _ in }
        )
        let first = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        let second = try XCTUnwrap(tracker.addTask(titled: "Read book"))
        controller.toggle()
        date += 600
        model.tick()
        XCTAssertFalse(read("split none", popover(), in: english).contains { $0.contains("of this focus") })
        tracker.selectTask(second.id)
        assertReads(read("split ko", popover(), in: try korean()), ["Write report에 10분 집중하다 바꿨어요", "그 작업에 남기기", "모두 옮기기"])
        assertShows(try ScreenReader.read("split", popover()), ["Write report had 10 min of this focus", "Leave it there", "Move it all"])
        let after = read("split en", popover(), in: english, after: [.press("Leave it there")])
        XCTAssertFalse(after.contains { $0.contains("of this focus") })
        XCTAssertEqual(tracker.data.sessions.map(\.taskID), [first.id])
        XCTAssertEqual(tracker.data.sessions.map(\.duration), [600])
        XCTAssertEqual(controller.timer.remaining(at: date), 900)
    }

    func testBreakScreenShowsTheTimeAndHidesOrSkips() throws {
        var pressed: [String] = []
        let view = BreakScreenView(
            controller: controller,
            hide: { pressed.append("hide") },
            skip: { pressed.append("skip") }
        )
        .frame(width: 900, height: 600)
        controller.skip()
        controller.toggle()
        pass(61)
        assertReads(read("break screen en", view, in: english), [
            "Short Break", "Time left, 3 minutes, 59 seconds", "Look into the distance and stretch", "Hide this screen", "Skip the break"
        ])
        assertReads(read("break screen ko", view, in: try korean()), [
            "짧은 휴식", "남은 시간, 3분 59초", "먼 곳을 보고 몸을 펴 보세요", "이 화면 숨기기", "휴식 넘기기"
        ])
        assertShows(try ScreenReader.read("break screen", view), ["Short Break", "3:59", "Look into the distance", "Hide this screen", "Skip the break"])
        _ = read("break screen pressed", view, in: english, after: [.press("Hide this screen"), .press("Skip the break")])
        XCTAssertEqual(pressed, ["hide", "skip"])
        XCTAssertTrue(AccessibilityReader.press(53, 0x1B, [], in: view))
        XCTAssertEqual(pressed, ["hide", "skip", "hide"])
    }

    func testBreakScreenShowsWhatComesNext() throws {
        let view = BreakScreenView(
            controller: controller,
            summary: { [tracker, goal, date] in BreakSummary(tracker: tracker, goal: goal, now: date, in: $0) },
            finishStep: tracker.finishNextStep,
            hide: {},
            skip: {}
        )
        .frame(width: 900, height: 600)
        controller.skip()
        controller.toggle()
        XCTAssertFalse(read("break screen alone", view, in: english).contains { $0.contains("Up next") || $0.contains("Today") })
        let id = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        tracker.setNote("- [x] Outline\n- First draft", for: id)
        tracker.record(PomodoroTimer.Completion(phase: .focus, duration: 1500, endedAt: date - 60))
        goal.setTarget(4)
        assertReads(read("break screen next en", view, in: english), ["Up next: Write report", "First draft", "Today: 1 of 4 sessions"])
        assertReads(read("break screen next ko", view, in: try korean()), ["다음 할 일: Write report", "First draft", "오늘 4회 중 1회"])
        assertShows(try ScreenReader.read("break screen next", view), ["Up next: Write report", "First draft", "Today: 1 of 4 sessions"])
        tracker.setNote("- [x] Outline\n- First draft\n- Send it", for: id)
        let ticked = read("break screen step ticked", view, in: english, after: [.press("Mark First draft as done")])
        assertReads(ticked, ["Up next: Write report", "Mark Send it as done"])
        XCTAssertFalse(ticked.contains { $0.contains("First draft") })
        XCTAssertEqual(tracker.activeTask?.note, "- [x] Outline\n- [x] First draft\n- Send it")
    }

    func testBreakScreenAsksWhatTheFocusWasSpentOn() throws {
        controller.onCompletion = tracker.record
        let view = BreakScreenView(controller: controller, tracker: tracker, hide: {}, skip: {}).frame(width: 900, height: 600)
        controller.skip()
        XCTAssertFalse(read("break screen without focus", view, in: english).contains { $0.contains("TextField") })
        controller.skip()
        controller.toggle()
        pass(1500)
        controller.toggle()
        assertReads(read("break screen note en", view, in: english), ["TextField: Note", "Roll your shoulders and turn your neck", "Hide this screen"])
        assertReads(read("break screen note ko", view, in: try korean()), ["TextField: 메모", "이 화면 숨기기"])
        assertShows(try ScreenReader.read("break screen note", view), ["What did you just do?", "Hide this screen", "Skip the break"])
        let focus = try XCTUnwrap(tracker.focusWithoutNote(endedAt: date))
        var entry = SessionEntry(of: focus.session)
        entry.note = "First draft"
        XCTAssertTrue(tracker.updateSession(focus, to: entry, at: date))
        XCTAssertFalse(read("break screen note given", view, in: english).contains { $0.contains("TextField") })
    }

    func testBreakCanBePostponedRightAfterFocus() throws {
        controller.onCompletion = tracker.record
        controller.toggle()
        pass(1500)
        var pressed = 0
        let screen = BreakScreenView(controller: controller, hide: {}, skip: {}, postpone: { pressed += 1 })
            .frame(width: 900, height: 600)
        assertShows(try ScreenReader.read("break screen postpone", screen), ["5 more minutes of focus", "Skip the break"])
        _ = read("break screen postponed", screen, in: english, after: [.press("5 more minutes of focus")])
        XCTAssertEqual(pressed, 1)
        assertReads(read("postpone ko", popover(), in: try korean()), ["5분만 더 집중하기"])
        let after = read("postpone en", popover(), in: english, after: [.press("5 more minutes of focus")])
        assertReads(after, ["Break at"])
        XCTAssertFalse(after.contains { $0.contains("more minutes of focus") })
        XCTAssertEqual(controller.postponedUntil, date + 300)
        assertReads(read("postponed ko", popover(), in: try korean()), ["에 쉬어요"])
    }

    func testSmallTimerNamesTheTaskOnlyDuringFocus() throws {
        let view = FloatingTimerView(controller: controller, tracker: tracker, preferences: preferences)
        let size = NSHostingView(rootView: view).fittingSize
        tracker.addTask(titled: "Write report")
        XCTAssertEqual(NSHostingView(rootView: view).fittingSize, size)
        assertReads(read("small timer task en", view, in: english), ["Focus, 25 minutes, Write report"])
        assertReads(read("small timer task ko", view, in: try korean()), ["집중, 25분, Write report"])
        assertShows(try ScreenReader.read("small timer task", view), ["25:00", "Write report"])
        controller.skip()
        XCTAssertFalse(read("small timer break", view, in: english).contains { $0.contains("Write report") })
    }

    func testFinishedTaskCanBeBroughtBackInTheList() throws {
        let first = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        tracker.addTask(titled: "Read mail")
        let list = TaskListView(tracker: tracker).frame(width: 268)
        let finished = read("task finished", list, in: english, after: [.press("Mark Write report as done")])
        assertReads(finished, ["Finished Write report", "Undo", "Dismiss", "Completed tasks: 1"])
        assertReads(read("task finished ko", list, in: try korean()), ["Write report 작업을 끝냈어요", "되돌리기"])
        assertShows(try ScreenReader.read("task finished", list), ["Finished Write report", "Undo"])
        let undone = read("task brought back", list, in: english, after: [.press("Undo")])
        XCTAssertFalse(undone.contains { $0.contains("Undo") || $0.contains("Completed tasks") })
        XCTAssertEqual(tracker.data.activeTaskID, first)
        XCTAssertNil(tracker.activeTask?.doneAt)
    }

    func testThePickedTaskIsFinishedWithTheKeyboard() throws {
        let first = try XCTUnwrap(tracker.addTask(titled: "Write report")).id
        let second = try XCTUnwrap(tracker.addTask(titled: "Read mail")).id
        let list = TaskListView(tracker: tracker).frame(width: 268)
        let finish = AccessibilityReader.Step.key(2, 0x64, .command)
        _ = AccessibilityReader.read("task finished by key", list, after: [finish])
        XCTAssertEqual(tracker.doneTasks.map(\.id), [first])
        XCTAssertEqual(tracker.data.activeTaskID, second)
        _ = AccessibilityReader.read("tasks finished by key", list, after: [finish, finish])
        XCTAssertEqual(tracker.doneTasks.count, 2)
        XCTAssertNil(tracker.data.activeTaskID)
    }

    func testChartTurnsWithTheKeyboard() {
        let chart = chartWithTwoWeeks()
        let back = AccessibilityReader.Step.key(33, 0x5B, .command)
        let forward = AccessibilityReader.Step.key(30, 0x5D, .command)
        assertReads(AccessibilityReader.read("week key back", chart, after: [back]), ["May 2, 2026"])
        assertReads(AccessibilityReader.read("week key back and forward", chart, after: [back, forward]), ["Last 7 days"])
        assertReads(AccessibilityReader.read("week key at the end", chart, after: [forward]), ["Last 7 days"])
    }

    func testEstimateIsReadAndAdjusted() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        let row = { (task: TaskItem, draft: String?) in
            TaskRow(task: task, isActive: true, tracker: self.tracker, draft: draft).frame(width: 268)
        }
        assertReads(read("editing en", row(task, "Write report"), in: english), [
            "Estimated focus sessions, not set", "Finish editing"
        ])
        assertReads(read("editing ko", row(task, "Write report"), in: try korean()), [
            "예상 집중 횟수, 정하지 않음", "고치기 끝내기"
        ])
        XCTAssertTrue(AccessibilityReader.increment("Estimated focus sessions", in: row(task, "Write report")))
        let estimated = try XCTUnwrap(tracker.activeTask)
        XCTAssertEqual(estimated.estimatedFocuses, 1)
        assertReads(read("estimate en", row(estimated, nil), in: english), ["Write report, 0 of 1 focus sessions done"])
        assertReads(read("estimate ko", row(estimated, nil), in: try korean()), ["Write report, 집중 1회 중 0회 완료"])
    }

    func testFoldedDoneTasksAreCountedAndReadWhenOpened() throws {
        let task = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        tracker.toggleDone(task.id)
        tracker.forgetFinish()
        let folded = TaskListView(tracker: tracker).frame(width: 268)
        let opened = TaskListView(tracker: tracker, showsDone: true).frame(width: 268)
        let foldedLines = read("done folded en", folded, in: english)
        assertReads(foldedLines, ["Completed tasks: 1"])
        XCTAssertFalse(foldedLines.contains { $0.contains("Write report") })
        assertReads(read("done folded ko", folded, in: try korean()), ["완료한 작업 1개"])
        assertReads(read("done opened en", opened, in: english), ["Completed tasks: 1", "Mark Write report as not done"])
        assertReads(read("done opened ko", opened, in: try korean()), ["완료한 작업 1개", "Write report 완료 표시 해제"])
    }

    func testALongListIsSearchedByName() throws {
        for number in 1...8 { tracker.addTask(titled: "Task \(number)") }
        let list = TaskListView(tracker: tracker).frame(width: 268)
        XCTAssertFalse(read("find short list", list, in: english).contains { $0.contains("Find a task") })
        let report = try XCTUnwrap(tracker.addTask(titled: "Write report"))
        tracker.toggleDone(report.id)
        XCTAssertFalse(read("find folded list", list, in: english).contains { $0.contains("Find a task") })
        let long = TaskListView(tracker: tracker, showsDone: true).frame(width: 268)
        XCTAssertTrue(try ScreenReader.read("find long list", long).contains("Find a task"))
        let found = TaskListView(tracker: tracker, query: "REPORT wri")
            .frame(width: 268, height: 400, alignment: .top)
        let lines = read("find found en", found, in: english)
        assertReads(lines, ["Mark Write report as not done", "Show all tasks"])
        XCTAssertFalse(lines.contains { $0.contains("Task 1") || $0.contains("Completed tasks") })
        assertReads(read("find found ko", found, in: try korean()), ["모든 작업 보기"])
        let cleared = read("find cleared", found, in: english, after: [.press("Show all tasks")])
        assertReads(cleared, ["Mark Task 1 as done", "Completed tasks: 1"])
        let missing = TaskListView(tracker: tracker, query: "Budget").frame(width: 268)
        assertReads(read("find missing en", missing, in: english), ["No matching tasks"])
        assertReads(read("find missing ko", missing, in: try korean()), ["찾는 작업이 없어요"])
    }

    func testTasksMoveWithVoiceOverActions() throws {
        for title in ["First", "Second", "Third"] { tracker.addTask(titled: title) }
        let list = TaskListView(tracker: tracker).frame(width: 268)
        let koreanList = list.environment(\.strings, try korean().strings)
        XCTAssertEqual(AccessibilityReader.actions(on: "First", in: list).map(\.name), ["Move down"])
        XCTAssertEqual(Set(AccessibilityReader.actions(on: "Second", in: list).map(\.name)), ["Move up", "Move down"])
        XCTAssertEqual(Set(AccessibilityReader.actions(on: "Third", in: koreanList).map(\.name)), ["맨 위로 옮기기", "위로 옮기기"])
        XCTAssertTrue(AccessibilityReader.perform("Move up", on: "Third", in: list))
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["First", "Third", "Second"])
    }

    func testPickedTaskMovesWithTheKeyboard() {
        for title in ["First", "Second", "Third"] { tracker.addTask(titled: title) }
        let list = TaskListView(tracker: tracker).frame(width: 268)
        let modifiers: NSEvent.ModifierFlags = [.command, .option, .numericPad, .function]
        XCTAssertTrue(AccessibilityReader.press(125, NSDownArrowFunctionKey, modifiers, in: list))
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["Second", "First", "Third"])
        XCTAssertTrue(AccessibilityReader.press(126, NSUpArrowFunctionKey, modifiers, in: list))
        XCTAssertEqual(tracker.data.tasks.map(\.title), ["First", "Second", "Third"])
        XCTAssertEqual(tracker.activeTask?.title, "First")
    }

    func testNumberKeysPickTheVisibleTasks() throws {
        for title in ["First", "Second", "Third"] { tracker.addTask(titled: title) }
        tracker.toggleDone(tracker.data.tasks[0].id)
        let list = TaskListView(tracker: tracker).frame(width: 268)
        XCTAssertEqual(tracker.activeTask?.title, "Second")
        XCTAssertTrue(AccessibilityReader.press(19, 50, .command, in: list))
        XCTAssertEqual(tracker.activeTask?.title, "Third")
        for (key, character) in [(19, 50), (20, 51)] {
            _ = AccessibilityReader.press(key, character, .command, in: list)
            XCTAssertEqual(tracker.activeTask?.title, "Third")
        }
        XCTAssertTrue(AccessibilityReader.press(18, 49, .command, in: list))
        XCTAssertEqual(tracker.activeTask?.title, "Second")
        let found = TaskListView(tracker: tracker, query: "thi").frame(width: 268)
        XCTAssertTrue(AccessibilityReader.press(18, 49, .command, in: found))
        XCTAssertEqual(tracker.activeTask?.title, "Third")
        XCTAssertFalse(read("number keys", list, in: english).contains { $0.contains("Button: 1") })
    }
}
