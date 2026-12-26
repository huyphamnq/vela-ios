import Charts
import SwiftData
import SwiftUI

enum InsightsMode: String, CaseIterable, Identifiable {
    case report
    case budgets
    case goals

    var id: String { rawValue }

    var title: String {
        switch self {
        case .report: return L10n.t("Báo cáo", en: "Report")
        case .budgets: return L10n.t("Ngân sách", en: "Budgets")
        case .goals: return L10n.t("Mục tiêu", en: "Goals")
        }
    }
}

private struct CategoryDrilldown: Identifiable {
    let id = UUID()
    let rawName: String
    let displayName: String
    let isOtherGroup: Bool
    let excludedTopNames: Set<String>
}

struct InsightsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query private var bills: [Bill]
    @Query private var budgets: [CategoryBudget]
    @Query(sort: \SavingsGoal.name) private var goals: [SavingsGoal]
    @Query private var settingsList: [BudgetSettings]

    @Binding var selectedMonth: Date

    @State private var mode: InsightsMode = .report
    @State private var isShowingNewBudget = false
    @State private var editingBudget: CategoryBudget?
    @State private var isShowingNewGoal = false
    @State private var editingGoal: SavingsGoal?
    @State private var selectedGoalDetail: SavingsGoal?
    @State private var depositGoal: SavingsGoal?
    @State private var drilldownCategory: CategoryDrilldown?
    @State private var selectedTransaction: Transaction?

    var body: some View {
        let now = Date()
        let settings = settingsList.first ?? BudgetSettings()
        let period = BudgetPeriod.current(for: selectedMonth, startDay: settings.periodStartDay)
        let prevMonthDate = Calendar.current.date(byAdding: .month, value: -1, to: selectedMonth) ?? selectedMonth
        let prevPeriod = BudgetPeriod.current(for: prevMonthDate, startDay: settings.periodStartDay)
        let isCurrentMonth = Calendar.current.isDate(selectedMonth, equalTo: now, toGranularity: .month)

        let snapshot = CashflowEngine.snapshot(
            now: now,
            settings: settings,
            transactions: transactions,
            bills: bills,
            goals: goals
        )
        let forecast = CashflowEngine.forecast(
            now: now,
            snapshot: snapshot,
            transactions: transactions
        )
        let breakdown = computeCategoryBreakdown(in: period)
        let trendPoints = CashflowEngine.sixMonthTrend(
            anchorMonth: selectedMonth,
            startDay: settings.periodStartDay,
            transactions: transactions
        )
        let monthExpense = transactions.filter { period.contains($0.date) && $0.type == .expense }.reduce(Int64(0)) { $0 + $1.amount }
        let monthIncome = transactions.filter { period.contains($0.date) && $0.type == .income }.reduce(Int64(0)) { $0 + $1.amount }
        let prevMonthExpense = transactions.filter { prevPeriod.contains($0.date) && $0.type == .expense }.reduce(Int64(0)) { $0 + $1.amount }

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 8) {
                    Text(mode.title)
                        .font(.system(size: 28, weight: .semibold))
                        .tracking(-0.6)
                        .foregroundStyle(VelaColor.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if mode == .report || mode == .budgets {
                        VelaMonthSwitcher(selectedMonth: $selectedMonth)
                    }
                    if mode == .budgets {
                        GlassCircleButton(systemName: "plus", accessibilityLabel: L10n.t("Thêm ngân sách", en: "Add budget"), size: 40) {
                            isShowingNewBudget = true
                        }
                    } else if mode == .goals {
                        GlassCircleButton(systemName: "plus", accessibilityLabel: L10n.t("Thêm mục tiêu", en: "Add goal"), size: 40) {
                            isShowingNewGoal = true
                        }
                    }
                }

                // Segmented Liquid Glass switcher: Báo cáo | Ngân sách | Mục tiêu
                VelaSegmentedPill(items: InsightsMode.allCases, selection: $mode, title: \.title)

                switch mode {
                case .report:
                    reportSummaryCard(
                        income: monthIncome,
                        expense: monthExpense,
                        prevExpense: prevMonthExpense
                    )
                    donutChartCard(totalExpense: monthExpense, rows: breakdown)
                    sixMonthTrendCard(points: trendPoints)
                    if isCurrentMonth {
                        forecastCard(period: snapshot.period, forecast: forecast)
                    } else {
                        pastMonthSummaryCard(period: period, income: monthIncome, expense: monthExpense)
                    }
                case .budgets:
                    budgetsTabContent(period: period)
                case .goals:
                    goalsTabContent
                }
            }
            .padding(.horizontal, VelaSpacing.screenMargin)
            .padding(.top, 10)
            .padding(.bottom, VelaSpacing.tabBarClearance)
        }
        .background(VelaColor.canvas.ignoresSafeArea())
        .sheet(isPresented: $isShowingNewBudget) {
            BudgetFormSheet().presentationDetents([.medium]).presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(item: $editingBudget) { budget in
            BudgetFormSheet(editingBudget: budget).presentationDetents([.medium]).presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(isPresented: $isShowingNewGoal) {
            GoalFormSheet().presentationDetents([.medium, .large]).presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(item: $editingGoal) { goal in
            GoalFormSheet(editingGoal: goal).presentationDetents([.medium, .large]).presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(item: $selectedGoalDetail) { goal in
            GoalDetailSheet(goal: goal).presentationDetents([.large]).presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(item: $depositGoal) { goal in
            GoalDepositSheet(goal: goal).presentationDetents([.medium, .large]).presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(item: $drilldownCategory) { item in
            categoryDrilldownSheet(item: item, period: period)
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(item: $selectedTransaction) { tx in
            TransactionDetailSheet(transaction: tx)
                .presentationDetents([.large])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
    }

    private func reportSummaryCard(income: Int64, expense: Int64, prevExpense: Int64) -> some View {
        let total = max(1, income + expense)
        let incomeRatio = Double(income) / Double(total)
        return VelaCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.t("Thu nhập", en: "Income"))
                            .font(.system(size: 12))
                            .foregroundStyle(VelaColor.textSecondary)
                        Text("+\(VNDFormatter.format(income))")
                            .font(.system(size: 16, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.positive)
                            .contentTransition(.numericText())
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(L10n.t("Chi tiêu", en: "Expenses"))
                            .font(.system(size: 12))
                            .foregroundStyle(VelaColor.textSecondary)
                        Text("-\(VNDFormatter.format(expense))")
                            .font(.system(size: 16, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                            .contentTransition(.numericText())
                    }
                }
                GeometryReader { proxy in
                    HStack(spacing: 3) {
                        Capsule()
                            .fill(VelaColor.positive)
                            .frame(width: max(6, proxy.size.width * incomeRatio))
                        Capsule()
                            .fill(VelaColor.accent)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 6)

                if prevExpense > 0 {
                    let delta = expense - prevExpense
                    let pct = Int(((Double(abs(delta)) / Double(prevExpense)) * 100.0).rounded())
                    HStack {
                        StatusPill(
                            text: delta <= 0
                                ? L10n.t("Giảm \(pct)% so với tháng trước", en: "Down \(pct)% vs last month")
                                : L10n.t("Tăng \(pct)% so với tháng trước", en: "Up \(pct)% vs last month"),
                            tint: delta <= 0 ? VelaColor.positive : VelaColor.caution,
                            background: delta <= 0 ? VelaColor.positiveSoft : VelaColor.cautionSoft,
                            showDot: false
                        )
                        Spacer()
                    }
                }
            }
        }
    }

    private func donutChartCard(
        totalExpense: Int64,
        rows: [(rawName: String, displayName: String, amount: Int64, percent: Int, isOtherGroup: Bool)]
    ) -> some View {
        let topNames = Set(rows.filter { !$0.isOtherGroup }.map(\.rawName))
        return VelaCard(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(L10n.t("Cơ cấu chi tiêu", en: "Spending breakdown"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer()
                    if !rows.isEmpty {
                        Text(L10n.t("Chạm mục để xem", en: "Tap to inspect"))
                            .font(.system(size: 11))
                            .foregroundStyle(VelaColor.textTertiary)
                    }
                }

                if rows.isEmpty {
                    Text(L10n.t("Chưa có dữ liệu chi tiêu tháng này", en: "No spending data this month"))
                        .font(.system(size: 14))
                        .foregroundStyle(VelaColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                } else {
                    ZStack {
                        Chart(Array(rows.enumerated()), id: \.offset) { index, row in
                            SectorMark(
                                angle: .value("Số tiền", Double(row.amount)),
                                innerRadius: .ratio(0.64),
                                angularInset: 2
                            )
                            .cornerRadius(4)
                            .foregroundStyle(VelaColor.chartColor(at: index))
                        }
                        .frame(height: 190)

                        VStack(spacing: 2) {
                            Text(L10n.t("Tổng chi", en: "Total"))
                                .font(.system(size: 11))
                                .foregroundStyle(VelaColor.textSecondary)
                            Text(VNDFormatter.formatCompact(totalExpense))
                                .font(.system(size: 20, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textPrimary)
                        }
                    }

                    VStack(spacing: 6) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                            Button {
                                drilldownCategory = CategoryDrilldown(
                                    rawName: row.rawName,
                                    displayName: row.displayName,
                                    isOtherGroup: row.isOtherGroup,
                                    excludedTopNames: topNames
                                )
                            } label: {
                                VStack(spacing: 6) {
                                    HStack(spacing: 10) {
                                        Circle()
                                            .fill(VelaColor.chartColor(at: index))
                                            .frame(width: 8, height: 8)
                                        Text(row.displayName)
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundStyle(VelaColor.textPrimary)
                                        Spacer()
                                        Text("\(row.percent)%")
                                            .font(.system(size: 13))
                                            .monospacedDigit()
                                            .foregroundStyle(VelaColor.textSecondary)
                                        Text(VNDFormatter.format(row.amount))
                                            .font(.system(size: 14, weight: .semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(VelaColor.textPrimary)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundStyle(VelaColor.textTertiary)
                                    }
                                    VelaProgressTrack(
                                        progress: Double(row.percent) / 100.0,
                                        tint: VelaColor.chartColor(at: index),
                                        height: 4
                                    )
                                    .padding(.leading, 18)
                                }
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func categoryDrilldownSheet(item: CategoryDrilldown, period: BudgetPeriod) -> some View {
        let matching = transactions.filter { tx in
            guard period.contains(tx.date) && tx.type == .expense else { return false }
            let name = tx.category?.name ?? "Khác"
            if item.isOtherGroup {
                return !item.excludedTopNames.contains(name)
            }
            return name == item.rawName
        }
        let total = matching.reduce(Int64(0)) { $0 + $1.amount }

        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VelaCard(padding: 16) {
                        HStack {
                            Text(L10n.t("\(matching.count) giao dịch", en: "\(matching.count) transactions"))
                                .font(.system(size: 13))
                                .foregroundStyle(VelaColor.textSecondary)
                            Spacer()
                            Text(VNDFormatter.format(total))
                                .font(.system(size: 16, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textPrimary)
                        }
                    }

                    if matching.isEmpty {
                        VelaCard(padding: 20) {
                            Text(L10n.t("Không có giao dịch", en: "No transactions"))
                                .font(.system(size: 14))
                                .foregroundStyle(VelaColor.textSecondary)
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        VelaGroupedCard {
                            ForEach(Array(matching.enumerated()), id: \.element.id) { index, tx in
                                Button {
                                    drilldownCategory = nil
                                    selectedTransaction = tx
                                } label: {
                                    TransactionRowView(transaction: tx)
                                }
                                .buttonStyle(.plain)
                                if index < matching.count - 1 {
                                    Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                                }
                            }
                        }
                    }
                }
                .padding(VelaSpacing.screenMargin)
            }
            .background(VelaColor.canvas.ignoresSafeArea())
            .navigationTitle(item.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("Xong", en: "Done")) { drilldownCategory = nil }
                }
            }
        }
    }

    private func sixMonthTrendCard(points: [MonthlyTrendPoint]) -> some View {
        let totalIncome = points.reduce(Int64(0)) { $0 + $1.income }
        let totalExpense = points.reduce(Int64(0)) { $0 + $1.expense }
        let net = totalIncome - totalExpense
        let hasData = totalIncome > 0 || totalExpense > 0

        return VelaCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(L10n.t("Xu hướng 6 tháng", en: "6-month trend"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer()
                    if hasData {
                        StatusPill(
                            text: "\(net >= 0 ? "+" : "")\(VNDFormatter.formatCompact(net))",
                            tint: net >= 0 ? VelaColor.positive : VelaColor.overdue,
                            background: net >= 0 ? VelaColor.positiveSoft : VelaColor.overdueSoft,
                            showDot: false
                        )
                    }
                }

                if !hasData {
                    Text(L10n.t("Chưa có dữ liệu 6 tháng gần đây", en: "No recent 6-month data"))
                        .font(.system(size: 14))
                        .foregroundStyle(VelaColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                } else {
                    Chart {
                        ForEach(points) { point in
                            BarMark(
                                x: .value("Tháng", point.label),
                                y: .value("Số tiền", Double(point.income))
                            )
                            .position(by: .value("Loại", "Thu"))
                            .foregroundStyle(VelaColor.positive)
                            .cornerRadius(4)

                            BarMark(
                                x: .value("Tháng", point.label),
                                y: .value("Số tiền", Double(point.expense))
                            )
                            .position(by: .value("Loại", "Chi"))
                            .foregroundStyle(VelaColor.accent)
                            .cornerRadius(4)
                        }
                    }
                    .chartYAxis(.hidden)
                    .chartLegend(.hidden)
                    .chartXAxis {
                        AxisMarks { _ in
                            AxisValueLabel()
                                .font(.system(size: 11))
                                .foregroundStyle(VelaColor.textTertiary)
                        }
                    }
                    .frame(height: 150)

                    HStack(spacing: 14) {
                        HStack(spacing: 6) {
                            Circle().fill(VelaColor.positive).frame(width: 8, height: 8)
                            Text(L10n.t("Thu \(VNDFormatter.formatCompact(totalIncome))", en: "In \(VNDFormatter.formatCompact(totalIncome))"))
                                .font(.system(size: 12))
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textSecondary)
                        }
                        HStack(spacing: 6) {
                            Circle().fill(VelaColor.accent).frame(width: 8, height: 8)
                            Text(L10n.t("Chi \(VNDFormatter.formatCompact(totalExpense))", en: "Out \(VNDFormatter.formatCompact(totalExpense))"))
                                .font(.system(size: 12))
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textSecondary)
                        }
                        Spacer()
                    }
                }
            }
        }
    }

    private func pastMonthSummaryCard(period: BudgetPeriod, income: Int64, expense: Int64) -> some View {
        let net = income - expense
        let avgDaily = expense / Int64(max(1, period.totalDays))
        return VelaCard(padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.t("Tổng kết \(VelaDateFormat.monthTitle(selectedMonth))", en: "\(VelaDateFormat.monthTitle(selectedMonth)) summary"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t("Chênh lệch kỳ", en: "Period net"))
                            .font(.system(size: 12))
                            .foregroundStyle(VelaColor.textSecondary)
                        Text("\(net > 0 ? "+" : "")\(VNDFormatter.format(net))")
                            .font(.system(size: 18, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(net >= 0 ? VelaColor.positive : VelaColor.overdue)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(L10n.t("Trung bình / ngày", en: "Daily avg"))
                            .font(.system(size: 12))
                            .foregroundStyle(VelaColor.textSecondary)
                        Text(VNDFormatter.format(avgDaily))
                            .font(.system(size: 18, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                    }
                }
            }
        }
    }

    private func forecastCard(period: BudgetPeriod, forecast: BurnRateForecast) -> some View {
        let badge = paceBadge(for: forecast.pace)
        return VelaCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(forecast.projectedEndBalance >= 0 ? L10n.t("Dự kiến dư cuối kỳ", en: "Projected surplus") : L10n.t("Dự kiến thiếu cuối kỳ", en: "Projected deficit"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer()
                    StatusPill(text: badge.label, tint: badge.tint, background: badge.soft)
                }

                HStack(alignment: .firstTextBaseline) {
                    VNDAmountText(
                        amount: forecast.projectedEndBalance,
                        fontSize: 26,
                        color: forecast.projectedEndBalance >= 0 ? VelaColor.textPrimary : VelaColor.overdue,
                        showPlus: forecast.projectedEndBalance > 0
                    )
                    Spacer()
                    Text(L10n.t("\(VNDFormatter.formatCompact(forecast.dailyBurnRate))/ngày", en: "\(VNDFormatter.formatCompact(forecast.dailyBurnRate))/day"))
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }

                Chart {
                    ForEach(forecast.baselineSeries) { point in
                        LineMark(
                            x: .value("Ngày", point.date),
                            y: .value("An toàn", Double(point.value)),
                            series: .value("Chuỗi", "An toàn")
                        )
                        .foregroundStyle(VelaColor.textTertiary)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    }
                    ForEach(forecast.actualSeries) { point in
                        AreaMark(
                            x: .value("Ngày", point.date),
                            y: .value("Thực tế", Double(point.value))
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [VelaColor.accent.opacity(0.14), VelaColor.accent.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        LineMark(
                            x: .value("Ngày", point.date),
                            y: .value("Thực tế", Double(point.value)),
                            series: .value("Chuỗi", "Thực tế")
                        )
                        .foregroundStyle(VelaColor.accent)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }
                    if let last = forecast.actualSeries.last {
                        PointMark(
                            x: .value("Ngày", last.date),
                            y: .value("Thực tế", Double(last.value))
                        )
                        .foregroundStyle(VelaColor.accent)
                        .symbolSize(36)
                    }
                }
                .chartYAxis(.hidden)
                .chartLegend(.hidden)
                .chartXAxis {
                    AxisMarks(values: sparseAxisDates(for: period)) { _ in
                        AxisValueLabel(format: .dateTime.day().month(.twoDigits))
                            .font(.system(size: 11))
                            .foregroundStyle(VelaColor.textTertiary)
                    }
                }
                .frame(height: 110)
            }
        }
    }

    @ViewBuilder
    private func budgetsTabContent(period: BudgetPeriod) -> some View {
        let items = budgets.map { b in
            (budget: b, usage: WalletEngine.budgetUsage(for: b, in: period, transactions: transactions))
        }
        let totalLimit = budgets.reduce(Int64(0)) { $0 + $1.monthlyLimit }
        let totalSpent = items.reduce(Int64(0)) { $0 + $1.usage.spent }
        let overallRatio = totalLimit > 0 ? Double(totalSpent) / Double(totalLimit) : 0

        if budgets.isEmpty {
            VelaCard(padding: 24) {
                VStack(spacing: 10) {
                    Text(L10n.t("Chưa có ngân sách danh mục", en: "No category budgets yet"))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(L10n.t("Đặt hạn mức riêng cho Ăn uống, Mua sắm, Di chuyển để kiểm soát chi tiêu tự động.", en: "Set monthly limits per category to track spending automatically."))
                        .font(.system(size: 13))
                        .foregroundStyle(VelaColor.textSecondary)
                        .multilineTextAlignment(.center)
                    Button {
                        isShowingNewBudget = true
                    } label: {
                        Text(L10n.t("Tạo ngân sách", en: "Create budget"))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(VelaColor.primaryButtonText)
                            .padding(.horizontal, 22)
                            .frame(height: 42)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.primaryButtonFill))
                    }
                    .buttonStyle(VelaPressScaleStyle(scale: 0.97))
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
            }
        } else {
            VelaCard(padding: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.t("Tổng ngân sách", en: "Total budget"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                    VNDAmountText(amount: max(0, totalLimit - totalSpent), fontSize: 28, color: totalSpent > totalLimit ? VelaColor.overdue : VelaColor.textPrimary)
                    Text(L10n.t("Đã chi \(VNDFormatter.formatCompact(totalSpent)) / \(VNDFormatter.formatCompact(totalLimit))", en: "Spent \(VNDFormatter.formatCompact(totalSpent)) / \(VNDFormatter.formatCompact(totalLimit))"))
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                    VelaProgressTrack(progress: overallRatio, tint: totalSpent > totalLimit ? VelaColor.overdue : VelaColor.accent, height: 6)
                }
            }

            VelaGroupedCard {
                ForEach(Array(items.enumerated()), id: \.element.budget.id) { index, item in
                    Button {
                        editingBudget = item.budget
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                MonochromeIconWell(systemName: item.budget.category?.sfSymbol ?? "circle.grid.2x2")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.budget.category.map { L10n.categoryName($0.name) } ?? L10n.t("Khác", en: "Other"))
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(VelaColor.textPrimary)
                                    Text(item.usage.isExceeded
                                         ? L10n.t("Vượt \(VNDFormatter.formatCompact(abs(item.usage.remaining)))", en: "Over \(VNDFormatter.formatCompact(abs(item.usage.remaining)))")
                                         : L10n.t("Còn \(VNDFormatter.formatCompact(item.usage.remaining))", en: "\(VNDFormatter.formatCompact(item.usage.remaining)) left"))
                                        .font(.system(size: 13))
                                        .monospacedDigit()
                                        .foregroundStyle(item.usage.isExceeded ? VelaColor.overdue : (item.usage.isWarning ? VelaColor.caution : VelaColor.textSecondary))
                                }
                                Spacer()
                                Text("\(Int((item.usage.ratio * 100).rounded()))%")
                                    .font(.system(size: 14, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(item.usage.isExceeded ? VelaColor.overdue : VelaColor.textPrimary)
                            }
                            VelaProgressTrack(
                                progress: item.usage.ratio,
                                tint: item.usage.isExceeded ? VelaColor.overdue : (item.usage.isWarning ? VelaColor.caution : VelaColor.accent),
                                height: 5
                            )
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if index < items.count - 1 {
                        Divider().overlay(VelaColor.hairline).padding(.leading, 16)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var goalsTabContent: some View {
        if goals.isEmpty {
            VelaCard(padding: 24) {
                VStack(spacing: 10) {
                    Text(L10n.t("Chưa có quỹ mục tiêu", en: "No savings goals yet"))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(L10n.t("Tạo mục tiêu tiết kiệm du lịch, mua đồ hoặc quỹ dự phòng.", en: "Create goals for travel, big purchases, or an emergency fund."))
                        .font(.system(size: 13))
                        .foregroundStyle(VelaColor.textSecondary)
                        .multilineTextAlignment(.center)
                    Button {
                        isShowingNewGoal = true
                    } label: {
                        Text(L10n.t("Tạo mục tiêu", en: "Create goal"))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(VelaColor.primaryButtonText)
                            .padding(.horizontal, 22)
                            .frame(height: 42)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.primaryButtonFill))
                    }
                    .buttonStyle(VelaPressScaleStyle(scale: 0.97))
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
            }
        } else {
            VelaGroupedCard {
                ForEach(Array(goals.enumerated()), id: \.element.id) { index, goal in
                    let saved = goal.totalSaved
                    let ratio = goal.targetAmount > 0 ? min(1.0, Double(saved) / Double(goal.targetAmount)) : 0
                    let pct = Int((ratio * 100.0).rounded())

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            Button {
                                selectedGoalDetail = goal
                            } label: {
                                HStack(spacing: 12) {
                                    MonochromeIconWell(systemName: goal.sfSymbol)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(goal.name)
                                                .font(.system(size: 15, weight: .medium))
                                                .foregroundStyle(VelaColor.textPrimary)
                                            Text("\(pct)%")
                                                .font(.system(size: 13, weight: .semibold))
                                                .monospacedDigit()
                                                .foregroundStyle(index == 0 ? VelaColor.accent : VelaColor.textSecondary)
                                        }
                                        Text("\(VNDFormatter.formatCompact(saved)) / \(VNDFormatter.formatCompact(goal.targetAmount))")
                                            .font(.system(size: 13))
                                            .monospacedDigit()
                                            .foregroundStyle(VelaColor.textSecondary)
                                    }
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                depositGoal = goal
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(VelaColor.textPrimary)
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(VelaColor.secondarySurface))
                                    .overlay(Circle().strokeBorder(VelaColor.hairline, lineWidth: 1))
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L10n.t("Nạp thêm vào \(goal.name)", en: "Deposit into \(goal.name)"))
                        }
                        VelaProgressTrack(progress: ratio, tint: index == 0 ? VelaColor.accent : VelaColor.chartStep2, height: 5)
                    }
                    .padding(.leading, 16)
                    .padding(.trailing, 8)
                    .padding(.vertical, 14)

                    if index < goals.count - 1 {
                        Divider().overlay(VelaColor.hairline).padding(.leading, 16)
                    }
                }
            }
        }
    }

    private func computeCategoryBreakdown(in period: BudgetPeriod) -> [(rawName: String, displayName: String, amount: Int64, percent: Int, isOtherGroup: Bool)] {
        let expenses = transactions.filter { period.contains($0.date) && $0.type == .expense }
        let total = expenses.reduce(Int64(0)) { $0 + $1.amount }
        guard total > 0 else { return [] }

        var buckets: [String: Int64] = [:]
        for tx in expenses {
            buckets[tx.category?.name ?? "Khác", default: 0] += tx.amount
        }

        let sorted = buckets.sorted(by: { $0.value > $1.value })
        let topFour = Array(sorted.prefix(4))
        let rest = sorted.dropFirst(4).reduce(Int64(0)) { $0 + $1.value }

        var rows = topFour.map { (rawName: $0.key, amount: $0.value, isOther: false) }
        if rest > 0 { rows.append((rawName: "Khác", amount: rest, isOther: true)) }

        return rows.map { row in
            let pct = Int(((Double(row.amount) / Double(total)) * 100.0).rounded())
            let display = row.isOther
                ? L10n.t("Khác", en: "Other")
                : (row.rawName == "Hóa đơn & Nhà cửa" ? L10n.t("Nhà & HĐ", en: "Bills & Home") : L10n.categoryName(row.rawName))
            return (row.rawName, display, row.amount, pct, row.isOther)
        }
    }

    private func sparseAxisDates(for period: BudgetPeriod) -> [Date] {
        let start = period.start
        let mid = Calendar.current.date(byAdding: .day, value: period.totalDays / 2, to: start) ?? start
        let end = Calendar.current.date(byAdding: .day, value: -1, to: period.endExclusive) ?? start
        return [start, mid, end]
    }

    private func paceBadge(for pace: BurnPace) -> (label: String, tint: Color, soft: Color) {
        switch pace {
        case .good: return (L10n.t("Nhịp tốt", en: "On track"), VelaColor.positive, VelaColor.positiveSoft)
        case .fast: return (L10n.t("Hơi nhanh", en: "Fast pace"), VelaColor.caution, VelaColor.cautionSoft)
        case .risk: return (L10n.t("Cảnh báo", en: "At risk"), VelaColor.overdue, VelaColor.overdueSoft)
        }
    }
}
