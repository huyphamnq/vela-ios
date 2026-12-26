import Foundation

enum BurnPace: String, Equatable, Sendable {
    case good
    case fast
    case risk

    var displayLabel: String {
        switch self {
        case .good: return L10n.t("Nhịp tốt", en: "On track")
        case .fast: return L10n.t("Hơi nhanh", en: "Fast pace")
        case .risk: return L10n.t("Cảnh báo", en: "At risk")
        }
    }
}

struct ChartPoint: Equatable, Sendable, Identifiable {
    let date: Date
    let value: Int64
    var id: Date { date }
}

struct CashflowSnapshot: Equatable, Sendable {
    let period: BudgetPeriod
    let sourceAmount: Int64
    let periodIncome: Int64
    let periodExpense: Int64
    let spentBeforeToday: Int64
    let variableSpentToday: Int64
    let billPaidToday: Int64
    let totalDepositedInPeriod: Int64
    let reservedBills: Int64
    let reservedGoals: Int64
    let availableStartOfToday: Int64
    let dailyBaseline: Int64
    let safeToSpendToday: Int64
    let isOverTodayPace: Bool
    let isOverPeriodBudget: Bool
    let remainingDays: Int
    let elapsedRatio: Double
}

struct BurnRateForecast: Equatable, Sendable {
    let pace: BurnPace
    let dailyBurnRate: Int64
    let projectedEndBalance: Int64
    let actualSeries: [ChartPoint]
    let baselineSeries: [ChartPoint]
}

struct BillSnapshot: Equatable, Sendable {
    let billID: UUID
    let status: BillStatus
    let daysUntilDue: Int
}

struct BudgetUsage: Equatable, Sendable {
    let spent: Int64
    let remaining: Int64
    let ratio: Double
    let isWarning: Bool
    let isExceeded: Bool
}

struct SubscriptionSummary: Equatable, Sendable {
    let activeCount: Int
    let trialCount: Int
    let pausedOrCancelledCount: Int
    let monthlyTotalVND: Int64
    let yearlyTotalVND: Int64
    let monthlySavedVND: Int64
}

struct MonthlyTrendPoint: Equatable, Sendable, Identifiable {
    let id: Date
    let label: String
    let income: Int64
    let expense: Int64
}

@MainActor
enum WalletEngine {
    static func balance(
        of wallet: Wallet,
        transactions: [Transaction],
        contributions: [SavingsContribution]
    ) -> Int64 {
        var total = wallet.initialBalance
        for tx in transactions {
            switch tx.type {
            case .income:
                if tx.wallet?.id == wallet.id {
                    total += tx.amount
                }
            case .expense:
                if tx.wallet?.id == wallet.id {
                    total -= tx.amount
                }
            case .transfer:
                if tx.wallet?.id == wallet.id {
                    total -= tx.amount
                }
                if tx.destinationWallet?.id == wallet.id {
                    total += tx.amount
                }
            }
        }
        for c in contributions where c.wallet?.id == wallet.id {
            total -= c.amount
        }
        return total
    }

    static func totalBalance(
        wallets: [Wallet],
        transactions: [Transaction],
        contributions: [SavingsContribution]
    ) -> Int64 {
        wallets
            .filter { !$0.isArchived }
            .reduce(Int64(0)) { $0 + balance(of: $1, transactions: transactions, contributions: contributions) }
    }

    static func budgetUsage(
        for budget: CategoryBudget,
        in period: BudgetPeriod,
        transactions: [Transaction]
    ) -> BudgetUsage {
        let targetID = budget.category?.id
        let spent = transactions
            .filter { tx in
                period.contains(tx.date)
                    && tx.type == .expense
                    && targetID != nil
                    && tx.category?.id == targetID
            }
            .reduce(Int64(0)) { $0 + $1.amount }
        let remaining = budget.monthlyLimit - spent
        let ratio = budget.monthlyLimit > 0 ? Double(spent) / Double(budget.monthlyLimit) : 0
        return BudgetUsage(
            spent: spent,
            remaining: remaining,
            ratio: ratio,
            isWarning: ratio >= 0.8 && ratio <= 1.0,
            isExceeded: spent > budget.monthlyLimit
        )
    }
}

