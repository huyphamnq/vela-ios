import SwiftData
import SwiftUI

struct BillFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]
    @Query private var settingsList: [BudgetSettings]
    @Query private var allBills: [Bill]

    var editingBill: Bill?
    var initialKind: BillKind = .utility

    @State private var kind: BillKind = .utility
    @State private var sfSymbol: String? = nil
    @State private var name: String = ""
    @State private var currency: BillCurrency = .vnd
    @State private var amountText: String = ""
    @State private var foreignAmountText: String = ""
    @State private var applyForeignFee: Bool = true
    @State private var isVariableAmount: Bool = false
    @State private var cycle: BillCycle = .monthly
    @State private var nextDueDate: Date = Date()
    @State private var reminderDaysBefore: Int = 3
    @State private var installmentCurrent: Int = 1
    @State private var installmentTotal: Int = 12
    @State private var keywordsText: String = ""
    @State private var selectedCategoryID: UUID?
    @State private var selectedWalletID: UUID?

    @State private var subscriptionState: SubscriptionState = .active
    @State private var trialEndDate: Date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var sharedTotalMembers: Int = 1
    @State private var autoRenew: Bool = true
    @State private var managementURL: String = ""

    private var settings: BudgetSettings {
        settingsList.first ?? BudgetSettings()
    }

    private var expenseCategories: [Category] {
        categories.filter { !$0.isHidden && $0.kind == .expense }
    }

    private var activeWallets: [Wallet] {
        wallets.filter { !$0.isArchived }
    }

    private var parsedForeignAmount: Double? {
        let normalized = foreignAmountText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value > 0 else { return nil }
        return value
    }

    private var resolvedVNDAmount: Int64? {
        if currency == .usd {
            guard let usd = parsedForeignAmount else { return nil }
            let feeMultiplier = applyForeignFee ? (1.0 + max(0, settings.foreignCardFeePercent) / 100.0) : 1.0
            let raw = usd * Double(settings.usdToVndRate) * feeMultiplier
            return max(0, Int64(raw.rounded()))
        }
        return VNDFormatter.parseAmount(amountText)
    }

    private var validManagementURL: URL? {
        let trimmed = managementURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            return nil
        }
        return url
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Loại", selection: $kind) {
                        ForEach(BillKind.allCases, id: \.self) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if kind == .subscription && editingBill == nil {
                    Section(L10n.t("Chọn nhanh gói phổ biến", en: "Popular presets")) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(SubscriptionPresets.all) { preset in
                                    Button {
                                        applyPreset(preset)
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: preset.sfSymbol)
                                                .font(.system(size: 13))
                                                .foregroundStyle(VelaColor.accent)
                                            Text(preset.shortName)
                                                .font(.system(size: 13, weight: .medium))
                                                .foregroundStyle(VelaColor.textPrimary)
                                        }
                                        .padding(.horizontal, 12)
                                        .frame(height: 36)
                                        .background(Capsule().fill(VelaColor.secondarySurface))
                                        .overlay(Capsule().strokeBorder(VelaColor.hairline, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                    }
                }

                Section(kind == .subscription ? L10n.t("Thông tin gói đăng ký", en: "Subscription details") : L10n.t("Thông tin hóa đơn", en: "Bill details")) {
                    TextField(kind == .subscription ? L10n.t("Tên (ví dụ: Claude Pro)", en: "Name (e.g. Claude Pro)") : L10n.t("Tên (ví dụ: Tiền điện EVN)", en: "Name (e.g. Electricity)"), text: $name)

                    Picker(L10n.t("Tiền tệ", en: "Currency"), selection: $currency) {
                        ForEach(BillCurrency.allCases, id: \.self) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    if currency == .usd {
                        TextField(L10n.t("Số tiền USD (ví dụ: 20)", en: "Amount USD (e.g. 20)"), text: $foreignAmountText)
                            .keyboardType(.decimalPad)
                        Toggle(L10n.t("Cộng phí ngoại tệ (\(String(format: "%.1f", settings.foreignCardFeePercent))%)", en: "Add FX fee (\(String(format: "%.1f", settings.foreignCardFeePercent))%)"), isOn: $applyForeignFee)
                        if let vnd = resolvedVNDAmount {
                            HStack {
                                Text(L10n.t("Quy đổi", en: "Converted"))
                                    .foregroundStyle(VelaColor.textSecondary)
                                Spacer()
                                Text(VNDFormatter.format(vnd))
                                    .monospacedDigit()
                                    .fontWeight(.semibold)
                                    .foregroundStyle(VelaColor.textPrimary)
                            }
                        }
                    } else {
                        TextField(L10n.t("Số tiền dự kiến (ví dụ: 650k)", en: "Expected amount (e.g. 650k)"), text: $amountText)
                            .keyboardType(.default)
                        if kind == .utility {
                            Toggle(L10n.t("Số tiền thay đổi theo kỳ", en: "Variable amount"), isOn: $isVariableAmount)
                        }
                    }

                    Picker(L10n.t("Danh mục", en: "Category"), selection: $selectedCategoryID) {
                        ForEach(expenseCategories) { category in
                            Text(L10n.categoryName(category.name)).tag(Optional(category.id))
                        }
                    }

                    if !activeWallets.isEmpty {
                        Picker(L10n.t("Thanh toán từ ví", en: "Pay from wallet"), selection: $selectedWalletID) {
                            Text(L10n.t("Không chọn", en: "None")).tag(Optional<UUID>.none)
                            ForEach(activeWallets) { wallet in
                                Text(L10n.walletDisplayName(wallet.name)).tag(Optional(wallet.id))
                            }
                        }
                    }
                }

                Section(L10n.t("Chu kỳ & nhắc lịch", en: "Cycle & reminder")) {
                    Picker(L10n.t("Chu kỳ", en: "Cycle"), selection: $cycle) {
                        ForEach(BillCycle.allCases, id: \.self) { item in
                            Text(item.displayName).tag(item)
                        }
                    }

                    if cycle == .installment {
                        Stepper(L10n.t("Đã đóng: \(installmentCurrent - 1) kỳ", en: "Paid: \(installmentCurrent - 1) terms"), value: $installmentCurrent, in: 1...max(1, installmentTotal))
                        Stepper(L10n.t("Tổng số kỳ: \(installmentTotal)", en: "Total terms: \(installmentTotal)"), value: $installmentTotal, in: 1...120)
                    }

                    if !(kind == .subscription && subscriptionState == .trial) {
                        DatePicker(L10n.t("Ngày đến hạn", en: "Due date"), selection: $nextDueDate, displayedComponents: .date)
                    }
                    Stepper(L10n.t("Nhắc trước: \(reminderDaysBefore) ngày", en: "Remind before: \(reminderDaysBefore)d"), value: $reminderDaysBefore, in: 0...14)
                }

                if kind == .subscription {
                    Section(L10n.t("Gói đăng ký", en: "Subscription")) {
                        Picker(L10n.t("Trạng thái", en: "Status"), selection: $subscriptionState) {
                            ForEach(SubscriptionState.allCases, id: \.self) { state in
                                Text(state.displayName).tag(state)
                            }
                        }

                        if subscriptionState == .trial {
                            DatePicker(L10n.t("Ngày hết dùng thử", en: "Trial end date"), selection: $trialEndDate, displayedComponents: .date)
                        }

                        Stepper(L10n.t("Chia gói dùng chung: \(sharedTotalMembers) người", en: "Shared plan: \(sharedTotalMembers) people"), value: $sharedTotalMembers, in: 1...10)

                        if sharedTotalMembers > 1, let total = resolvedVNDAmount {
                            let userShare = total / Int64(sharedTotalMembers)
                            let otherShare = max(0, total - userShare)
                            Text(L10n.t(
                                "Phần của bạn: \(VNDFormatter.format(userShare)) · Thu lại: \(VNDFormatter.format(otherShare))",
                                en: "Your share: \(VNDFormatter.format(userShare)) · Collect: \(VNDFormatter.format(otherShare))"
                            ))
                                .font(.system(size: 13))
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textSecondary)
                        }

                        Toggle(L10n.t("Tự động gia hạn", en: "Auto-renew"), isOn: $autoRenew)

                        TextField(L10n.t("Link quản lý / hủy gói (tùy chọn)", en: "Manage / cancel URL (optional)"), text: $managementURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        if let url = validManagementURL {
                            Link(L10n.t("Mở trang quản lý gói", en: "Open management page"), destination: url)
                                .foregroundStyle(VelaColor.accent)
                        }
                    }
                }

                Section(L10n.t("Từ khóa tự khớp bill", en: "Auto-match keywords")) {
                    TextField(kind == .subscription ? L10n.t("Ví dụ: claude, anthropic", en: "e.g. claude, anthropic") : L10n.t("Ví dụ: evn, dien, dien luc", en: "e.g. electricity, evn"), text: $keywordsText)
                }

                if let editingBill {
                    Section {
                        Button(role: .destructive) {
                            modelContext.delete(editingBill)
                            try? modelContext.save()
                            let refreshed = (try? modelContext.fetch(FetchDescriptor<Bill>())) ?? allBills
                            NotificationService.rescheduleBillReminders(for: refreshed, settings: settings)
                            dismiss()
                        } label: {
                            Text(kind == .subscription ? L10n.t("Xóa gói đăng ký", en: "Delete subscription") : L10n.t("Xóa hóa đơn", en: "Delete bill"))
                        }
                    }
                }
            }
            .navigationTitle(navigationTitleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("Hủy", en: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("Lưu", en: "Save")) { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || (resolvedVNDAmount ?? 0) <= 0)
                }
            }
            .onAppear(perform: hydrate)
        }
    }

    private var navigationTitleText: String {
        if editingBill != nil {
            return kind == .subscription ? L10n.t("Sửa gói đăng ký", en: "Edit subscription") : L10n.t("Sửa hóa đơn", en: "Edit bill")
        }
        return kind == .subscription ? L10n.t("Thêm gói đăng ký", en: "Add subscription") : L10n.t("Thêm hóa đơn", en: "Add bill")
    }

    private func hydrate() {
        if let bill = editingBill {
            kind = bill.kind
            sfSymbol = bill.sfSymbol
            name = bill.name
            currency = bill.currency
            amountText = "\(bill.expectedAmount)"
            if let usd = bill.foreignAmount {
                foreignAmountText = usd.rounded() == usd ? "\(Int(usd))" : String(format: "%.2f", usd)
            }
            applyForeignFee = bill.applyForeignFee
            isVariableAmount = bill.isVariableAmount
            cycle = bill.cycle
            nextDueDate = bill.nextDueDate
            reminderDaysBefore = bill.reminderDaysBefore
            installmentCurrent = (bill.installmentCurrent ?? 0) + 1
            installmentTotal = bill.installmentTotal ?? 12
            keywordsText = bill.keywords.joined(separator: ", ")
            selectedCategoryID = bill.category?.id
            selectedWalletID = bill.wallet?.id
            subscriptionState = bill.subscriptionState
            trialEndDate = bill.trialEndDate ?? bill.nextDueDate
            sharedTotalMembers = max(1, bill.sharedTotalMembers)
            autoRenew = bill.autoRenew
            managementURL = bill.managementURL
        } else {
            kind = initialKind
            selectedCategoryID = initialKind == .subscription
                ? (expenseCategories.first(where: { $0.name.contains("Giải trí") })?.id ?? expenseCategories.first?.id)
                : (expenseCategories.first(where: { $0.name.contains("Hóa đơn") })?.id ?? expenseCategories.first?.id)
            selectedWalletID = activeWallets.first(where: { $0.isDefault })?.id ?? activeWallets.first?.id
        }
    }

    private func applyPreset(_ preset: SubscriptionPreset) {
        name = preset.name
        sfSymbol = preset.sfSymbol
        currency = preset.currency
        if preset.currency == .usd, let usd = preset.usdAmount {
            foreignAmountText = usd.rounded() == usd ? "\(Int(usd))" : String(format: "%.2f", usd)
            amountText = "\(preset.vndAmount)"
            applyForeignFee = true
        } else {
            amountText = "\(preset.vndAmount)"
            foreignAmountText = ""
        }
        cycle = preset.cycle
        sharedTotalMembers = preset.sharedMembers
        keywordsText = preset.keywords.joined(separator: ", ")
        managementURL = preset.managementURL
        if let cat = expenseCategories.first(where: { $0.name == preset.suggestedCategoryName }) {
            selectedCategoryID = cat.id
        }
    }

    private func save() {
        guard let amount = resolvedVNDAmount, amount > 0 else { return }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsedKeywords = keywordsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let category = categories.first(where: { $0.id == selectedCategoryID })
        let wallet = activeWallets.first(where: { $0.id == selectedWalletID })
        let isSub = kind == .subscription
        let effectiveState: SubscriptionState = isSub ? subscriptionState : .active
        let effectiveTrialEnd: Date? = (isSub && effectiveState == .trial) ? trialEndDate : nil
        let effectiveDueDate: Date = effectiveTrialEnd ?? nextDueDate
        let effectiveMembers = isSub ? max(1, sharedTotalMembers) : 1
        let effectiveForeignAmount: Double? = currency == .usd ? parsedForeignAmount : nil
        let effectiveURL = isSub ? managementURL.trimmingCharacters(in: .whitespacesAndNewlines) : ""

        if let editingBill {
            editingBill.name = cleanName
            editingBill.expectedAmount = amount
            editingBill.isVariableAmount = isVariableAmount
            editingBill.category = category
            editingBill.cycle = cycle
            editingBill.nextDueDate = effectiveDueDate
            editingBill.reminderDaysBefore = reminderDaysBefore
            editingBill.installmentCurrent = cycle == .installment ? max(0, installmentCurrent - 1) : nil
            editingBill.installmentTotal = cycle == .installment ? installmentTotal : nil
            editingBill.keywords = parsedKeywords
            editingBill.kind = kind
            editingBill.sfSymbol = sfSymbol
            editingBill.subscriptionState = effectiveState
            editingBill.currency = currency
            editingBill.foreignAmount = effectiveForeignAmount
            editingBill.applyForeignFee = applyForeignFee
            editingBill.trialEndDate = effectiveTrialEnd
            editingBill.sharedTotalMembers = effectiveMembers
            editingBill.autoRenew = autoRenew
            editingBill.wallet = wallet
            editingBill.managementURL = effectiveURL
        } else {
            let bill = Bill(
                name: cleanName,
                expectedAmount: amount,
                isVariableAmount: isVariableAmount,
                category: category,
                cycle: cycle,
                nextDueDate: effectiveDueDate,
                reminderDaysBefore: reminderDaysBefore,
                installmentCurrent: cycle == .installment ? max(0, installmentCurrent - 1) : nil,
                installmentTotal: cycle == .installment ? installmentTotal : nil,
                keywords: parsedKeywords,
                kind: kind,
                sfSymbol: sfSymbol,
                subscriptionState: effectiveState,
                currency: currency,
                foreignAmount: effectiveForeignAmount,
                applyForeignFee: applyForeignFee,
                trialEndDate: effectiveTrialEnd,
                sharedTotalMembers: effectiveMembers,
                autoRenew: autoRenew,
                wallet: wallet,
                managementURL: effectiveURL
            )
            modelContext.insert(bill)
        }

        try? modelContext.save()
        let refreshed = (try? modelContext.fetch(FetchDescriptor<Bill>())) ?? allBills
        NotificationService.rescheduleBillReminders(
            for: refreshed,
            settings: settings,
            requestIfNotDetermined: reminderDaysBefore > 0
        )
        dismiss()
    }
}
