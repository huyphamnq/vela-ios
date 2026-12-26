import XCTest
@testable import Vela

@MainActor
final class CashflowEngineTests: XCTestCase {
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

    func testSafeToSpendDropsImmediatelyOnTodaysSpend() {
        let settings = BudgetSettings(sourceMode: .fixedBudget, monthlyBudgetAmount: 1_000_000, periodStartDay: 1)
        let now = date(2026, 12, 22) // 10 days remaining inclusive (22..31)
        let todayTx = Transaction(amount: 60_000, note: "Cà phê", date: now, type: .expense)

        let snap = CashflowEngine.snapshot(
            now: now,
            settings: settings,
            transactions: [todayTx],
            bills: [],
            goals: [],
            calendar: calendar
        )

        XCTAssertEqual(snap.remainingDays, 10)
        XCTAssertEqual(snap.dailyBaseline, 100_000)
        XCTAssertEqual(snap.safeToSpendToday, 40_000)
        XCTAssertFalse(snap.isOverTodayPace)
        XCTAssertFalse(snap.isOverPeriodBudget)
    }

    func testOverTodayPaceWithoutPeriodDeficit() {
        let settings = BudgetSettings(sourceMode: .fixedBudget, monthlyBudgetAmount: 1_000_000, periodStartDay: 1)
        let now = date(2026, 12, 22)
        let todayTx = Transaction(amount: 120_000, note: "Ăn tối", date: now, type: .expense)

        let snap = CashflowEngine.snapshot(
            now: now,
            settings: settings,
            transactions: [todayTx],
            bills: [],
            goals: [],
            calendar: calendar
        )

        XCTAssertEqual(snap.dailyBaseline, 100_000)
        XCTAssertEqual(snap.safeToSpendToday, -20_000)
        XCTAssertTrue(snap.isOverTodayPace)
        XCTAssertFalse(snap.isOverPeriodBudget)
    }

    func testOverPeriodBudget() {
        let settings = BudgetSettings(sourceMode: .fixedBudget, monthlyBudgetAmount: 500_000, periodStartDay: 1)
        let now = date(2026, 12, 10)
        let earlierTx = Transaction(amount: 650_000, note: "Sửa xe", date: date(2026, 12, 5), type: .expense)

        let snap = CashflowEngine.snapshot(
            now: now,
            settings: settings,
            transactions: [earlierTx],
            bills: [],
            goals: [],
            calendar: calendar
        )

        XCTAssertTrue(snap.isOverPeriodBudget)
        XCTAssertLessThan(snap.availableStartOfToday, 0)
    }

    func testTodaySpendExceedingPeriodBalanceFlagsOverPeriodBudget() {
        let settings = BudgetSettings(sourceMode: .fixedBudget, monthlyBudgetAmount: 500_000, periodStartDay: 1)
        let now = date(2026, 12, 27) // 5 days remaining
        let bigToday = Transaction(amount: 600_000, note: "Sửa máy tính", date: now, type: .expense)

        let snap = CashflowEngine.snapshot(
            now: now, settings: settings, transactions: [bigToday], bills: [], goals: [], calendar: calendar
        )
        XCTAssertTrue(snap.isOverPeriodBudget)
        XCTAssertFalse(snap.isOverTodayPace)
        XCTAssertEqual(snap.availableStartOfToday - snap.variableSpentToday, -100_000)
    }

    func testFinalDaySafeToSpend() {
        let settings = BudgetSettings(sourceMode: .fixedBudget, monthlyBudgetAmount: 1_000_000, periodStartDay: 1)
        let now = date(2026, 12, 31)
        let earlier = Transaction(amount: 580_000, note: "Mua đồ", date: date(2026, 12, 10), type: .expense)
        let today = Transaction(amount: 55_000, note: "Highlands Coffee", date: now, type: .expense)

        let snap = CashflowEngine.snapshot(
            now: now,
            settings: settings,
            transactions: [earlier, today],
            bills: [],
            goals: [],
            calendar: calendar
        )

        XCTAssertEqual(snap.remainingDays, 1)
        XCTAssertEqual(snap.availableStartOfToday, 420_000)
        XCTAssertEqual(snap.dailyBaseline, 420_000)
        XCTAssertEqual(snap.safeToSpendToday, 365_000)
    }