@MainActor
enum CashflowEngine {
    static func snapshot(
        now: Date,
        settings: BudgetSettings,
        transactions: [Transaction],
        bills: [Bill],
        goals: [SavingsGoal],
        calendar: Calendar = .current
    ) -> CashflowSnapshot {
        let period = BudgetPeriod.current(for: now, startDay: settings.periodStartDay, calendar: calendar)
        let todayStart = calendar.startOfDay(for: now)
        let remaining = period.remainingDays(from: now, calendar: calendar)

        // Transfers move money between wallets and are intentionally excluded from income/expense math.
        let periodTransactions = transactions.filter { period.contains($0.date) && $0.type != .transfer }
        let periodIncome = periodTransactions
            .filter { $0.type == .income }
            .reduce(Int64(0)) { $0 + $1.amount }

        let periodExpenses = periodTransactions.filter { $0.type == .expense }
        let totalPeriodExpense = periodExpenses.reduce(Int64(0)) { $0 + $1.amount }

        let sourceAmount: Int64 = settings.sourceMode == .fixedBudget
            ? settings.monthlyBudgetAmount
            : periodIncome

        let spentBeforeToday = periodExpenses
            .filter { calendar.startOfDay(for: $0.date) < todayStart }
            .reduce(Int64(0)) { $0 + $1.amount }

        let todayExpenses = periodExpenses.filter { calendar.startOfDay(for: $0.date) == todayStart }
        let variableSpentToday = todayExpenses
            .filter { $0.linkedBillID == nil }
            .reduce(Int64(0)) { $0 + $1.amount }
        let billPaidToday = todayExpenses
            .filter { $0.linkedBillID != nil }
            .reduce(Int64(0)) { $0 + $1.amount }

        var totalDepositedInPeriod: Int64 = 0
        var reservedGoals: Int64 = 0
        for goal in goals {
            let deposited = max(
                Int64(0),
                goal.contributions
                    .filter { period.contains($0.date) }
                    .reduce(Int64(0)) { $0 + $1.amount }
            )
            totalDepositedInPeriod += deposited
            reservedGoals += max(0, goal.plannedPerPeriod - deposited)
        }

        let reservedBills = bills
            .filter { bill in
                guard bill.countsTowardCashflow else { return false }
                let dueStart = calendar.startOfDay(for: bill.nextDueDate)
                guard dueStart < period.endExclusive else { return false }
                let alreadyPaidForCurrentDue = bill.payments.contains { payment in
                    calendar.isDate(payment.dueDateForCycle, inSameDayAs: dueStart)
                }
                return !alreadyPaidForCurrentDue
            }
            .reduce(Int64(0)) {
                $0 + $1.userShareAmountVND(
                    usdRate: settings.usdToVndRate,
                    fxFeePercent: settings.foreignCardFeePercent
                )
            }

        let availableStartOfToday = sourceAmount
            - spentBeforeToday
            - totalDepositedInPeriod
            - reservedBills
            - reservedGoals

        let dailyBaseline = availableStartOfToday / Int64(remaining)
        let safeToSpendToday = dailyBaseline - variableSpentToday
        let remainingAfterToday = availableStartOfToday - variableSpentToday
        let isOverPeriodBudget = availableStartOfToday < 0 || remainingAfterToday < 0
        let isOverTodayPace = !isOverPeriodBudget && safeToSpendToday < 0

        let elapsed = period.elapsedDays(asOf: now, calendar: calendar)
        let ratio = min(1.0, max(0.0, Double(elapsed) / Double(max(1, period.totalDays))))

        return CashflowSnapshot(
            period: period,
            sourceAmount: sourceAmount,
            periodIncome: periodIncome,
            periodExpense: totalPeriodExpense,
            spentBeforeToday: spentBeforeToday,
            variableSpentToday: variableSpentToday,
            billPaidToday: billPaidToday,
            totalDepositedInPeriod: totalDepositedInPeriod,
            reservedBills: reservedBills,
            reservedGoals: reservedGoals,
            availableStartOfToday: availableStartOfToday,
            dailyBaseline: dailyBaseline,
            safeToSpendToday: safeToSpendToday,
            isOverTodayPace: isOverTodayPace,
            isOverPeriodBudget: isOverPeriodBudget,
            remainingDays: remaining,
            elapsedRatio: ratio
        )
    }

