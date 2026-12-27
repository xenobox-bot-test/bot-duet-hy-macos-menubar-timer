import XCTest
@testable import PomodoroCore

@MainActor
final class InterruptionTests: XCTestCase {
    private var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var saved: PomodoroTimer?
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "InterruptionTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func launch() -> AppModel {
        AppModel(
            controller: TimerController(
                savedTimer: saved,
                timeSource: TimeSource(
                    date: { [unowned self] in self.date },
                    uptime: { [unowned self] in self.date.timeIntervalSinceReferenceDate }
                )
            ),
            tracker: Tracker(store: TrackerStore(fileURL: folder.appending(path: "tracker.json"))),
            saveTimer: { [unowned self] in self.saved = $0 },
            postAlert: { _ in },
            setKeepAwake: { _ in }
        )
    }

    private func pass(_ seconds: TimeInterval, _ model: AppModel) {
        date += seconds
        model.controller.refresh()
    }

    func testTheCountIsSavedWithItsFocusAndStartsOver() {
        let model = launch()
        model.controller.toggle()
        for _ in 1...3 { model.tracker.countInterruption() }
        model.tracker.takeBackInterruption()
        pass(1500, model)
        model.controller.toggle()
        pass(300, model)
        model.controller.toggle()
        pass(1500, model)
        XCTAssertEqual(launch().tracker.data.sessions.map(\.interruptions), [2, nil, nil])
        XCTAssertNil(model.tracker.data.interruptions)
    }

    func testTheCountSurvivesARelaunchDuringFocus() {
        let model = launch()
        model.controller.toggle()
        model.tracker.countInterruption()
        let relaunched = launch()
        relaunched.tracker.countInterruption()
        pass(1500, relaunched)
        XCTAssertEqual(relaunched.tracker.data.sessions.map(\.interruptions), [2])
    }

    func testAStoppedFocusKeepsItsCountUntilANewOneStarts() {
        let model = launch()
        model.controller.toggle()
        model.tracker.countInterruption()
        pass(600, model)
        model.controller.resetPhase()
        XCTAssertTrue(model.controller.resumeStoppedFocus())
        model.tracker.countInterruption()
        pass(60, model)
        model.controller.resetPhase()
        model.tracker.logUnfinishedFocus(at: date)
        XCTAssertEqual(model.tracker.data.sessions.map(\.interruptions), [2])
        model.controller.toggle()
        XCTAssertNil(model.tracker.data.interruptions)
    }

    func testEditingASessionKeepsItsCount() throws {
        let model = launch()
        model.controller.toggle()
        model.tracker.countInterruption()
        pass(1500, model)
        let session = try XCTUnwrap(model.tracker.data.sessions.first)
        var entry = SessionEntry(of: session)
        entry.note = "Phone call"
        XCTAssertTrue(model.tracker.updateSession(SavedSession(session: session, index: 0), to: entry, at: date))
        XCTAssertEqual(model.tracker.data.sessions.first?.note, "Phone call")
        XCTAssertEqual(model.tracker.data.sessions.first?.interruptions, 1)
    }

    func testTheCountStaysBetweenNoneAndTheMost() {
        let tracker = launch().tracker
        tracker.takeBackInterruption()
        XCTAssertNil(tracker.data.interruptions)
        for _ in 0...Tracker.mostInterruptions { tracker.countInterruption() }
        XCTAssertEqual(tracker.data.interruptions, Tracker.mostInterruptions)
    }

    func testRecordsFromBeforeCountingStillOpen() throws {
        let old = #"{"tasks":[],"sessions":[{"phase":"focus","duration":1500,"endedAt":800000000}]}"#
        let data = try JSONDecoder().decode(TrackerData.self, from: Data(old.utf8))
        XCTAssertEqual(data.sessions.count, 1)
        XCTAssertNil(data.sessions[0].interruptions)
    }
}
