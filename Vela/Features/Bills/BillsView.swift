import SwiftData
import SwiftUI

enum BillsSectionMode: String, CaseIterable, Identifiable {
    case bills
    case subscriptions
    case debts

    var id: String { rawValue }
    var title: String {
        switch self {
        case .bills: return L10n.t("Hóa đơn", en: "Bills")
        case .subscriptions: return L10n.t("Đăng ký", en: "Subscriptions")
        case .debts: return L10n.t("Sổ nợ", en: "Debts")
        }
    }
}

enum BillFilter: String, CaseIterable, Identifiable {
    case upcoming
    case paid
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .upcoming: return L10n.t("Sắp đóng", en: "Upcoming")
        case .paid: return L10n.t("Đã đóng", en: "Paid")
        case .all: return L10n.t("Tất cả", en: "All")
        }
    }
}

struct BillsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Bill.nextDueDate, order: .forward) private var bills: [Bill]
    @Query(sort: \DebtRecord.createdAt, order: .reverse) private var debts: [DebtRecord]
    @Query private var settingsList: [BudgetSettings]

    @State private var sectionMode: BillsSectionMode = .bills
    @State private var filter: BillFilter = .upcoming
    @State private var isShowingNewBill = false
    @State private var newBillInitialKind: BillKind = .utility
    @State private var isShowingNewDebt = false
    @State private var editingBill: Bill?
    @State private var payingBill: Bill?
    @State private var editingDebt: DebtRecord?
    @State private var settlingDebt: DebtRecord?

    var body: some View {
        let now = Date()
        let settings = settingsList.first ?? BudgetSettings()
        let period = BudgetPeriod.current(for: now, startDay: settings.periodStartDay)

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text(sectionMode.title)
                        .font(.system(size: 28, weight: .semibold))
                        .tracking(-0.6)
                        .foregroundStyle(VelaColor.textPrimary)
                    Spacer()
                    GlassCircleButton(
                        systemName: "plus",
                        accessibilityLabel: addAccessibilityLabel
                    ) {
                        switch sectionMode {
                        case .bills:
                            newBillInitialKind = .utility
                            isShowingNewBill = true
                        case .subscriptions:
                            newBillInitialKind = .subscription
                            isShowingNewBill = true
                        case .debts:
                            isShowingNewDebt = true
                        }
                    }
                }

                // Top Liquid Glass switcher: Hóa đơn | Đăng ký | Sổ nợ
                VelaSegmentedPill(items: BillsSectionMode.allCases, selection: $sectionMode, title: \.title)

                switch sectionMode {
                case .bills:
                    billsContent(now: now, settings: settings, period: period)
                case .subscriptions:
                    subscriptionsContent(now: now, settings: settings, period: period)
                case .debts:
                    debtsContent
                }
            }
            .padding(.horizontal, VelaSpacing.screenMargin)
            .padding(.top, 10)
            .padding(.bottom, VelaSpacing.tabBarClearance)
        }
        .background(VelaColor.canvas.ignoresSafeArea())
        .sheet(isPresented: $isShowingNewBill) {
            BillFormSheet(initialKind: newBillInitialKind)
                .presentationDetents([.large])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(item: $editingBill) { bill in
            BillFormSheet(editingBill: bill)
                .presentationDetents([.large])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(item: $payingBill) { bill in
            PayBillSheet(bill: bill)
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(isPresented: $isShowingNewDebt) {
            DebtFormSheet()
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(item: $editingDebt) { debt in
            DebtFormSheet(editingDebt: debt)
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
        .sheet(item: $settlingDebt) { debt in
            SettleDebtSheet(debt: debt)
                .presentationDetents([.medium])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
    }

    private var addAccessibilityLabel: String {
        switch sectionMode {
        case .bills: return L10n.t("Thêm hóa đơn", en: "Add bill")
        case .subscriptions: return L10n.t("Thêm gói đăng ký", en: "Add subscription")
        case .debts: return L10n.t("Thêm khoản nợ", en: "Add debt")
        }
    }

    @ViewBuilder
    private func billsContent(now: Date, settings: BudgetSettings, period: BudgetPeriod) -> some View {
        let activeItems: [(bill: Bill, info: BillSnapshot)] = bills.compactMap { bill in
            guard bill.kind == .utility && bill.isActiveForBilling else { return nil }
            let info = CashflowEngine.billStatus(for: bill, in: period, now: now, dueSoonWindowDays: settings.dueSoonWindowDays)
            guard info.status == .overdue || info.status == .dueSoon || info.status == .upcoming else { return nil }
            return (bill, info)
        }
        let dueThisPeriod = activeItems.filter { $0.bill.nextDueDate < period.endExclusive }
        let dueLater = activeItems.filter { $0.bill.nextDueDate >= period.endExclusive }
        let paidThisPeriod = computePaidPayments(in: period, kind: .utility)
        let remainingTotal = dueThisPeriod.reduce(Int64(0)) {
            $0 + $1.bill.userShareAmountVND(usdRate: settings.usdToVndRate, fxFeePercent: settings.foreignCardFeePercent)
        }
        let totalCount = paidThisPeriod.count + dueThisPeriod.count
        let progress = totalCount > 0 ? Double(paidThisPeriod.count) / Double(totalCount) : 0

        VelaCard(padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.t("Còn lại kỳ này", en: "Remaining this period"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer()
                    Text(L10n.t("\(paidThisPeriod.count)/\(max(totalCount, paidThisPeriod.count)) đã đóng", en: "\(paidThisPeriod.count)/\(max(totalCount, paidThisPeriod.count)) paid"))
                        .font(.system(size: 12, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(VelaColor.secondarySurface))
                }
                VNDAmountText(amount: remainingTotal, fontSize: 28)
                VelaProgressTrack(progress: progress, tint: VelaColor.accent, height: 5)
            }
        }

        HStack(spacing: 8) {
            ForEach(BillFilter.allCases) { item in
                let isSelected = filter == item
                Button {
                    if reduceMotion { filter = item } else { withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) { filter = item } }
                } label: {
                    Text(item.title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(isSelected ? VelaColor.primaryButtonText : VelaColor.textSecondary)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(RoundedRectangle(cornerRadius: VelaRadius.control, style: .continuous).fill(isSelected ? VelaColor.primaryButtonFill : VelaColor.card))
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }

        if filter == .upcoming || filter == .all {
            unpaidSection(title: L10n.t("Sắp đóng", en: "Upcoming"), items: dueThisPeriod, settings: settings, emptyText: L10n.t("Không có hóa đơn sắp đến hạn", en: "No upcoming bills"))
            if !dueLater.isEmpty {
                unpaidSection(title: L10n.t("Kỳ sau", en: "Next period"), items: dueLater, settings: settings, emptyText: nil)
            }
        }
        if filter == .paid || filter == .all {
            paidSection(items: paidThisPeriod)
        }
    }

    @ViewBuilder
    private func subscriptionsContent(now: Date, settings: BudgetSettings, period: BudgetPeriod) -> some View {
        let summary = CashflowEngine.subscriptionSummary(bills: bills, settings: settings)
        let allSubs = bills.filter { $0.kind == .subscription && !$0.isCompleted }
        let trialSubs = allSubs
            .filter { $0.subscriptionState == .trial }
            .sorted(by: { ($0.trialEndDate ?? $0.nextDueDate) < ($1.trialEndDate ?? $1.nextDueDate) })
        let activeSubs = allSubs
            .filter { $0.subscriptionState == .active }
            .sorted(by: { $0.nextDueDate < $1.nextDueDate })
        let inactiveSubs = allSubs
            .filter { $0.subscriptionState == .paused || $0.subscriptionState == .cancelled }
            .sorted(by: { $0.name < $1.name })

        VelaCard(radius: VelaRadius.card, padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.t("Chi phí đăng ký / tháng", en: "Monthly subscriptions"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer()
                    Text(L10n.t("\(summary.activeCount) đang dùng", en: "\(summary.activeCount) active"))
                        .font(.system(size: 12, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(VelaColor.secondarySurface))
                }

                VNDAmountText(amount: summary.monthlyTotalVND, fontSize: 30)

                HStack(spacing: 8) {
                    Text(L10n.t("≈ \(VNDFormatter.format(summary.yearlyTotalVND)) / năm", en: "≈ \(VNDFormatter.format(summary.yearlyTotalVND)) / yr"))
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer(minLength: 4)
                    if summary.monthlySavedVND > 0 {
                        StatusPill(
                            text: L10n.t("Tiết kiệm \(VNDFormatter.formatCompact(summary.monthlySavedVND))/th", en: "Saving \(VNDFormatter.formatCompact(summary.monthlySavedVND))/mo"),
                            tint: VelaColor.positive,
                            background: VelaColor.positive.opacity(0.14),
                            showDot: false
                        )
                    }
                }
            }
        }

        let upcomingByWallet = computeUpcoming7DaysByWallet(allSubs: allSubs, now: now, settings: settings, period: period)
        if !upcomingByWallet.isEmpty {
            VelaCard(radius: 16, padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.t("Sắp trừ 7 ngày tới theo ví", en: "Next 7 days by wallet"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                    ForEach(upcomingByWallet, id: \.walletName) { entry in
                        HStack {
                            Text(entry.walletName)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(VelaColor.textPrimary)
                            Spacer()
                            Text(VNDFormatter.format(entry.total))
                                .font(.system(size: 14, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.accent)
                        }
                    }
                }
            }
        }

        if !trialSubs.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.t("Dùng thử sắp hết hạn", en: "Trials ending soon"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)

                VelaGroupedCard {
                    ForEach(Array(trialSubs.enumerated()), id: \.element.id) { index, sub in
                        let info = CashflowEngine.billStatus(for: sub, in: period, now: now, dueSoonWindowDays: settings.dueSoonWindowDays)
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                Button {
                                    editingBill = sub
                                } label: {
                                    HStack(spacing: 12) {
                                        MonochromeIconWell(systemName: sub.sfSymbol ?? sub.category?.sfSymbol ?? "repeat", tint: VelaColor.caution)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(sub.name)
                                                .font(.system(size: 15, weight: .medium))
                                                .foregroundStyle(VelaColor.textPrimary)
                                                .lineLimit(1)
                                            Text(trialSubtitle(for: sub, info: info))
                                                .font(.system(size: 12))
                                                .monospacedDigit()
                                                .foregroundStyle(info.daysUntilDue <= 2 ? VelaColor.overdue : VelaColor.caution)
                                        }
                                        Spacer(minLength: 6)
                                        VStack(alignment: .trailing, spacing: 2) {
                                            Text(VNDFormatter.format(sub.userShareAmountVND(usdRate: settings.usdToVndRate, fxFeePercent: settings.foreignCardFeePercent)))
                                                .font(.system(size: 14, weight: .semibold))
                                                .monospacedDigit()
                                                .foregroundStyle(VelaColor.textPrimary)
                                            if sub.currency == .usd, let usd = sub.foreignAmount {
                                                Text(formatUSD(usd))
                                                    .font(.system(size: 11))
                                                    .monospacedDigit()
                                                    .foregroundStyle(VelaColor.textTertiary)
                                            }
                                        }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }

                            HStack(spacing: 8) {
                                Spacer()
                                Button {
                                    sub.subscriptionState = .cancelled
                                    try? modelContext.save()
                                    NotificationService.rescheduleBillReminders(for: bills, settings: settings)
                                } label: {
                                    Text(L10n.t("Hủy", en: "Cancel"))
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(VelaColor.overdue)
                                        .padding(.horizontal, 12)
                                        .frame(height: 30)
                                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(VelaColor.overdueSoft))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    sub.subscriptionState = .active
                                    sub.trialEndDate = nil
                                    try? modelContext.save()
                                    NotificationService.rescheduleBillReminders(for: bills, settings: settings)
                                } label: {
                                    Text(L10n.t("Trả phí", en: "Keep paid"))
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(VelaColor.textPrimary)
                                        .padding(.horizontal, 12)
                                        .frame(height: 30)
                                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(VelaColor.secondarySurface))
                                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(VelaColor.hairline, lineWidth: 0.5))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        if index < trialSubs.count - 1 {
                            Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                        }
                    }
                }
            }
        }

        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("Đang đăng ký", en: "Active subscriptions"))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(VelaColor.textSecondary)

            if activeSubs.isEmpty {
                VelaCard(padding: 20) {
                    VStack(spacing: 6) {
                        Text(L10n.t("Chưa có gói đăng ký nào", en: "No subscriptions yet"))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(VelaColor.textPrimary)
                        Text(L10n.t("Chạm nút + để chọn nhanh Claude Pro, YouTube Premium, iCloud+...", en: "Tap + to quickly add Claude Pro, YouTube Premium, iCloud+..."))
                            .font(.system(size: 13))
                            .foregroundStyle(VelaColor.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                VelaGroupedCard {
                    ForEach(Array(activeSubs.enumerated()), id: \.element.id) { index, sub in
                        let info = CashflowEngine.billStatus(for: sub, in: period, now: now, dueSoonWindowDays: settings.dueSoonWindowDays)
                        let userShare = sub.userShareAmountVND(usdRate: settings.usdToVndRate, fxFeePercent: settings.foreignCardFeePercent)
                        let totalVND = sub.resolvedTotalAmountVND(usdRate: settings.usdToVndRate, fxFeePercent: settings.foreignCardFeePercent)

                        HStack(spacing: 12) {
                            Button {
                                editingBill = sub
                            } label: {
                                HStack(spacing: 12) {
                                    MonochromeIconWell(systemName: sub.sfSymbol ?? sub.category?.sfSymbol ?? "repeat")
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(sub.name)
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundStyle(VelaColor.textPrimary)
                                            .lineLimit(1)
                                        Text(subscriptionSubtitle(for: sub, info: info))
                                            .font(.system(size: 12))
                                            .monospacedDigit()
                                            .foregroundStyle(info.status == .overdue ? VelaColor.overdue : (info.status == .dueSoon ? VelaColor.caution : VelaColor.textSecondary))
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 6)
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(VNDFormatter.format(userShare))
                                            .font(.system(size: 15, weight: .semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(VelaColor.textPrimary)
                                        if sub.sharedTotalMembers > 1 {
                                            Text(L10n.t("Tổng \(VNDFormatter.formatCompact(totalVND))", en: "Total \(VNDFormatter.formatCompact(totalVND))"))
                                                .font(.system(size: 11))
                                                .monospacedDigit()
                                                .foregroundStyle(VelaColor.textTertiary)
                                        }
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                payingBill = sub
                            } label: {
                                Circle()
                                    .strokeBorder(VelaColor.textTertiary, lineWidth: 1.5)
                                    .frame(width: 24, height: 24)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Ghi nhận thanh toán \(sub.name)")
                        }
                        .padding(.leading, 16)
                        .padding(.trailing, 4)
                        .padding(.vertical, 8)

                        if index < activeSubs.count - 1 {
                            Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                        }
                    }
                }
            }
        }

        if !inactiveSubs.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.t("Tạm dừng & Đã hủy", en: "Paused & Cancelled"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)

                VelaGroupedCard {
                    ForEach(Array(inactiveSubs.enumerated()), id: \.element.id) { index, sub in
                        let saved = sub.normalizedMonthlyShareVND(usdRate: settings.usdToVndRate, fxFeePercent: settings.foreignCardFeePercent)
                        HStack(spacing: 12) {
                            Button {
                                editingBill = sub
                            } label: {
                                HStack(spacing: 12) {
                                    MonochromeIconWell(systemName: sub.sfSymbol ?? sub.category?.sfSymbol ?? "repeat", tint: VelaColor.textTertiary)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(sub.name)
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundStyle(VelaColor.textSecondary)
                                            .lineLimit(1)
                                        Text(L10n.t("\(sub.subscriptionState.displayName) · Tiết kiệm \(VNDFormatter.formatCompact(saved))/th", en: "\(sub.subscriptionState.displayName) · Saving \(VNDFormatter.formatCompact(saved))/mo"))
                                            .font(.system(size: 12))
                                            .monospacedDigit()
                                            .foregroundStyle(VelaColor.textTertiary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 6)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                sub.subscriptionState = .active
                                try? modelContext.save()
                                NotificationService.rescheduleBillReminders(for: bills, settings: settings)
                            } label: {
                                Text(L10n.t("Bật lại", en: "Resume"))
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(VelaColor.textPrimary)
                                    .padding(.horizontal, 12)
                                    .frame(height: 30)
                                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(VelaColor.secondarySurface))
                                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(VelaColor.hairline, lineWidth: 0.5))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        if index < inactiveSubs.count - 1 {
                            Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var debtsContent: some View {
        let activeDebts = debts.filter { !$0.isSettled }
        let settledDebts = debts.filter { $0.isSettled }
        let totalLent = activeDebts.filter { $0.kind == .lent }.reduce(Int64(0)) { $0 + $1.amount }
        let totalBorrowed = activeDebts.filter { $0.kind == .borrowed }.reduce(Int64(0)) { $0 + $1.amount }

        VelaCard(padding: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("Đang cho vay", en: "Owed to you"))
                        .font(.system(size: 12))
                        .foregroundStyle(VelaColor.textSecondary)
                    Text(VNDFormatter.format(totalLent))
                        .font(.system(size: 18, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.positive)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle().fill(VelaColor.hairline).frame(width: 1, height: 38)

                VStack(alignment: .trailing, spacing: 6) {
                    Text(L10n.t("Đang đi vay", en: "You owe"))
                        .font(.system(size: 12))
                        .foregroundStyle(VelaColor.textSecondary)
                    Text(VNDFormatter.format(totalBorrowed))
                        .font(.system(size: 18, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.overdue)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }

        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("Chưa thanh toán", en: "Unsettled"))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(VelaColor.textSecondary)

            if activeDebts.isEmpty {
                VelaCard(padding: 20) {
                    Text(L10n.t("Không có khoản vay / cho vay nào", en: "No active debts"))
                        .font(.system(size: 14))
                        .foregroundStyle(VelaColor.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            } else {
                VelaGroupedCard {
                    ForEach(Array(activeDebts.enumerated()), id: \.element.id) { index, debt in
                        HStack(spacing: 12) {
                            Button {
                                editingDebt = debt
                            } label: {
                                HStack(spacing: 12) {
                                    MonochromeIconWell(
                                        systemName: debt.kind == .lent ? "arrow.up.right" : "arrow.down.left",
                                        tint: debt.kind == .lent ? VelaColor.positive : VelaColor.overdue
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(debt.personName)
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundStyle(VelaColor.textPrimary)
                                        Text(debt.dueDate.map { "\(debt.kind.displayName) · Hạn \(VelaDateFormat.dayMonth($0))" } ?? debt.kind.displayName)
                                            .font(.system(size: 13))
                                            .foregroundStyle(VelaColor.textSecondary)
                                    }
                                    Spacer(minLength: 6)
                                    Text(VNDFormatter.format(debt.amount))
                                        .font(.system(size: 15, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(debt.kind == .lent ? VelaColor.positive : VelaColor.overdue)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                settlingDebt = debt
                            } label: {
                                Text(L10n.t("Đã trả", en: "Settle"))
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(VelaColor.textPrimary)
                                    .padding(.horizontal, 10)
                                    .frame(height: 30)
                                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(VelaColor.secondarySurface))
                                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(VelaColor.hairline, lineWidth: 0.5))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        if index < activeDebts.count - 1 {
                            Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                        }
                    }
                }
            }
        }

        if !settledDebts.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.t("Đã hoàn tất", en: "Settled"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)
                VelaGroupedCard {
                    ForEach(Array(settledDebts.enumerated()), id: \.element.id) { index, debt in
                        HStack(spacing: 12) {
                            MonochromeIconWell(systemName: "checkmark", tint: VelaColor.positive)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(debt.personName)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(VelaColor.textSecondary)
                                Text(debt.settledDate.map { "Xong \(VelaDateFormat.dayMonth($0))" } ?? debt.kind.displayName)
                                    .font(.system(size: 12))
                                    .foregroundStyle(VelaColor.textTertiary)
                            }
                            Spacer()
                            Text(VNDFormatter.format(debt.amount))
                                .font(.system(size: 14, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textSecondary)
                            Button {
                                undoSettledDebt(debt)
                            } label: {
                                Text(L10n.t("Hoàn tác", en: "Undo"))
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(VelaColor.accent)
                                    .padding(.horizontal, 10)
                                    .frame(height: 28)
                                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(VelaColor.accent.opacity(0.12)))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        if index < settledDebts.count - 1 {
                            Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                        }
                    }
                }
            }
        }
    }

    private func computePaidPayments(in period: BudgetPeriod, kind: BillKind) -> [(bill: Bill, payment: BillPayment)] {
        var result: [(Bill, BillPayment)] = []
        for bill in bills where bill.kind == kind {
            for payment in bill.payments where period.contains(payment.paidDate) || period.contains(payment.dueDateForCycle) {
                result.append((bill, payment))
            }
        }
        return result.sorted(by: { $0.1.paidDate > $1.1.paidDate })
    }

    private func unpaidSection(
        title: String,
        items: [(bill: Bill, info: BillSnapshot)],
        settings: BudgetSettings,
        emptyText: String?
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(VelaColor.textSecondary)

            if items.isEmpty, let emptyText {
                VelaCard(padding: 20) {
                    Text(emptyText)
                        .font(.system(size: 14))
                        .foregroundStyle(VelaColor.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            } else if !items.isEmpty {
                VelaGroupedCard {
                    ForEach(Array(items.enumerated()), id: \.element.bill.id) { index, item in
                        HStack(spacing: 12) {
                            Button {
                                editingBill = item.bill
                            } label: {
                                HStack(spacing: 12) {
                                    MonochromeIconWell(systemName: item.bill.sfSymbol ?? item.bill.category?.sfSymbol ?? "doc.text")
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.bill.name)
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundStyle(VelaColor.textPrimary)
                                            .lineLimit(1)
                                        Text(shortDueText(bill: item.bill, info: item.info))
                                            .font(.system(size: 13))
                                            .monospacedDigit()
                                            .foregroundStyle(item.info.status == .overdue ? VelaColor.overdue : (item.info.status == .dueSoon ? VelaColor.caution : VelaColor.textSecondary))
                                    }
                                    Spacer(minLength: 8)
                                    Text(VNDFormatter.format(item.bill.userShareAmountVND(usdRate: settings.usdToVndRate, fxFeePercent: settings.foreignCardFeePercent)))
                                        .font(.system(size: 15, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(VelaColor.textPrimary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                payingBill = item.bill
                            } label: {
                                Circle()
                                    .strokeBorder(VelaColor.textTertiary, lineWidth: 1.5)
                                    .frame(width: 24, height: 24)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Đánh dấu đã đóng \(item.bill.name)")
                        }
                        .padding(.leading, 16)
                        .padding(.trailing, 4)
                        .padding(.vertical, 6)

                        if index < items.count - 1 {
                            Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                        }
                    }
                }
            }
        }
    }

    private func paidSection(items: [(bill: Bill, payment: BillPayment)]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("Đã đóng", en: "Paid"))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(VelaColor.textSecondary)

            if items.isEmpty {
                VelaCard(padding: 20) {
                    Text(L10n.t("Chưa có hóa đơn nào đã đóng kỳ này", en: "No bills paid this period"))
                        .font(.system(size: 14))
                        .foregroundStyle(VelaColor.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            } else {
                VelaGroupedCard {
                    ForEach(Array(items.enumerated()), id: \.element.payment.id) { index, item in
                        HStack(spacing: 12) {
                            MonochromeIconWell(systemName: item.bill.sfSymbol ?? item.bill.category?.sfSymbol ?? "house")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.bill.name)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(VelaColor.textPrimary)
                                Text(VelaDateFormat.dayMonth(item.payment.paidDate))
                                    .font(.system(size: 13))
                                    .monospacedDigit()
                                    .foregroundStyle(VelaColor.textSecondary)
                            }
                            Spacer(minLength: 8)
                            Text(VNDFormatter.format(item.payment.actualAmount))
                                .font(.system(size: 15, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textSecondary)
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(VelaColor.positive)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        if index < items.count - 1 {
                            Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                        }
                    }
                }
            }
        }
    }

    private func shortDueText(bill: Bill, info: BillSnapshot) -> String {
        if info.status == .overdue {
            return L10n.t("Quá hạn \(abs(info.daysUntilDue)) ngày", en: "Overdue \(abs(info.daysUntilDue))d")
        }
        if bill.cycle == .installment, let total = bill.installmentTotal {
            return L10n.t("Kỳ \((bill.installmentCurrent ?? 0) + 1)/\(total)", en: "Term \((bill.installmentCurrent ?? 0) + 1)/\(total)")
        }
        return info.daysUntilDue == 0 ? L10n.t("Hôm nay", en: "Today") : L10n.t("\(info.daysUntilDue) ngày", en: "In \(info.daysUntilDue)d")
    }

    private func trialSubtitle(for sub: Bill, info: BillSnapshot) -> String {
        var parts: [String] = []
        if info.daysUntilDue < 0 {
            parts.append(L10n.t("Đã hết hạn \(abs(info.daysUntilDue)) ngày", en: "Ended \(abs(info.daysUntilDue))d ago"))
        } else if info.daysUntilDue == 0 {
            parts.append(L10n.t("Hết hạn hôm nay", en: "Ends today"))
        } else {
            parts.append(L10n.t("Còn \(info.daysUntilDue) ngày", en: "\(info.daysUntilDue)d left"))
        }
        if let walletName = sub.wallet?.name {
            parts.append(L10n.walletDisplayName(walletName))
        }
        return parts.joined(separator: " · ")
    }

    private func subscriptionSubtitle(for sub: Bill, info: BillSnapshot) -> String {
        var parts: [String] = []
        if sub.currency == .usd, let usd = sub.foreignAmount {
            parts.append(formatUSD(usd))
        }
        if sub.sharedTotalMembers > 1 {
            parts.append(L10n.t("Chia \(sub.sharedTotalMembers)", en: "Split \(sub.sharedTotalMembers)"))
        }
        if let walletName = sub.wallet?.name {
            parts.append(L10n.walletDisplayName(walletName))
        }
        parts.append(shortDueText(bill: sub, info: info))
        return parts.joined(separator: " · ")
    }

    private func formatUSD(_ value: Double) -> String {
        if value.rounded() == value {
            return "$\(Int(value))"
        }
        return String(format: "$%.2f", value)
    }

    private func computeUpcoming7DaysByWallet(
        allSubs: [Bill],
        now: Date,
        settings: BudgetSettings,
        period: BudgetPeriod
    ) -> [(walletName: String, total: Int64)] {
        var totals: [String: Int64] = [:]
        for sub in allSubs where sub.subscriptionState == .active || sub.subscriptionState == .trial {
            let info = CashflowEngine.billStatus(for: sub, in: period, now: now, dueSoonWindowDays: 7)
            guard info.daysUntilDue >= 0 && info.daysUntilDue <= 7 else { continue }
            let key = sub.wallet.map { L10n.walletDisplayName($0.name) } ?? L10n.t("Chưa gắn ví", en: "Unassigned")
            totals[key, default: 0] += sub.resolvedTotalAmountVND(
                usdRate: settings.usdToVndRate,
                fxFeePercent: settings.foreignCardFeePercent
            )
        }
        return totals.map { (walletName: $0.key, total: $0.value) }.sorted(by: { $0.total > $1.total })
    }

    private func undoSettledDebt(_ debt: DebtRecord) {
        debt.isSettled = false
        debt.settledDate = nil
        if let txID = debt.settledTransactionID {
            let allTx = (try? modelContext.fetch(FetchDescriptor<Transaction>())) ?? []
            if let tx = allTx.first(where: { $0.id == txID }) {
                modelContext.delete(tx)
            }
            debt.settledTransactionID = nil
        }
        try? modelContext.save()
    }
}