    func testBillPaymentTodayDoesNotDoubleDeductFromTodayAllowance() {
        let settings = BudgetSettings(sourceMode: .fixedBudget, monthlyBudgetAmount: 2_000_000, periodStartDay: 1)
        let now = date(2026, 12, 22)
        let paidBill = Bill(name: "Tiền điện", expectedAmount: 650_000, cycle: .monthly, nextDueDate: date(2027, 1, 22))
        let linkedTx = Transaction(amount: 650_000, note: "Tiền điện", date: now, type: .expense, linkedBillID: paidBill.id)
        let unpaidBill = Bill(name: "iCloud+", expectedAmount: 59_000, cycle: .monthly, nextDueDate: date(2026, 12, 27))

        let snap = CashflowEngine.snapshot(
            now: now,
            settings: settings,
            transactions: [linkedTx],
            bills: [paidBill, unpaidBill],
            goals: [],
            calendar: calendar
        )

        XCTAssertEqual(snap.variableSpentToday, 0)
        XCTAssertEqual(snap.billPaidToday, 650_000)
        XCTAssertEqual(snap.reservedBills, 59_000)
    }

    func testSavingsGoalDepositPreventsDoubleCountingAndClampsExcess() {
        let settings = BudgetSettings(sourceMode: .fixedBudget, monthlyBudgetAmount: 10_000_000, periodStartDay: 1)
        let now = date(2026, 12, 22)

        let partialGoal = SavingsGoal(name: "Du lịch Nhật", targetAmount: 35_000_000, plannedPerPeriod: 2_000_000)
        partialGoal.contributions.append(SavingsContribution(goal: partialGoal, amount: 1_000_000, date: date(2026, 12, 10)))

        let partialSnap = CashflowEngine.snapshot(
            now: now, settings: settings, transactions: [], bills: [], goals: [partialGoal], calendar: calendar
        )
        XCTAssertEqual(partialSnap.totalDepositedInPeriod, 1_000_000)
        XCTAssertEqual(partialSnap.reservedGoals, 1_000_000)
        XCTAssertEqual(partialSnap.availableStartOfToday, 8_000_000)

        let excessGoal = SavingsGoal(name: "Quỹ dự phòng", targetAmount: 60_000_000, plannedPerPeriod: 2_000_000)
        excessGoal.contributions.append(SavingsContribution(goal: excessGoal, amount: 2_500_000, date: date(2026, 12, 10)))

        let excessSnap = CashflowEngine.snapshot(
            now: now, settings: settings, transactions: [], bills: [], goals: [excessGoal], calendar: calendar
        )
        XCTAssertEqual(excessSnap.totalDepositedInPeriod, 2_500_000)
        XCTAssertEqual(excessSnap.reservedGoals, 0)
        XCTAssertEqual(excessSnap.availableStartOfToday, 7_500_000)
    }

    func testNonMonthlyBillReservedOnlyInDuePeriod() {
        let settings = BudgetSettings(sourceMode: .fixedBudget, monthlyBudgetAmount: 10_000_000, periodStartDay: 1)
        let now = date(2026, 12, 15)
        let yearlyMarch = Bill(name: "Bảo hiểm xe", expectedAmount: 1_200_000, cycle: .yearly, nextDueDate: date(2027, 3, 10))
        let quarterlyDec = Bill(name: "Bảo trì chung cư", expectedAmount: 900_000, cycle: .quarterly, nextDueDate: date(2026, 12, 28))

        let snap = CashflowEngine.snapshot(
            now: now, settings: settings, transactions: [], bills: [yearlyMarch, quarterlyDec], goals: [], calendar: calendar
        )
        XCTAssertEqual(snap.reservedBills, 900_000)
    }

    func testOverdueRecurringBillHoldsUntilPaidThenAdvancesAndCompletesInstallment() {
        let period = BudgetPeriod.current(for: date(2026, 12, 20), startDay: 1, calendar: calendar)
        let overdueBill = Bill(name: "Tiền điện", expectedAmount: 650_000, cycle: .monthly, nextDueDate: date(2026, 11, 25))
        let before = CashflowEngine.billStatus(for: overdueBill, in: period, now: date(2026, 12, 20), dueSoonWindowDays: 7, calendar: calendar)
        XCTAssertEqual(before.status, .overdue)

        BillRollover.applyPayment(to: overdueBill, actualAmount: 680_000, paidDate: date(2026, 12, 20), linkedTransactionID: nil, calendar: calendar)
        XCTAssertEqual(overdueBill.payments.count, 1)
        XCTAssertEqual(overdueBill.nextDueDate, calendar.startOfDay(for: date(2026, 12, 25)))

        let installment = Bill(name: "Trả góp MacBook", expectedAmount: 3_500_000, cycle: .installment, nextDueDate: date(2026, 12, 28), installmentCurrent: 11, installmentTotal: 12)
        BillRollover.applyPayment(to: installment, actualAmount: 3_500_000, paidDate: date(2026, 12, 28), linkedTransactionID: nil, calendar: calendar)
        XCTAssertTrue(installment.isCompleted)
        let completedSnap = CashflowEngine.billStatus(for: installment, in: period, now: date(2026, 12, 28), dueSoonWindowDays: 7, calendar: calendar)
        XCTAssertEqual(completedSnap.status, .completed)
    }

