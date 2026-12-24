import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]
    @Query(sort: \Bill.nextDueDate, order: .forward) private var bills: [Bill]
    @Query private var budgets: [CategoryBudget]
    @Query private var goals: [SavingsGoal]
    @Query private var contributions: [SavingsContribution]
    @Query private var settingsList: [BudgetSettings]

    @Binding var selectedMonth: Date
    let onOpenSettings: () -> Void
    let onOpenQuickAdd: (TransactionType) -> Void
    let onSwitchTab: (VelaTab) -> Void
    let onSelectBill: (Bill) -> Void
    let onSelectWallet: (Wallet) -> Void

    @State private var isBalanceHidden: Bool = false
    @State private var didHydratePrivacy = false
    @State private var selectedTransaction: Transaction?
    @State private var isShowingWalletForm = false

    var body: some View {
        let settings = settingsList.first ?? BudgetSettings()
        let activeWallets = wallets.filter { !$0.isArchived }
        let totalBal = WalletEngine.totalBalance(
            wallets: activeWallets,
            transactions: transactions,
            contributions: contributions
        )
        let period = BudgetPeriod.current(for: selectedMonth, startDay: settings.periodStartDay)
        let snapshot = CashflowEngine.snapshot(
            now: Date(),
            settings: settings,
            transactions: transactions,
            bills: bills,
            goals: goals
        )
        let monthIncome = transactions
            .filter { period.contains($0.date) && $0.type == .income }
            .reduce(Int64(0)) { $0 + $1.amount }
        let monthExpense = transactions
            .filter { period.contains($0.date) && $0.type == .expense }
            .reduce(Int64(0)) { $0 + $1.amount }

        let upcomingBills = computeUpcomingBills(
            now: Date(),
            period: snapshot.period,
            dueSoonWindowDays: settings.dueSoonWindowDays
        )
        let topBudgets = budgets.prefix(3).map { budget in
            (budget: budget, usage: WalletEngine.budgetUsage(for: budget, in: period, transactions: transactions))
        }
        let recentTransactions = Array(transactions.prefix(4))

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                let isCurrentMonth = Calendar.current.isDate(selectedMonth, equalTo: Date(), toGranularity: .month)
                let avgDaily = monthExpense / Int64(max(1, period.totalDays))
                headerBar
                heroBalanceCard(
                    totalBalance: totalBal,
                    monthIncome: monthIncome,
                    monthExpense: monthExpense,
                    safeToday: snapshot.safeToSpendToday,
                    avgDailyExpense: avgDaily,
                    isCurrentMonth: isCurrentMonth,
                    isOverBudget: snapshot.isOverPeriodBudget
                )
                quickActionsRow
                walletsStrip(wallets: activeWallets)

                if transactions.isEmpty && bills.isEmpty {
                    demoDataBanner
                }

                if !topBudgets.isEmpty {
                    budgetsPreviewSection(items: topBudgets)
                }

                if !upcomingBills.isEmpty {
                    upcomingBillsSection(items: upcomingBills, settings: settings)
                }

                if !recentTransactions.isEmpty {
                    recentTransactionsSection(items: recentTransactions)
                }
            }
            .padding(.horizontal, VelaSpacing.screenMargin)
            .padding(.top, 10)
            .padding(.bottom, VelaSpacing.tabBarClearance)
        }
        .background(VelaColor.canvas.ignoresSafeArea())
        .sheet(item: $selectedTransaction) { tx in
            TransactionDetailSheet(transaction: tx)
                .presentationDetents([.large])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(isPresented: $isShowingWalletForm) {
            WalletFormSheet()
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
        .onAppear {
            if !didHydratePrivacy {
                didHydratePrivacy = true
                isBalanceHidden = settingsList.first?.hideBalancesByDefault ?? false
            }
        }
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            Text("Vela")
                .font(.system(size: 26, weight: .semibold))
                .tracking(-0.6)
                .foregroundStyle(VelaColor.textPrimary)

            Spacer()

            VelaMonthSwitcher(selectedMonth: $selectedMonth)

            GlassCircleButton(
                systemName: "gearshape",
                accessibilityLabel: "Cài đặt",
                size: 40,
                action: onOpenSettings
            )
        }
    }

    private func heroBalanceCard(
        totalBalance: Int64,
        monthIncome: Int64,
        monthExpense: Int64,
        safeToday: Int64,
        avgDailyExpense: Int64,
        isCurrentMonth: Bool,
        isOverBudget: Bool
    ) -> some View {
        VelaGlassHeroCard(radius: VelaRadius.hero, padding: 22) {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Tổng số dư")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)

                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        withAnimation(reduceMotion ? nil : VelaMotion.snappy) {
                            isBalanceHidden.toggle()
                        }
                    } label: {
                        Image(systemName: isBalanceHidden ? "eye.slash" : "eye")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(VelaColor.textSecondary)
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 28, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(VelaPressScaleStyle(scale: 0.90))
                    .accessibilityLabel(isBalanceHidden ? "Hiện số dư" : "Ẩn số dư")

                    Spacer()

                    if isCurrentMonth {
                        StatusPill(
                            text: isOverBudget ? "Vượt hạn mức" : "Hôm nay \(VNDFormatter.formatCompact(safeToday))",
                            tint: isOverBudget ? VelaColor.overdue : VelaColor.accent,
                            background: isOverBudget ? VelaColor.overdueSoft : VelaColor.accent.opacity(0.14),
                            showDot: true
                        )
                    } else {
                        StatusPill(
                            text: "TB \(VNDFormatter.formatCompact(avgDailyExpense))/ngày",
                            tint: VelaColor.textSecondary,
                            background: VelaColor.secondarySurface,
                            showDot: false
                        )
                    }
                }

                if isBalanceHidden {
                    Text("••••••• ₫")
                        .font(.system(size: 38, weight: .semibold))
                        .foregroundStyle(VelaColor.textPrimary)
                        .tracking(2)
                } else {
                    VNDAmountText(
                        amount: totalBalance,
                        fontSize: 38,
                        weight: .semibold,
                        color: totalBalance < 0 ? VelaColor.overdue : VelaColor.textPrimary
                    )
                }

                Divider()
                    .overlay(VelaColor.hairline)

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.down.left")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(VelaColor.positive)
                            Text("Thu tháng")
                                .font(.system(size: 12))
                                .foregroundStyle(VelaColor.textSecondary)
                        }
                        Text(isBalanceHidden ? "••••" : "+\(VNDFormatter.formatCompact(monthIncome))")
                            .font(.system(size: 15, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.positive)
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : VelaMotion.numeric, value: monthIncome)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Rectangle()
                        .fill(VelaColor.hairline)
                        .frame(width: 1, height: 32)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(VelaColor.textSecondary)
                            Text("Chi tháng")
                                .font(.system(size: 12))
                                .foregroundStyle(VelaColor.textSecondary)
                        }
                        Text(isBalanceHidden ? "••••" : "-\(VNDFormatter.formatCompact(monthExpense))")
                            .font(.system(size: 15, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : VelaMotion.numeric, value: monthExpense)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Rectangle()
                        .fill(VelaColor.hairline)
                        .frame(width: 1, height: 32)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Chênh lệch")
                            .font(.system(size: 12))
                            .foregroundStyle(VelaColor.textSecondary)
                        let net = monthIncome - monthExpense
                        Text(isBalanceHidden ? "••••" : "\(net > 0 ? "+" : "")\(VNDFormatter.formatCompact(net))")
                            .font(.system(size: 15, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(net >= 0 ? VelaColor.textPrimary : VelaColor.overdue)
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : VelaMotion.numeric, value: net)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var quickActionsRow: some View {
        HStack(spacing: 10) {
            quickActionButton(title: "Chi tiêu", symbol: "minus.circle") {
                onOpenQuickAdd(.expense)
            }
            quickActionButton(title: "Thu nhập", symbol: "plus.circle") {
                onOpenQuickAdd(.income)
            }
            quickActionButton(title: "Chuyển ví", symbol: "arrow.left.arrow.right") {
                onOpenQuickAdd(.transfer)
            }
        }
    }

    private func quickActionButton(title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(VelaColor.accent)
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .velaLiquidGlass(in: Capsule())
        }
        .buttonStyle(VelaPressScaleStyle(scale: 0.96))
    }

    private func walletsStrip(wallets: [Wallet]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Ví của tôi")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)
                Spacer()
                Button {
                    isShowingWalletForm = true
                } label: {
                    Text("+ Thêm ví")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.accent)
                }
                .buttonStyle(.plain)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(wallets) { wallet in
                        let bal = WalletEngine.balance(
                            of: wallet,
                            transactions: transactions,
                            contributions: contributions
                        )
                        Button {
                            onSelectWallet(wallet)
                        } label: {
                            VelaCard(radius: 16, padding: 14) {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack(spacing: 8) {
                                        MonochromeIconWell(systemName: wallet.sfSymbol, size: 30, iconSize: 13)
                                        Text(wallet.name)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(VelaColor.textSecondary)
                                            .lineLimit(1)
                                        Spacer(minLength: 2)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(VelaColor.textTertiary)
                                    }
                                    Text(isBalanceHidden ? "••••• ₫" : VNDFormatter.format(bal))
                                        .font(.system(size: 16, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(bal < 0 ? VelaColor.overdue : VelaColor.textPrimary)
                                        .lineLimit(1)
                                }
                            }
                            .frame(minWidth: 162)
                        }
                        .buttonStyle(VelaPressScaleStyle(scale: 0.96))
                        .velaHorizontalCardMotion()
                    }
                }
            }
        }
    }

    private var demoDataBanner: some View {
        VelaCard(padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Bắt đầu nhanh với Vela")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(VelaColor.textPrimary)
                Text("Chạm nút + ở giữa để ghi giao dịch đầu tiên, hoặc nạp dữ liệu mẫu để khám phá đầy đủ biểu đồ, lịch chi tiêu và ngân sách.")
                    .font(.system(size: 13))
                    .foregroundStyle(VelaColor.textSecondary)
                Button {
                    SampleDataSeeder.seedDemoData(into: modelContext)
                } label: {
                    Text("Nạp dữ liệu mẫu")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(VelaColor.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Capsule().fill(VelaColor.accent))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func budgetsPreviewSection(items: [(budget: CategoryBudget, usage: BudgetUsage)]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Ngân sách tháng")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)
                Spacer()
                Button {
                    onSwitchTab(.insights)
                } label: {
                    Text("Chi tiết")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.accent)
                }
                .buttonStyle(.plain)
            }

            VelaGroupedCard {
                ForEach(Array(items.enumerated()), id: \.element.budget.id) { index, item in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            HStack(spacing: 8) {
                                Image(systemName: item.budget.category?.sfSymbol ?? "circle.grid.2x2")
                                    .font(.system(size: 13))
                                    .foregroundStyle(VelaColor.textSecondary)
                                Text(item.budget.category?.name ?? "Khác")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(VelaColor.textPrimary)
                            }
                            Spacer()
                            Text("\(VNDFormatter.formatCompact(item.usage.spent)) / \(VNDFormatter.formatCompact(item.budget.monthlyLimit))")
                                .font(.system(size: 13))
                                .monospacedDigit()
                                .foregroundStyle(item.usage.isExceeded ? VelaColor.overdue : VelaColor.textSecondary)
                        }
                        VelaProgressTrack(
                            progress: item.usage.ratio,
                            tint: item.usage.isExceeded ? VelaColor.overdue : (item.usage.isWarning ? VelaColor.caution : VelaColor.accent),
                            height: 5
                        )
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)

                    if index < items.count - 1 {
                        Divider().overlay(VelaColor.hairline).padding(.leading, 16)
                    }
                }
            }
        }
    }

    private func computeUpcomingBills(
        now: Date,
        period: BudgetPeriod,
        dueSoonWindowDays: Int
    ) -> [(bill: Bill, info: BillSnapshot)] {
        bills.compactMap { bill in
            guard bill.isActiveForBilling else { return nil }
            let info = CashflowEngine.billStatus(
                for: bill,
                in: period,
                now: now,
                dueSoonWindowDays: dueSoonWindowDays
            )
            guard info.status == .overdue || info.status == .dueSoon || info.status == .upcoming else {
                return nil
            }
            return (bill, info)
        }
        .prefix(2)
        .map { $0 }
    }

    private func upcomingBillsSection(items: [(bill: Bill, info: BillSnapshot)], settings: BudgetSettings) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Hóa đơn sắp đóng")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)
                Spacer()
                Button {
                    onSwitchTab(.bills)
                } label: {
                    Text("Tất cả")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.accent)
                }
                .buttonStyle(.plain)
            }

            VelaGroupedCard {
                ForEach(Array(items.enumerated()), id: \.element.bill.id) { index, item in
                    Button {
                        onSelectBill(item.bill)
                    } label: {
                        HStack(spacing: 12) {
                            MonochromeIconWell(systemName: item.bill.sfSymbol ?? item.bill.category?.sfSymbol ?? "doc.text")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.bill.name)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(VelaColor.textPrimary)
                                    .lineLimit(1)
                                Text(dueLabel(for: item.bill, info: item.info))
                                    .font(.system(size: 13))
                                    .monospacedDigit()
                                    .foregroundStyle(item.info.status == .overdue ? VelaColor.overdue : (item.info.status == .dueSoon ? VelaColor.caution : VelaColor.textSecondary))
                            }
                            Spacer(minLength: 8)
                            Text(VNDFormatter.format(item.bill.userShareAmountVND(usdRate: settings.usdToVndRate, fxFeePercent: settings.foreignCardFeePercent)))
                                .font(.system(size: 15, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textPrimary)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(VelaColor.textTertiary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if index < items.count - 1 {
                        Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                    }
                }
            }
        }
    }

    private func recentTransactionsSection(items: [Transaction]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Gần đây")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)
                Spacer()
                Button {
                    onSwitchTab(.activity)
                } label: {
                    Text("Xem sổ")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.accent)
                }
                .buttonStyle(.plain)
            }

            VelaGroupedCard {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, tx in
                    Button {
                        selectedTransaction = tx
                    } label: {
                        TransactionRowView(transaction: tx, hideAmount: isBalanceHidden)
                    }
                    .buttonStyle(.plain)

                    if index < items.count - 1 {
                        Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                    }
                }
            }
        }
    }

    private func dueLabel(for bill: Bill, info: BillSnapshot) -> String {
        if bill.subscriptionState == .trial {
            if info.daysUntilDue < 0 { return "Hết thử \(abs(info.daysUntilDue)) ngày" }
            return info.daysUntilDue == 0 ? "Hết thử hôm nay" : "Hết thử · \(info.daysUntilDue) ngày"
        }
        switch info.status {
        case .overdue: return "Quá hạn \(abs(info.daysUntilDue)) ngày"
        case .dueSoon, .upcoming: return info.daysUntilDue == 0 ? "Hôm nay" : "Còn \(info.daysUntilDue) ngày"
        case .paid: return "Đã đóng"
        case .completed: return "Hoàn tất"
        }
    }
}

