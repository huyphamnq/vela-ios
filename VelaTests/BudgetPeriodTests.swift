import XCTest
@testable import Vela

final class BudgetPeriodTests: XCTestCase {
    private var calendar: Calendar!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        calendar = cal
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour
        return calendar.date(from: comps)!
    }

    func testCalendarMonthPeriod() {
        let period = BudgetPeriod.current(for: date(2026, 12, 15), startDay: 1, calendar: calendar)
        XCTAssertEqual(period.start, calendar.startOfDay(for: date(2026, 12, 1)))
        XCTAssertEqual(period.endExclusive, calendar.startOfDay(for: date(2027, 1, 1)))
        XCTAssertEqual(period.totalDays, 31)
        XCTAssertEqual(period.remainingDays(from: date(2026, 12, 15), calendar: calendar), 17)
    }

    func testCustomPaydayWindow() {
        let mid = BudgetPeriod.current(for: date(2026, 12, 15), startDay: 25, calendar: calendar)
        XCTAssertEqual(mid.start, calendar.startOfDay(for: date(2026, 11, 25)))
        XCTAssertEqual(mid.endExclusive, calendar.startOfDay(for: date(2026, 12, 25)))
        XCTAssertEqual(mid.totalDays, 30)
        XCTAssertEqual(mid.remainingDays(from: date(2026, 12, 15), calendar: calendar), 10)

        let onPayday = BudgetPeriod.current(for: date(2026, 12, 25), startDay: 25, calendar: calendar)
        XCTAssertEqual(onPayday.start, calendar.startOfDay(for: date(2026, 12, 25)))
        XCTAssertEqual(onPayday.endExclusive, calendar.startOfDay(for: date(2027, 1, 25)))
    }

    func testPaydayClampingOnShortMonths() {
        let feb2026 = BudgetPeriod.current(for: date(2026, 2, 15), startDay: 31, calendar: calendar)
        XCTAssertEqual(feb2026.start, calendar.startOfDay(for: date(2026, 1, 31)))
        XCTAssertEqual(feb2026.endExclusive, calendar.startOfDay(for: date(2026, 2, 28)))
        XCTAssertEqual(feb2026.totalDays, 28)

        let feb2028Leap = BudgetPeriod.current(for: date(2028, 2, 15), startDay: 31, calendar: calendar)
        XCTAssertEqual(feb2028Leap.start, calendar.startOfDay(for: date(2028, 1, 31)))
        XCTAssertEqual(feb2028Leap.endExclusive, calendar.startOfDay(for: date(2028, 2, 29)))
        XCTAssertEqual(feb2028Leap.totalDays, 29)

        let apr2026 = BudgetPeriod.current(for: date(2026, 4, 15), startDay: 31, calendar: calendar)
        XCTAssertEqual(apr2026.start, calendar.startOfDay(for: date(2026, 3, 31)))
        XCTAssertEqual(apr2026.endExclusive, calendar.startOfDay(for: date(2026, 4, 30)))
        XCTAssertEqual(apr2026.totalDays, 30)
    }

    func testRemainingDaysClampsToMinimumOne() {
        let period = BudgetPeriod.current(for: date(2026, 12, 31), startDay: 1, calendar: calendar)
        XCTAssertEqual(period.remainingDays(from: date(2026, 12, 31), calendar: calendar), 1)
        XCTAssertEqual(period.remainingDays(from: date(2027, 1, 5), calendar: calendar), 1)
    }
}