    func testForecastBurnPaceThresholds() {
        let settings = BudgetSettings(sourceMode: .fixedBudget, monthlyBudgetAmount: 3_100_000, periodStartDay: 1)
        let now = date(2026, 12, 10) // 10 days elapsed of 31

        let goodTx = [Transaction(amount: 900_000, note: "Chi tiêu", date: date(2026, 12, 5), type: .expense)]
        let goodSnap = CashflowEngine.snapshot(now: now, settings: settings, transactions: goodTx, bills: [], goals: [], calendar: calendar)
        let goodForecast = CashflowEngine.forecast(now: now, snapshot: goodSnap, transactions: goodTx, calendar: calendar)
        XCTAssertEqual(goodForecast.pace, .good)
        XCTAssertGreaterThan(goodForecast.projectedEndBalance, 0)

        let riskTx = [Transaction(amount: 1_500_000, note: "Mua sắm", date: date(2026, 12, 5), type: .expense)]
        let riskSnap = CashflowEngine.snapshot(now: now, settings: settings, transactions: riskTx, bills: [], goals: [], calendar: calendar)
        let riskForecast = CashflowEngine.forecast(now: now, snapshot: riskSnap, transactions: riskTx, calendar: calendar)
        XCTAssertEqual(riskForecast.pace, .risk)
        XCTAssertLessThan(riskForecast.projectedEndBalance, 0)
    }

    func testWalletBalancesTransfersExcludedFromSpendingAndBudgetUsage() {
        let vcb = Wallet(name: "Vietcombank", kind: .bank, initialBalance: 10_000_000, isDefault: true)
        let cash = Wallet(name: "Tiền mặt", kind: .cash, initialBalance: 1_000_000)
        let food = Vela.Category(name: "Ăn uống", sfSymbol: "fork.knife", kind: .expense)
        let now = date(2026, 12, 15)

        let income = Transaction(amount: 5_000_000, note: "Lương", date: now, type: .income, wallet: vcb)
        let coffee = Transaction(amount: 200_000, note: "Ăn uống", date: now, type: .expense, category: food, wallet: cash)
        let transfer = Transaction(amount: 2_000_000, note: "Rút tiền mặt", date: now, type: .transfer, wallet: vcb, destinationWallet: cash)

        let vcbBal = WalletEngine.balance(of: vcb, transactions: [income, coffee, transfer], contributions: [])
        let cashBal = WalletEngine.balance(of: cash, transactions: [income, coffee, transfer], contributions: [])
        XCTAssertEqual(vcbBal, 13_000_000)
        XCTAssertEqual(cashBal, 2_800_000)
        XCTAssertEqual(WalletEngine.totalBalance(wallets: [vcb, cash], transactions: [income, coffee, transfer], contributions: []), 15_800_000)

        let settings = BudgetSettings(sourceMode: .fixedBudget, monthlyBudgetAmount: 10_000_000, periodStartDay: 1)
        let snap = CashflowEngine.snapshot(now: now, settings: settings, transactions: [income, coffee, transfer], bills: [], goals: [], calendar: calendar)
        XCTAssertEqual(snap.periodExpense, 200_000)
        XCTAssertEqual(snap.periodIncome, 5_000_000)

        let budget = CategoryBudget(category: food, monthlyLimit: 1_000_000)
        let usage = WalletEngine.budgetUsage(for: budget, in: snap.period, transactions: [coffee])
        XCTAssertEqual(usage.spent, 200_000)
        XCTAssertEqual(usage.remaining, 800_000)
        XCTAssertFalse(usage.isExceeded)
    }

