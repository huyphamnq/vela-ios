import XCTest
@testable import Vela

@MainActor
final class BillMatcherTests: XCTestCase {
    private var calendar: Calendar!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        calendar = cal
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    func testExactAmountAndKeywordMatch() {
        let now = date(2026, 12, 23)
        let period = BudgetPeriod.current(for: now, startDay: 1, calendar: calendar)
        let evn = Bill(name: "Tiền điện EVN", expectedAmount: 650_000, isVariableAmount: true, nextDueDate: date(2026, 12, 25), keywords: ["evn", "dien"])
        let parsed = ParsedTransaction(amount: 650_000, note: "Thanh toan tien dien EVN", date: now, type: .expense, paymentMethod: .bankTransfer, suggestedCategoryName: "Hóa đơn & Nhà cửa", confidence: 0.9, source: .offlineHeuristic)

        let match = BillMatcher.bestMatch(for: parsed, bills: [evn], in: period, now: now, calendar: calendar)
        XCTAssertEqual(match?.billID, evn.id)
        XCTAssertGreaterThanOrEqual(match?.score ?? 0, 0.8)
    }

    func testVariableAmountBillMatchesByStrongKeyword() {
        let now = date(2026, 12, 23)
        let period = BudgetPeriod.current(for: now, startDay: 1, calendar: calendar)
        let evn = Bill(name: "Tiền điện EVN", expectedAmount: 650_000, isVariableAmount: true, nextDueDate: date(2026, 12, 25), keywords: ["evn", "dien"])
        let parsed = ParsedTransaction(amount: 712_000, note: "EVN hoa don thang 12", date: now, type: .expense, paymentMethod: .bankTransfer, suggestedCategoryName: "Hóa đơn & Nhà cửa", confidence: 0.85, source: .offlineHeuristic)

        let match = BillMatcher.bestMatch(for: parsed, bills: [evn], in: period, now: now, calendar: calendar)
        XCTAssertEqual(match?.billID, evn.id)
    }

    func testCoffeeExpenseDoesNotMatchBills() {
        let now = date(2026, 12, 23)
        let period = BudgetPeriod.current(for: now, startDay: 1, calendar: calendar)
        let evn = Bill(name: "Tiền điện EVN", expectedAmount: 650_000, nextDueDate: date(2026, 12, 25), keywords: ["evn"])
        let parsed = ParsedTransaction(amount: 45_000, note: "Cà phê sáng", date: now, type: .expense, paymentMethod: .bankTransfer, suggestedCategoryName: "Ăn uống", confidence: 0.85, source: .offlineHeuristic)

        XCTAssertNil(BillMatcher.bestMatch(for: parsed, bills: [evn], in: period, now: now, calendar: calendar))
    }

    func testCompletedBillNeverMatches() {
        let now = date(2026, 12, 23)
        let period = BudgetPeriod.current(for: now, startDay: 1, calendar: calendar)
        let done = Bill(name: "iCloud+", expectedAmount: 59_000, nextDueDate: date(2026, 12, 27), isCompleted: true, keywords: ["icloud"])
        let parsed = ParsedTransaction(amount: 59_000, note: "iCloud+", date: now, type: .expense, paymentMethod: .bankTransfer, suggestedCategoryName: "Giải trí", confidence: 0.9, source: .offlineHeuristic)

        XCTAssertNil(BillMatcher.bestMatch(for: parsed, bills: [done], in: period, now: now, calendar: calendar))
    }

    func testPausedSubscriptionNeverMatchesAndUSDMatchesConvertedAmount() {
        let now = date(2026, 12, 23)
        let period = BudgetPeriod.current(for: now, startDay: 1, calendar: calendar)

        let paused = Bill(
            name: "Netflix",
            expectedAmount: 260_000,
            nextDueDate: date(2026, 12, 25),
            keywords: ["netflix"],
            kind: .subscription,
            subscriptionState: .paused
        )
        let netflixParsed = ParsedTransaction(amount: 260_000, note: "Netflix", date: now, type: .expense, paymentMethod: .card, suggestedCategoryName: "Giải trí", confidence: 0.9, source: .offlineHeuristic)
        XCTAssertNil(BillMatcher.bestMatch(for: netflixParsed, bills: [paused], in: period, now: now, calendar: calendar))

        let claude = Bill(
            name: "Claude Pro",
            expectedAmount: 0,
            nextDueDate: date(2026, 12, 26),
            keywords: ["claude", "anthropic"],
            kind: .subscription,
            subscriptionState: .active,
            currency: .usd,
            foreignAmount: 20,
            applyForeignFee: true
        )
        let claudeParsed = ParsedTransaction(amount: 525_300, note: "ANTHROPIC CLAUDE.AI", date: now, type: .expense, paymentMethod: .card, suggestedCategoryName: "Hóa đơn & Nhà cửa", confidence: 0.95, source: .offlineHeuristic)
        let match = BillMatcher.bestMatch(
            for: claudeParsed,
            bills: [claude],
            in: period,
            now: now,
            usdRate: 25_500,
            fxFeePercent: 3.0,
            calendar: calendar
        )
        XCTAssertEqual(match?.billID, claude.id)
        XCTAssertEqual(match?.expectedAmount, 525_300)
    }
}
