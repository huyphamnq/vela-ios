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
            VStack(alignment: .leading, spacing: VelaSpacing.sectionGap) {
                let isCurrentMonth = Calendar.current.isDate(selectedMonth, equalTo: Date(), toGranularity: .month)
                let avgDaily = monthExpense / Int64(max(1, period.totalDays))
                let periodSourceAmount: Int64 = isCurrentMonth
                    ? snapshot.sourceAmount
                    : (settings.sourceMode == .fixedBudget ? settings.monthlyBudgetAmount : monthIncome)
                let spentRatio: Double = periodSourceAmount > 0
                    ? min(1.0, Double(monthExpense) / Double(periodSourceAmount))
                    : (monthExpense > 0 ? 1.0 : 0.0)
                headerBar
                heroBalanceSection(totalBalance: totalBal)
                cashflowSummaryCard(
                    monthIncome: monthIncome,
                    monthExpense: monthExpense,
                    safeToday: snapshot.safeToSpendToday,
                    avgDailyExpense: avgDaily,
                    spentRatio: spentRatio,
                    isCurrentMonth: isCurrentMonth,
                    isOverBudget: snapshot.isOverPeriodBudget
                )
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
                .font(.system(size: 28, weight: .semibold))
                .tracking(-0.6)
                .foregroundStyle(VelaColor.textPrimary)

            Spacer()

            VelaMonthSwitcher(selectedMonth: $selectedMonth)

            GlassCircleButton(
                systemName: "gearshape",
                accessibilityLabel: L10n.t("Cài đặt", en: "Settings"),
                size: 40,
                action: onOpenSettings
            )
        }
    }

    private func heroBalanceSection(totalBalance: Int64) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(L10n.t("Tổng số dư", en: "Total Balance"))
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
                        .frame(width: 44, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(VelaPressScaleStyle(scale: 0.92))
                .accessibilityLabel(isBalanceHidden ? L10n.t("Hiện số dư", en: "Show balance") : L10n.t("Ẩn số dư", en: "Hide balance"))
                .padding(.leading, -8)

                Spacer()
            }

            if isBalanceHidden {
                Text("••••••• ₫")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(VelaColor.textPrimary)
                    .tracking(2)
            } else {
                VNDAmountText(
                    amount: totalBalance,
                    fontSize: 40,
                    weight: .semibold,
                    color: totalBalance < 0 ? VelaColor.overdue : VelaColor.textPrimary
                )
            }
        }
        .padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func cashflowSummaryCard(
        monthIncome: Int64,
        monthExpense: Int64,
        safeToday: Int64,
        avgDailyExpense: Int64,
        spentRatio: Double,
        isCurrentMonth: Bool,
        isOverBudget: Bool
    ) -> some View {
        VelaCard(radius: VelaRadius.card, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(isCurrentMonth ? L10n.t("Chi an toàn hôm nay", en: "Safe to spend today") : L10n.t("Trung bình mỗi ngày", en: "Daily average"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer()
                    if isCurrentMonth {
                        Text(isOverBudget ? L10n.t("Vượt hạn mức", en: "Over budget") : VNDFormatter.format(safeToday))
                            .font(.system(size: 15, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(isOverBudget ? VelaColor.overdue : VelaColor.textPrimary)
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : VelaMotion.numeric, value: safeToday)
                    } else {
                        Text(VNDFormatter.format(avgDailyExpense))
                            .font(.system(size: 15, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : VelaMotion.numeric, value: avgDailyExpense)
                    }
                }

                VelaProgressTrack(
                    progress: spentRatio,
                    tint: isOverBudget ? VelaColor.overdue : VelaColor.accent,
                    height: 5
                )

                Divider()
                    .overlay(VelaColor.hairline)

                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t("Thu tháng", en: "Income"))
                            .font(.system(size: 12))
                            .foregroundStyle(VelaColor.textSecondary)
                        Text(isBalanceHidden ? "••••" : "+\(VNDFormatter.formatCompact(monthIncome))")
                            .font(.system(size: 16, weight: .semibold))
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
                        Text(L10n.t("Chi tháng", en: "Expenses"))
                            .font(.system(size: 12))
                            .foregroundStyle(VelaColor.textSecondary)
                        Text(isBalanceHidden ? "••••" : "-\(VNDFormatter.formatCompact(monthExpense))")
                            .font(.system(size: 16, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : VelaMotion.numeric, value: monthExpense)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func walletsStrip(wallets: [Wallet]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VelaSectionHeader(title: L10n.t("Ví của tôi", en: "My Wallets"), actionTitle: L10n.t("Thêm ví", en: "Add wallet")) {
                isShowingWalletForm = true
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(wallets) { wallet in
                        let bal = WalletEngine.balance(
                            of: wallet,
                            transactions: transactions,
                            contributions: contributions
                        )
                        Button {
                            onSelectWallet(wallet)
                        } label: {
                            VelaCard(radius: 14, padding: 14) {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack(spacing: 8) {
                                        MonochromeIconWell(systemName: wallet.sfSymbol, size: 30, iconSize: 13)
                                        Text(L10n.walletDisplayName(wallet.name))
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(VelaColor.textSecondary)
                                            .lineLimit(1)
                                    }
                                    Text(isBalanceHidden ? "••••• ₫" : VNDFormatter.format(bal))
                                        .font(.system(size: 16, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(bal < 0 ? VelaColor.overdue : VelaColor.textPrimary)
                                        .lineLimit(1)
                                }
                            }
                            .frame(minWidth: 152)
                        }
                        .buttonStyle(VelaPressScaleStyle(scale: 0.97))
                        .velaHorizontalCardMotion()
                    }
                }
            }
        }
    }

    private var demoDataBanner: some View {
        VelaCard(padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.t("Bắt đầu nhanh với Vela", en: "Get started with Vela"))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(VelaColor.textPrimary)
                Text(L10n.t("Chạm nút + ở góc dưới để ghi giao dịch đầu tiên, hoặc nạp dữ liệu mẫu để khám phá đầy đủ biểu đồ và ngân sách.", en: "Tap + below to log your first transaction, or load sample data to explore charts and budgets."))
                    .font(.system(size: 13))
                    .foregroundStyle(VelaColor.textSecondary)
                Button {
                    SampleDataSeeder.seedDemoData(into: modelContext)
                } label: {
                    Text(L10n.t("Nạp dữ liệu mẫu", en: "Load sample data"))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(VelaColor.primaryButtonText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.primaryButtonFill))
                }
                .buttonStyle(VelaPressScaleStyle(scale: 0.98))

                Button {
                    onOpenQuickAdd(.expense)
                } label: {
                    Text(L10n.t("Ghi giao dịch đầu tiên", en: "Log first transaction"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(VelaColor.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func budgetsPreviewSection(items: [(budget: CategoryBudget, usage: BudgetUsage)]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VelaSectionHeader(title: L10n.t("Ngân sách tháng", en: "Monthly Budgets"), actionTitle: L10n.t("Chi tiết", en: "Details")) {
                onSwitchTab(.insights)
            }

            VelaGroupedCard {
                ForEach(Array(items.enumerated()), id: \.element.budget.id) { index, item in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            HStack(spacing: 8) {
                                Image(systemName: item.budget.category?.sfSymbol ?? "circle.grid.2x2")
                                    .font(.system(size: 13))
                                    .foregroundStyle(VelaColor.textSecondary)
                                Text(item.budget.category.map { L10n.categoryName($0.name) } ?? L10n.t("Khác", en: "Other"))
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
                    .padding(.vertical, 12)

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
            VelaSectionHeader(title: L10n.t("Hóa đơn sắp đóng", en: "Upcoming Bills"), actionTitle: L10n.t("Tất cả", en: "See all")) {
                onSwitchTab(.bills)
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
                        .padding(.vertical, 12)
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
            VelaSectionHeader(title: L10n.t("Gần đây", en: "Recent"), actionTitle: L10n.t("Xem sổ", en: "View all")) {
                onSwitchTab(.activity)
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
            if info.daysUntilDue < 0 { return L10n.t("Hết thử \(abs(info.daysUntilDue)) ngày", en: "Trial ended \(abs(info.daysUntilDue))d ago") }
            return info.daysUntilDue == 0 ? L10n.t("Hết thử hôm nay", en: "Trial ends today") : L10n.t("Hết thử · \(info.daysUntilDue) ngày", en: "Trial ends · \(info.daysUntilDue)d")
        }
        switch info.status {
        case .overdue: return L10n.t("Quá hạn \(abs(info.daysUntilDue)) ngày", en: "Overdue \(abs(info.daysUntilDue))d")
        case .dueSoon, .upcoming: return info.daysUntilDue == 0 ? L10n.t("Hôm nay", en: "Today") : L10n.t("Còn \(info.daysUntilDue) ngày", en: "In \(info.daysUntilDue)d")
        case .paid: return L10n.t("Đã đóng", en: "Paid")
        case .completed: return L10n.t("Hoàn tất", en: "Completed")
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
                    let from = transaction.wallet.map { L10n.walletDisplayName($0.name) } ?? L10n.t("Ví nguồn", en: "Source")
                    let to = transaction.destinationWallet.map { L10n.walletDisplayName($0.name) } ?? L10n.t("Ví đích", en: "Destination")
                    Text("\(from) → \(to)")
                        .font(.system(size: 13))
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                } else if transaction.linkedBillID != nil {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(VelaColor.positive)
                        let method = transaction.wallet.map { L10n.walletDisplayName($0.name) } ?? transaction.paymentMethod.shortLabel
                        Text(L10n.t("Hóa đơn · \(method)", en: "Bill · \(method)"))
                            .font(.system(size: 13))
                            .foregroundStyle(VelaColor.textSecondary)
                            .lineLimit(1)
                    }
                } else {
                    Text(transaction.wallet.map { L10n.walletDisplayName($0.name) } ?? transaction.paymentMethod.shortLabel)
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
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}