    func testSubscriptionUSDConversionFamilySplitAndSummary() {
        let settings = BudgetSettings(
            sourceMode: .fixedBudget,
            monthlyBudgetAmount: 10_000_000,
            periodStartDay: 1,
            usdToVndRate: 25_500,
            foreignCardFeePercent: 3.0
        )
        let now = date(2026, 12, 15)
        let subCat = Vela.Category(name: "Giải trí", sfSymbol: "tv", kind: .expense)

        let claude = Bill(
            name: "Claude Pro",
            expectedAmount: 0,
            category: subCat,
            cycle: .monthly,
            nextDueDate: date(2026, 12, 20),
            kind: .subscription,
            sfSymbol: "cpu",
            subscriptionState: .active,
            currency: .usd,
            foreignAmount: 20,
            applyForeignFee: true
        )
        XCTAssertEqual(claude.resolvedTotalAmountVND(usdRate: 25_500, fxFeePercent: 3.0), 525_300)

        let ytFamily = Bill(
            name: "YouTube Family",
            expectedAmount: 149_000,
            category: subCat,
            cycle: .monthly,
            nextDueDate: date(2026, 12, 22),
            kind: .subscription,
            sfSymbol: "play.rectangle.on.rectangle",
            subscriptionState: .active,
            sharedTotalMembers: 5
        )
        XCTAssertEqual(ytFamily.userShareAmountVND(usdRate: 25_500, fxFeePercent: 3.0), 29_800)
        XCTAssertEqual(ytFamily.otherMembersShareTotalVND(usdRate: 25_500, fxFeePercent: 3.0), 119_200)

        let cursorTrial = Bill(
            name: "Cursor Pro",
            expectedAmount: 525_300,
            category: subCat,
            cycle: .monthly,
            nextDueDate: date(2026, 12, 19),
            kind: .subscription,
            subscriptionState: .trial,
            trialEndDate: date(2026, 12, 19)
        )
        let pausedNetflix = Bill(
            name: "Netflix",
            expectedAmount: 260_000,
            category: subCat,
            cycle: .monthly,
            nextDueDate: date(2026, 12, 28),
            kind: .subscription,
            subscriptionState: .paused
        )

        let bills = [claude, ytFamily, cursorTrial, pausedNetflix]
        let snap = CashflowEngine.snapshot(
            now: now,
            settings: settings,
            transactions: [],
            bills: bills,
            goals: [],
            calendar: calendar
        )
        // Only active subscriptions count toward reservedBills, using user's share.
        XCTAssertEqual(snap.reservedBills, 525_300 + 29_800)

        let summary = CashflowEngine.subscriptionSummary(bills: bills, settings: settings)
        XCTAssertEqual(summary.activeCount, 2)
        XCTAssertEqual(summary.trialCount, 1)
        XCTAssertEqual(summary.pausedOrCancelledCount, 1)
        XCTAssertEqual(summary.monthlyTotalVND, 555_100)
        XCTAssertEqual(summary.yearlyTotalVND, 555_100 * 12)
        XCTAssertEqual(summary.monthlySavedVND, 260_000)
    }

    func testSixMonthTrendExcludesTransfersAndOrdersChronologically() {
        let anchor = date(2026, 12, 15)
        let vcb = Wallet(name: "VCB", kind: .bank, initialBalance: 0)
        let cash = Wallet(name: "Cash", kind: .cash, initialBalance: 0)
        let txs = [
            Transaction(amount: 10_000_000, note: "Lương T7", date: date(2026, 7, 10), type: .income, wallet: vcb),
            Transaction(amount: 3_000_000, note: "Chi T7", date: date(2026, 7, 20), type: .expense, wallet: vcb),
            Transaction(amount: 2_000_000, note: "Rút tiền T12", date: date(2026, 12, 5), type: .transfer, wallet: vcb, destinationWallet: cash),
            Transaction(amount: 15_000_000, note: "Lương T12", date: date(2026, 12, 10), type: .income, wallet: vcb),
            Transaction(amount: 4_500_000, note: "Chi T12", date: date(2026, 12, 12), type: .expense, wallet: vcb)
        ]

        let points = CashflowEngine.sixMonthTrend(anchorMonth: anchor, startDay: 1, transactions: txs, calendar: calendar)
        XCTAssertEqual(points.count, 6)
        XCTAssertEqual(points.map(\.label), ["T7", "T8", "T9", "T10", "T11", "T12"])
        XCTAssertEqual(points.first?.income, 10_000_000)
        XCTAssertEqual(points.first?.expense, 3_000_000)
        XCTAssertEqual(points.last?.income, 15_000_000)
        XCTAssertEqual(points.last?.expense, 4_500_000)
    }

    func testGoalWithdrawalRefundsWalletAndReducesSavedWithoutInflatingBudget() {
        let now = date(2026, 12, 15)
        let wallet = Wallet(name: "Vietcombank", kind: .bank, initialBalance: 5_000_000)
        let goal = SavingsGoal(name: "Emergency", targetAmount: 10_000_000, plannedPerPeriod: 2_000_000)
        let deposit = SavingsContribution(goal: goal, wallet: wallet, amount: 3_000_000, date: date(2026, 11, 10))
        let withdraw = SavingsContribution(goal: goal, wallet: wallet, amount: -1_000_000, date: date(2026, 12, 10))
        goal.contributions = [deposit, withdraw]

        XCTAssertEqual(goal.totalSaved, 2_000_000)
        XCTAssertEqual(WalletEngine.balance(of: wallet, transactions: [], contributions: [deposit, withdraw]), 3_000_000)

        let settings = BudgetSettings(sourceMode: .fixedBudget, monthlyBudgetAmount: 10_000_000, periodStartDay: 1)
        let snap = CashflowEngine.snapshot(now: now, settings: settings, transactions: [], bills: [], goals: [goal], calendar: calendar)
        XCTAssertEqual(snap.totalDepositedInPeriod, 0)
        XCTAssertEqual(snap.reservedGoals, 2_000_000)
    }
}