struct TransactionRowView: View {
    let transaction: Transaction
    var hideAmount: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            let iconName = transaction.type == .transfer
                ? "arrow.left.arrow.right"
                : (transaction.category?.sfSymbol ?? "circle.grid.2x2")
            MonochromeIconWell(systemName: iconName)

            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.note)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)

                if transaction.type == .transfer {
                    let from = transaction.wallet?.name ?? "Ví nguồn"
                    let to = transaction.destinationWallet?.name ?? "Ví đích"
                    Text("\(from) → \(to)")
                        .font(.system(size: 13))
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                } else if transaction.linkedBillID != nil {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(VelaColor.positive)
                        Text("Hóa đơn · \(transaction.wallet?.name ?? transaction.paymentMethod.shortLabel)")
                            .font(.system(size: 13))
                            .foregroundStyle(VelaColor.textSecondary)
                            .lineLimit(1)
                    }
                } else {
                    Text(transaction.wallet?.name ?? transaction.paymentMethod.shortLabel)
                        .font(.system(size: 13))
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if hideAmount {
                Text("•••••")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(VelaColor.textSecondary)
            } else {
                let text: String = {
                    switch transaction.type {
                    case .income: return VNDFormatter.format(transaction.amount, showPlus: true)
                    case .expense: return VNDFormatter.format(-transaction.amount)
                    case .transfer: return VNDFormatter.format(transaction.amount)
                    }
                }()
                let color: Color = {
                    switch transaction.type {
                    case .income: return VelaColor.positive
                    case .expense: return VelaColor.textPrimary
                    case .transfer: return VelaColor.textSecondary
                    }
                }()
                Text(text)
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(color)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}
