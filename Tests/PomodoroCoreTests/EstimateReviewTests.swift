import XCTest
@testable import PomodoroCore

final class EstimateReviewTests: XCTestCase {
    private func task(
        _ estimate: Int?,
        took completed: Int,
        isDone: Bool = true,
        repetition: TaskRepetition? = nil
    ) -> TaskItem {
        TaskItem(
            title: "Write report",
            isDone: isDone,
            completedFocuses: completed,
            estimatedFocuses: estimate,
            repetition: repetition
        )
    }

    private func text(_ tasks: [TaskItem]) -> String? { EstimateReview(tasks: tasks)?.text() }

    func testComparesThePlanWithWhatFinishedTasksTook() {
        XCTAssertEqual(text([task(2, took: 3), task(3, took: 5), task(3, took: 3)]), "Planned 8 sessions, took 11, 38% more")
        XCTAssertEqual(text([task(4, took: 2), task(4, took: 3), task(2, took: 2)]), "Planned 10 sessions, took 7, 30% fewer")
        XCTAssertEqual(text([task(2, took: 3), task(3, took: 2), task(1, took: 1)]), "Planned 6 sessions, took 6")
    }

    func testWaitsForThreeFinishedTasks() {
        XCTAssertNil(text([]))
        XCTAssertNil(text([task(2, took: 3), task(3, took: 5)]))
    }

    func testCountsOnlyFinishedTasksWithAPlanAndFocus() {
        let counted = [task(2, took: 2), task(2, took: 2)]
        for other in [
            task(nil, took: 4), task(0, took: 4), task(4, took: 0),
            task(4, took: 9, isDone: false), task(4, took: 9, repetition: .everyDay)
        ] {
            XCTAssertNil(text(counted + [other]))
            XCTAssertEqual(text(counted + [other, task(1, took: 1)]), "Planned 5 sessions, took 5")
        }
    }
}