    static func forecast(
        now: Date,
        snapshot: CashflowSnapshot,
        transactions: [Transaction],
        calendar: Calendar = .current
    ) -> BurnRateForecast {
        let period = snapshot.period
        let elapsedDays = max(1, period.elapsedDays(asOf: now, calendar: calendar))
        let totalDays = max(1, period.totalDays)
        let todayStart = calendar.startOfDay(for: now)

        let variableExpenses = transactions.filter {
            period.contains($0.date) && $0.type == .expense && $0.linkedBillID == nil
        }

        let totalVariableSpent = variableExpenses.reduce(Int64(0)) { $0 + $1.amount }
        let dailyBurnRate = totalVariableSpent / Int64(elapsedDays)

        let totalBillExpensesInPeriod = transactions
            .filter { period.contains($0.date) && $0.type == .expense && $0.linkedBillID != nil }
            .reduce(Int64(0)) { $0 + $1.amount }
        let committedTotal = totalBillExpensesInPeriod
            + snapshot.reservedBills
            + snapshot.totalDepositedInPeriod
            + snapshot.reservedGoals
        let variableBudget = snapshot.sourceAmount - committedTotal

        let projectedTotalVariableSpend = dailyBurnRate * Int64(totalDays)
        let projectedEndBalance = variableBudget - projectedTotalVariableSpend

        let pace: BurnPace
        if projectedEndBalance < 0 {
            pace = .risk
        } else {
            let idealDailyPace = Double(max(1, variableBudget)) / Double(totalDays)
            let burnRatio = Double(dailyBurnRate) / max(1.0, idealDailyPace)
            pace = burnRatio <= 1.05 ? .good : .fast
        }

        var spendByDay: [Date: Int64] = [:]
        for tx in variableExpenses {
            let day = calendar.startOfDay(for: tx.date)
            spendByDay[day, default: 0] += tx.amount
        }

        var actualSeries: [ChartPoint] = []
        var baselineSeries: [ChartPoint] = []
        var cumulative: Int64 = 0
        let safeBaselineBudget = max(0, variableBudget)

        for dayIndex in 0..<totalDays {
            guard let dayDate = calendar.date(byAdding: .day, value: dayIndex, to: period.start) else { continue }
            let dayFraction = Double(dayIndex + 1) / Double(totalDays)
            baselineSeries.append(ChartPoint(date: dayDate, value: Int64(Double(safeBaselineBudget) * dayFraction)))

            if dayDate <= todayStart {
                cumulative += spendByDay[dayDate, default: 0]
                actualSeries.append(ChartPoint(date: dayDate, value: cumulative))
            }
        }

        return BurnRateForecast(
            pace: pace,
            dailyBurnRate: dailyBurnRate,
            projectedEndBalance: projectedEndBalance,
            actualSeries: actualSeries,
            baselineSeries: baselineSeries
        )
    }

    static func billStatus(
        for bill: Bill,
        in period: BudgetPeriod,
        now: Date,
        dueSoonWindowDays: Int,
        calendar: Calendar = .current
    ) -> BillSnapshot {
        if !bill.isActiveForBilling {
            return BillSnapshot(billID: bill.id, status: .completed, daysUntilDue: 0)
        }

        let todayStart = calendar.startOfDay(for: now)
        let effectiveDue = bill.subscriptionState == .trial ? (bill.trialEndDate ?? bill.nextDueDate) : bill.nextDueDate
        let dueStart = calendar.startOfDay(for: effectiveDue)
        let days = calendar.dateComponents([.day], from: todayStart, to: dueStart).day ?? 0

        let paidThisPeriod = bill.payments.contains { payment in
            period.contains(payment.dueDateForCycle) || period.contains(payment.paidDate)
        }

        if days < 0 {
            return BillSnapshot(billID: bill.id, status: .overdue, daysUntilDue: days)
        }
        if paidThisPeriod && dueStart >= period.endExclusive {
            return BillSnapshot(billID: bill.id, status: .paid, daysUntilDue: days)
        }
        if days <= max(1, dueSoonWindowDays) {
            return BillSnapshot(billID: bill.id, status: .dueSoon, daysUntilDue: days)
        }
        return BillSnapshot(billID: bill.id, status: .upcoming, daysUntilDue: days)
    }

