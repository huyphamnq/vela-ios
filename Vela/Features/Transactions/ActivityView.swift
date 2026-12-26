import SwiftData
import SwiftUI

enum ActivityViewMode: String, CaseIterable, Identifiable {
    case list
    case calendar

    var id: String { rawValue }
    var title: String { self == .list ? L10n.t("Danh sách", en: "List") : L10n.t("Lịch tháng", en: "Calendar") }
}

enum ActivityFilter: String, CaseIterable, Identifiable {
    case all
    case expense
    case income
    case transfer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return L10n.t("Tất cả", en: "All")
        case .expense: return L10n.t("Chi tiêu", en: "Expense")
        case .income: return L10n.t("Thu nhập", en: "Income")
        case .transfer: return L10n.t("Chuyển ví", en: "Transfer")
        }
    }
}

struct ActivityView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]
    @Query private var settingsList: [BudgetSettings]

    @Binding var selectedMonth: Date
    @Binding var selectedWalletFilterID: UUID?

    @State private var viewMode: ActivityViewMode = .list
    @State private var filter: ActivityFilter = .all
    @State private var searchText: String = ""
    @State private var isSearching: Bool = false
    @State private var selectedDay: Date = Calendar.current.startOfDay(for: Date())
    @State private var selectedTransaction: Transaction?

    private var activeWallets: [Wallet] {
        wallets.filter { !$0.isArchived }
    }

    var body: some View {
        let settings = settingsList.first ?? BudgetSettings()
        let period = BudgetPeriod.current(for: selectedMonth, startDay: settings.periodStartDay)
        let walletScoped = transactions.filter { matchesSelectedWallet($0) }
        let periodTxs = walletScoped.filter { period.contains($0.date) }
        let totalExpense = periodTxs.filter { $0.type == .expense }.reduce(Int64(0)) { $0 + $1.amount }
        let totalIncome = periodTxs.filter { $0.type == .income }.reduce(Int64(0)) { $0 + $1.amount }
        let filtered = computeFiltered(in: period, source: walletScoped)
        let sections = computeGroupedSections(from: filtered)

        ScrollView(showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 18) {
                // Header
                HStack(spacing: 10) {
                    Text(L10n.t("Sổ thu chi", en: "Ledger"))
                        .font(.system(size: 28, weight: .semibold))
                        .tracking(-0.6)
                        .foregroundStyle(VelaColor.textPrimary)
                    Spacer()
                    VelaMonthSwitcher(selectedMonth: $selectedMonth)
                    GlassCircleButton(
                        systemName: isSearching ? "xmark" : "magnifyingglass",
                        accessibilityLabel: isSearching ? L10n.t("Đóng tìm kiếm", en: "Close search") : L10n.t("Tìm giao dịch", en: "Search transactions"),
                        size: 40
                    ) {
                        let toggle = {
                            isSearching.toggle()
                            if !isSearching { searchText = "" }
                        }
                        if reduceMotion { toggle() } else { withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) { toggle() } }
                    }
                }

                // Segmented mode: List vs Calendar
                VelaSegmentedPill(items: ActivityViewMode.allCases, selection: $viewMode, title: \.title)

                if isSearching {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").foregroundStyle(VelaColor.textSecondary)
                        TextField(L10n.t("Tìm cửa hàng, nội dung...", en: "Search merchant, note..."), text: $searchText)
                            .font(.system(size: 15))
                            .foregroundStyle(VelaColor.textPrimary)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: VelaRadius.inset, style: .continuous).fill(VelaColor.card))
                }

                // Compact Thu / Chi / Chênh lệch summary
                VelaCard(padding: 16) {
                    HStack {
                        summaryCell(label: L10n.t("Thu", en: "Income"), value: "+\(VNDFormatter.formatCompact(totalIncome))", color: VelaColor.positive)
                        Rectangle().fill(VelaColor.hairline).frame(width: 1, height: 28)
                        summaryCell(label: L10n.t("Chi", en: "Expense"), value: "-\(VNDFormatter.formatCompact(totalExpense))", color: VelaColor.textPrimary)
                        Rectangle().fill(VelaColor.hairline).frame(width: 1, height: 28)
                        let net = totalIncome - totalExpense
                        summaryCell(label: L10n.t("Chênh lệch", en: "Net"), value: "\(net > 0 ? "+" : "")\(VNDFormatter.formatCompact(net))", color: net >= 0 ? VelaColor.accent : VelaColor.overdue)
                    }
                }

                if activeWallets.count > 1 || selectedWalletFilterID != nil {
                    walletFilterRow
                }

                if viewMode == .calendar {
                    calendarSection(monthTransactions: walletScoped)
                } else {
                    listFilterRow
                    if sections.isEmpty {
                        VelaCard(padding: 24) {
                            Text(L10n.t("Chưa có giao dịch nào phù hợp", en: "No matching transactions"))
                                .font(.system(size: 14))
                                .foregroundStyle(VelaColor.textSecondary)
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        ForEach(sections, id: \.title) { section in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(section.title)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(VelaColor.textSecondary)
                                    Spacer()
                                    let dayNet = section.items.reduce(Int64(0)) { acc, tx in
                                        switch tx.type {
                                        case .income: return acc + tx.amount
                                        case .expense: return acc - tx.amount
                                        case .transfer: return acc
                                        }
                                    }
                                    if dayNet != 0 {
                                        Text("\(dayNet > 0 ? "+" : "")\(VNDFormatter.formatCompact(dayNet))")
                                            .font(.system(size: 12, weight: .medium))
                                            .monospacedDigit()
                                            .foregroundStyle(dayNet > 0 ? VelaColor.positive : VelaColor.textSecondary)
                                    }
                                }

                                VelaGroupedCard {
                                    ForEach(Array(section.items.enumerated()), id: \.element.id) { index, tx in
                                        transactionButtonRow(tx)

                                        if index < section.items.count - 1 {
                                            Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, VelaSpacing.screenMargin)
            .padding(.top, 10)
            .padding(.bottom, VelaSpacing.tabBarClearance)
        }
        .background(VelaColor.canvas.ignoresSafeArea())
        .onChange(of: selectedMonth) { _, newMonth in
            let calendar = Calendar.current
            if calendar.isDate(newMonth, equalTo: Date(), toGranularity: .month) {
                selectedDay = calendar.startOfDay(for: Date())
            } else {
                let comps = calendar.dateComponents([.year, .month], from: newMonth)
                selectedDay = calendar.date(from: comps) ?? calendar.startOfDay(for: newMonth)
            }
        }
        .sheet(item: $selectedTransaction) { tx in
            TransactionDetailSheet(transaction: tx)
                .presentationDetents([.large])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
    }

    private func transactionButtonRow(_ tx: Transaction) -> some View {
        Button {
            selectedTransaction = tx
        } label: {
            TransactionRowView(transaction: tx)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                duplicateTransaction(tx)
            } label: {
                Label(L10n.t("Nhân bản hôm nay", en: "Duplicate to today"), systemImage: "doc.on.doc")
            }
            Button(role: .destructive) {
                if let billID = tx.linkedBillID {
                    let txID = tx.id
                    let descriptor = FetchDescriptor<BillPayment>(predicate: #Predicate { $0.transactionID == txID })
                    if let payments = try? modelContext.fetch(descriptor) {
                        for payment in payments where payment.bill?.id == billID {
                            payment.transactionID = nil
                        }
                    }
                }
                modelContext.delete(tx)
                try? modelContext.save()
            } label: {
                Label(L10n.t("Xóa", en: "Delete"), systemImage: "trash")
            }
        }
    }

    private func duplicateTransaction(_ tx: Transaction) {
        let copy = Transaction(
            amount: tx.amount,
            note: tx.note,
            date: Date(),
            type: tx.type,
            paymentMethod: tx.paymentMethod,
            category: tx.category,
            wallet: tx.wallet,
            destinationWallet: tx.destinationWallet
        )
        modelContext.insert(copy)
        try? modelContext.save()
    }

    private func matchesSelectedWallet(_ tx: Transaction) -> Bool {
        guard let targetID = selectedWalletFilterID else { return true }
        return tx.wallet?.id == targetID || tx.destinationWallet?.id == targetID
    }

    private func summaryCell(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(VelaColor.textSecondary)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(color)
                .contentTransition(.numericText())
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private var walletFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                walletChip(title: L10n.t("Tất cả ví", en: "All wallets"), symbol: "wallet.pass", isSelected: selectedWalletFilterID == nil) {
                    selectedWalletFilterID = nil
                }
                ForEach(activeWallets) { wallet in
                    walletChip(
                        title: L10n.walletDisplayName(wallet.name),
                        symbol: wallet.sfSymbol,
                        isSelected: selectedWalletFilterID == wallet.id
                    ) {
                        selectedWalletFilterID = (selectedWalletFilterID == wallet.id) ? nil : wallet.id
                    }
                }
            }
        }
    }

    private func walletChip(title: String, symbol: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            if reduceMotion { action() } else { withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) { action() } }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 11))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? VelaColor.accent : VelaColor.textSecondary)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: VelaRadius.control, style: .continuous).fill(isSelected ? VelaColor.accent.opacity(0.14) : VelaColor.card))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.control, style: .continuous).strokeBorder(isSelected ? VelaColor.accent.opacity(0.45) : Color.clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var listFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ActivityFilter.allCases) { item in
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
            }
        }
    }

    private func calendarSection(monthTransactions: [Transaction]) -> some View {
        let calendar = Calendar.current
        let comps = calendar.dateComponents([.year, .month], from: selectedMonth)
        let firstOfMonth = calendar.date(from: comps) ?? selectedMonth
        let daysInMonth = calendar.range(of: .day, in: .month, for: firstOfMonth)?.count ?? 30
        // Monday-first offset: weekday 1=Sun, 2=Mon... -> offset 0 for Mon, 6 for Sun
        let weekday = calendar.component(.weekday, from: firstOfMonth)
        let leadingEmpty = (weekday + 5) % 7

        var dailyNet: [Date: Int64] = [:]
        var dailyExpense: [Date: Int64] = [:]
        for tx in monthTransactions where calendar.isDate(tx.date, equalTo: firstOfMonth, toGranularity: .month) {
            let day = calendar.startOfDay(for: tx.date)
            if tx.type == .expense {
                dailyExpense[day, default: 0] += tx.amount
                dailyNet[day, default: 0] -= tx.amount
            } else if tx.type == .income {
                dailyNet[day, default: 0] += tx.amount
            }
        }

        let dayItems = monthTransactions
            .filter { calendar.isDate($0.date, inSameDayAs: selectedDay) }
            .sorted(by: { $0.date > $1.date })

        return VStack(alignment: .leading, spacing: 14) {
            VelaCard(padding: 14) {
                VStack(spacing: 10) {
                    HStack {
                        ForEach(L10n.isEnglish ? ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"] : ["T2", "T3", "T4", "T5", "T6", "T7", "CN"], id: \.self) { label in
                            Text(label)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(VelaColor.textTertiary)
                                .frame(maxWidth: .infinity)
                        }
                    }

                    let totalCells = leadingEmpty + daysInMonth
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                        ForEach(0..<totalCells, id: \.self) { idx in
                            if idx < leadingEmpty {
                                Color.clear.frame(height: 46)
                            } else {
                                let dayNum = idx - leadingEmpty + 1
                                let dayDate = calendar.date(byAdding: .day, value: dayNum - 1, to: firstOfMonth) ?? firstOfMonth
                                let isSelected = calendar.isDate(dayDate, inSameDayAs: selectedDay)
                                let isToday = calendar.isDateInToday(dayDate)
                                let expense = dailyExpense[calendar.startOfDay(for: dayDate)] ?? 0
                                let net = dailyNet[calendar.startOfDay(for: dayDate)] ?? 0

                                Button {
                                    selectedDay = calendar.startOfDay(for: dayDate)
                                } label: {
                                    VStack(spacing: 2) {
                                        Text("\(dayNum)")
                                            .font(.system(size: 13, weight: isSelected || isToday ? .semibold : .regular))
                                            .monospacedDigit()
                                            .foregroundStyle(isSelected ? VelaColor.accent : VelaColor.textPrimary)
                                        if expense > 0 {
                                            Text("-\(shortK(expense))")
                                                .font(.system(size: 9, weight: .medium))
                                                .monospacedDigit()
                                                .foregroundStyle(VelaColor.textSecondary)
                                                .lineLimit(1)
                                        } else if net > 0 {
                                            Text("+\(shortK(net))")
                                                .font(.system(size: 9, weight: .medium))
                                                .monospacedDigit()
                                                .foregroundStyle(VelaColor.positive)
                                                .lineLimit(1)
                                        } else {
                                            Text(" ").font(.system(size: 9))
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 46)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(isSelected ? VelaColor.accent.opacity(0.16) : (isToday ? VelaColor.secondarySurface : Color.clear))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(isSelected ? VelaColor.accent : Color.clear, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(VelaDateFormat.fullDay(selectedDay))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)

                if dayItems.isEmpty {
                    VelaCard(padding: 18) {
                        Text(L10n.t("Không có giao dịch trong ngày này", en: "No transactions on this day"))
                            .font(.system(size: 14))
                            .foregroundStyle(VelaColor.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    VelaGroupedCard {
                        ForEach(Array(dayItems.enumerated()), id: \.element.id) { index, tx in
                            transactionButtonRow(tx)

                            if index < dayItems.count - 1 {
                                Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                            }
                        }
                    }
                }
            }
        }
    }

    private func shortK(_ value: Int64) -> String {
        if value >= 1_000_000 {
            let m = Double(value) / 1_000_000
            return String(format: "%.1fM", m).replacingOccurrences(of: ".0M", with: "M")
        }
        if value >= 1_000 {
            return "\(value / 1_000)k"
        }
        return "\(value)"
    }

    private func computeFiltered(in period: BudgetPeriod, source: [Transaction]) -> [Transaction] {
        let trimmedQuery = searchText.trimmingCharacters(in: .whitespaces)
        let foldedQuery = trimmedQuery.isEmpty ? "" : VietnameseRegexParser.foldDiacritics(trimmedQuery)
        return source.filter { tx in
            guard period.contains(tx.date) || !foldedQuery.isEmpty else { return false }
            switch filter {
            case .all: break
            case .expense: guard tx.type == .expense else { return false }
            case .income: guard tx.type == .income else { return false }
            case .transfer: guard tx.type == .transfer else { return false }
            }
            if !foldedQuery.isEmpty {
                let noteHit = VietnameseRegexParser.foldDiacritics(tx.note).contains(foldedQuery)
                let catHit = VietnameseRegexParser.foldDiacritics(tx.category?.name ?? "").contains(foldedQuery)
                let walletHit = VietnameseRegexParser.foldDiacritics(tx.wallet?.name ?? "").contains(foldedQuery)
                return noteHit || catHit || walletHit
            }
            return true
        }
    }

    private func computeGroupedSections(from items: [Transaction]) -> [(title: String, items: [Transaction])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: items) { calendar.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { day in
            let title: String
            if calendar.isDateInToday(day) {
                title = L10n.t("Hôm nay", en: "Today")
            } else if calendar.isDateInYesterday(day) {
                title = L10n.t("Hôm qua", en: "Yesterday")
            } else {
                title = VelaDateFormat.dayMonth(day)
            }
            return (title, (grouped[day] ?? []).sorted(by: { $0.date > $1.date }))
        }
    }
}
