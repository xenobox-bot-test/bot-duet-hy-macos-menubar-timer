@testable import PomodoroCore
import XCTest

final class TypedDateTests: XCTestCase {
    private let today = DueDay(year: 2026, month: 12, day: 30)

    private func due(_ name: String, from day: DueDay? = nil) -> DueDay? {
        TypedTask("Pay rent \(name)", today: day ?? today)?.dueDay
    }

    func testAMonthAndADayFindTheNextSuchDate() {
        for name in ["@1/15", "@01/15", "@1월15일", "@1월15"] {
            XCTAssertEqual(due(name), DueDay(year: 2027, month: 1, day: 15), name)
        }
        XCTAssertEqual(due("@12/31"), DueDay(year: 2026, month: 12, day: 31))
        XCTAssertEqual(due("@12/30"), today)
        XCTAssertEqual(due("@12/29"), DueDay(year: 2027, month: 12, day: 29))
        XCTAssertEqual(TypedTask("Pay rent /2 @1/15", today: today)?.title, "Pay rent")
        XCTAssertEqual(TypedTask("Pay rent @1/15 /2", today: today)?.estimate, 2)
    }

    func testADayAloneFindsTheNextMonthThatHasIt() {
        XCTAssertEqual(due("@31일"), DueDay(year: 2026, month: 12, day: 31))
        XCTAssertEqual(due("@5일"), DueDay(year: 2027, month: 1, day: 5))
        XCTAssertEqual(due("@30일", from: DueDay(year: 2027, month: 1, day: 31)), DueDay(year: 2027, month: 3, day: 30))
        XCTAssertEqual(due("@31일", from: DueDay(year: 2026, month: 4, day: 2)), DueDay(year: 2026, month: 5, day: 31))
    }

    func testDatesThatDoNotExistStayInTheTitle() {
        for name in ["@13/1", "@2/30", "@0/5", "@4/31", "@2/29", "@0일", "@32일", "@1/2/3", "@15"] {
            XCTAssertNil(due(name), name)
            XCTAssertEqual(TypedTask("Pay rent \(name)", today: today)?.title, "Pay rent \(name)")
        }
        XCTAssertEqual(due("@2/29", from: DueDay(year: 2027, month: 12, day: 30)), DueDay(year: 2028, month: 2, day: 29))
    }
}