    static func subscriptionSummary(
        bills: [Bill],
        settings: BudgetSettings
    ) -> SubscriptionSummary {
        let subscriptions = bills.filter { $0.kind == .subscription && !$0.isCompleted }
        var activeCount = 0
        var trialCount = 0
        var pausedOrCancelledCount = 0
        var monthlyTotal: Int64 = 0
        var monthlySaved: Int64 = 0

        for sub in subscriptions {
            let monthlyShare = sub.normalizedMonthlyShareVND(
                usdRate: settings.usdToVndRate,
                fxFeePercent: settings.foreignCardFeePercent
            )
            switch sub.subscriptionState {
            case .active:
                activeCount += 1
                monthlyTotal += monthlyShare
            case .trial:
                trialCount += 1
            case .paused, .cancelled:
                pausedOrCancelledCount += 1
                monthlySaved += monthlyShare
            }
        }

        return SubscriptionSummary(
            activeCount: activeCount,
            trialCount: trialCount,
            pausedOrCancelledCount: pausedOrCancelledCount,
            monthlyTotalVND: monthlyTotal,
            yearlyTotalVND: monthlyTotal * 12,
            monthlySavedVND: monthlySaved
        )
    }

    static func sixMonthTrend(
        anchorMonth: Date,
        startDay: Int,
        transactions: [Transaction],
        calendar: Calendar = .current
    ) -> [MonthlyTrendPoint] {
        let baseComps = calendar.dateComponents([.year, .month], from: anchorMonth)
        let baseMonthStart = calendar.date(from: baseComps) ?? anchorMonth

        var points: [MonthlyTrendPoint] = []
        for offset in stride(from: -5, through: 0, by: 1) {
            let monthDate = calendar.date(byAdding: .month, value: offset, to: baseMonthStart) ?? baseMonthStart
            let period = BudgetPeriod.current(for: monthDate, startDay: startDay, calendar: calendar)
            let monthNum = calendar.component(.month, from: monthDate)
            let periodTxs = transactions.filter { period.contains($0.date) && $0.type != .transfer }
            let income = periodTxs.filter { $0.type == .income }.reduce(Int64(0)) { $0 + $1.amount }
            let expense = periodTxs.filter { $0.type == .expense }.reduce(Int64(0)) { $0 + $1.amount }
            points.append(
                MonthlyTrendPoint(
                    id: period.start,
                    label: "T\(monthNum)",
                    income: income,
                    expense: expense
                )
            )
        }
        return points
    }
}

@MainActor
enum BillRollover {
    @discardableResult
    static func applyPayment(
        to bill: Bill,
        actualAmount: Int64,
        paidDate: Date,
        linkedTransactionID: UUID?,
        calendar: Calendar = .current
    ) -> BillPayment {
        let cycleDue = calendar.startOfDay(for: bill.nextDueDate)
        let payment = BillPayment(
            bill: bill,
            transactionID: linkedTransactionID,
            paidDate: paidDate,
            dueDateForCycle: cycleDue,
            actualAmount: actualAmount
        )
        if !bill.payments.contains(where: { $0.id == payment.id }) {
            bill.payments.append(payment)
        }

        if bill.subscriptionState == .trial {
            bill.subscriptionState = .active
            bill.trialEndDate = nil
        }

        switch bill.cycle {
        case .oneTime:
            bill.isCompleted = true
        case .installment:
            let nextCurrent = (bill.installmentCurrent ?? 0) + 1
            bill.installmentCurrent = nextCurrent
            if let total = bill.installmentTotal, nextCurrent >= total {
                bill.isCompleted = true
            } else {
                bill.nextDueDate = advanceDate(cycleDue, cycle: .monthly, calendar: calendar)
            }
        case .monthly, .quarterly, .yearly:
            bill.nextDueDate = advanceDate(cycleDue, cycle: bill.cycle, calendar: calendar)
        }

        return payment
    }

    static func advanceDate(_ date: Date, cycle: BillCycle, calendar: Calendar = .current) -> Date {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let day = comps.day ?? 1

        let monthsToAdd: Int
        switch cycle {
        case .monthly, .installment: monthsToAdd = 1
        case .quarterly: monthsToAdd = 3
        case .yearly: monthsToAdd = 12
        case .oneTime: return date
        }

        let totalMonths = year * 12 + (month - 1) + monthsToAdd
        let newYear = totalMonths / 12
        let newMonth = (totalMonths % 12) + 1
        return BudgetPeriod.clampedDate(year: newYear, month: newMonth, targetDay: day, calendar: calendar)
    }
}
