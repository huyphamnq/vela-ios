import Foundation

struct BudgetPeriod: Equatable, Sendable {
    let start: Date
    let endExclusive: Date
    let totalDays: Int

    static func current(
        for date: Date,
        startDay: Int,
        calendar: Calendar = .current
    ) -> BudgetPeriod {
        let clampedStartDay = min(31, max(1, startDay))
        let dayStart = calendar.startOfDay(for: date)
        let components = calendar.dateComponents([.year, .month], from: dayStart)
        let year = components.year ?? 2026
        let month = components.month ?? 1

        let thisMonthAnchor = clampedDate(year: year, month: month, targetDay: clampedStartDay, calendar: calendar)

        let periodStart: Date
        let periodEndExclusive: Date
        if dayStart >= thisMonthAnchor {
            periodStart = thisMonthAnchor
            let (nextYear, nextMonth) = offsetMonth(year: year, month: month, by: 1)
            periodEndExclusive = clampedDate(year: nextYear, month: nextMonth, targetDay: clampedStartDay, calendar: calendar)
        } else {
            let (prevYear, prevMonth) = offsetMonth(year: year, month: month, by: -1)
            periodStart = clampedDate(year: prevYear, month: prevMonth, targetDay: clampedStartDay, calendar: calendar)
            periodEndExclusive = thisMonthAnchor
        }

        let days = max(1, calendar.dateComponents([.day], from: periodStart, to: periodEndExclusive).day ?? 30)
        return BudgetPeriod(start: periodStart, endExclusive: periodEndExclusive, totalDays: days)
    }

    func contains(_ date: Date) -> Bool {
        date >= start && date < endExclusive
    }

    func remainingDays(from today: Date, calendar: Calendar = .current) -> Int {
        let todayStart = calendar.startOfDay(for: today)
        if todayStart < start {
            return totalDays
        }
        if todayStart >= endExclusive {
            return 1
        }
        let remaining = calendar.dateComponents([.day], from: todayStart, to: endExclusive).day ?? 1
        return max(1, remaining)
    }

    func elapsedDays(asOf today: Date, calendar: Calendar = .current) -> Int {
        let todayStart = calendar.startOfDay(for: today)
        if todayStart < start {
            return 0
        }
        let diff = (calendar.dateComponents([.day], from: start, to: todayStart).day ?? 0) + 1
        return min(totalDays, max(1, diff))
    }

    var shortMonthLabel: String {
        let calendar = Calendar.current
        let anchor = calendar.date(byAdding: .day, value: -1, to: endExclusive) ?? start
        let month = calendar.component(.month, from: anchor)
        return "Th.\(month)"
    }

    private static func offsetMonth(year: Int, month: Int, by delta: Int) -> (Int, Int) {
        let totalMonths = year * 12 + (month - 1) + delta
        let newYear = totalMonths / 12
        let newMonth = (totalMonths % 12) + 1
        return (newYear, newMonth)
    }

    static func clampedDate(year: Int, month: Int, targetDay: Int, calendar: Calendar) -> Date {
        var firstComps = DateComponents()
        firstComps.year = year
        firstComps.month = month
        firstComps.day = 1
        let firstOfMonth = calendar.date(from: firstComps) ?? Date()
        let range = calendar.range(of: .day, in: .month, for: firstOfMonth)
        let maxDay = range?.count ?? 28
        var finalComps = DateComponents()
        finalComps.year = year
        finalComps.month = month
        finalComps.day = min(max(1, targetDay), maxDay)
        return calendar.startOfDay(for: calendar.date(from: finalComps) ?? firstOfMonth)
    }
}
