import SwiftData
import SwiftUI

struct WalletsSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]
    @Query private var transactions: [Transaction]
    @Query private var contributions: [SavingsContribution]

    @State private var isShowingNew = false
    @State private var editingWallet: Wallet?

    var body: some View {
        let active = wallets.filter { !$0.isArchived }
        let archived = wallets.filter { $0.isArchived }
        Form {
            Section(L10n.t("Ví đang sử dụng", en: "Active wallets")) {
                ForEach(active) { wallet in
                    let bal = WalletEngine.balance(of: wallet, transactions: transactions, contributions: contributions)
                    Button {
                        editingWallet = wallet
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: wallet.sfSymbol)
                                .foregroundStyle(VelaColor.accent)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(L10n.walletDisplayName(wallet.name))
                                        .foregroundStyle(VelaColor.textPrimary)
                                    if wallet.isDefault {
                                        Text(L10n.t("Mặc định", en: "Default"))
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundStyle(VelaColor.accent)
                                    }
                                }
                                Text(wallet.kind.displayName)
                                    .font(.system(size: 12))
                                    .foregroundStyle(VelaColor.textSecondary)
                            }
                            Spacer()
                            Text(VNDFormatter.format(bal))
                                .font(.system(size: 14, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textPrimary)
                        }
                    }
                }
            }

            if !archived.isEmpty {
                Section(L10n.t("Ví đã lưu trữ", en: "Archived wallets")) {
                    ForEach(archived) { wallet in
                        HStack(spacing: 12) {
                            Image(systemName: wallet.sfSymbol)
                                .foregroundStyle(VelaColor.textTertiary)
                                .frame(width: 24)
                            Text(L10n.walletDisplayName(wallet.name))
                                .foregroundStyle(VelaColor.textSecondary)
                            Spacer()
                            Button(L10n.t("Khôi phục", en: "Restore")) {
                                wallet.isArchived = false
                                try? modelContext.save()
                            }
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(VelaColor.accent)
                        }
                    }
                }
            }

            Section {
                Button {
                    isShowingNew = true
                } label: {
                    Label(L10n.t("Thêm ví mới", en: "Add new wallet"), systemImage: "plus.circle")
                }
            }
        }
        .navigationTitle(L10n.t("Ví & Tài khoản", en: "Wallets & Accounts"))
        .sheet(isPresented: $isShowingNew) {
            WalletFormSheet().presentationDetents([.medium, .large])
        }
        .sheet(item: $editingWallet) { wallet in
            WalletFormSheet(editingWallet: wallet).presentationDetents([.medium, .large])
        }
    }
}

struct CategoriesSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    @State private var selectedKind: TransactionType = .expense
    @State private var isShowingAdd = false
    @State private var newName = ""
    @State private var newSymbol = "tag"

    private let symbolOptions = ["tag", "fork.knife", "cup.and.saucer", "car.fill", "bag", "house", "gamecontroller", "heart", "book", "airplane", "laptopcomputer", "gift", "banknote", "creditcard", "cart", "bolt"]

    var body: some View {
        let filtered = categories.filter { $0.kind == selectedKind }
        Form {
            Section {
                Picker(L10n.t("Loại", en: "Type"), selection: $selectedKind) {
                    Text(L10n.t("Chi tiêu", en: "Expense")).tag(TransactionType.expense)
                    Text(L10n.t("Thu nhập", en: "Income")).tag(TransactionType.income)
                }
                .pickerStyle(.segmented)
            }

            Section(L10n.t("Danh mục", en: "Categories")) {
                ForEach(filtered) { category in
                    HStack(spacing: 12) {
                        Image(systemName: category.sfSymbol)
                            .foregroundStyle(category.isHidden ? VelaColor.textTertiary : VelaColor.textPrimary)
                            .frame(width: 24)
                        Text(L10n.categoryName(category.name))
                            .foregroundStyle(category.isHidden ? VelaColor.textTertiary : VelaColor.textPrimary)
                        Spacer()
                        Button(category.isHidden ? L10n.t("Hiện", en: "Show") : L10n.t("Ẩn", en: "Hide")) {
                            category.isHidden.toggle()
                            try? modelContext.save()
                        }
                        .font(.system(size: 13))
                        .foregroundStyle(VelaColor.accent)
                    }
                    .swipeActions {
                        if !category.isDefault {
                            Button(L10n.t("Xóa", en: "Delete"), role: .destructive) {
                                modelContext.delete(category)
                                try? modelContext.save()
                            }
                        }
                    }
                }
            }

            Section {
                Button {
                    newName = ""
                    isShowingAdd = true
                } label: {
                    Label(L10n.t("Thêm danh mục mới", en: "Add new category"), systemImage: "plus.circle")
                }
            }
        }
        .navigationTitle(L10n.t("Danh mục thu chi", en: "Categories"))
        .sheet(isPresented: $isShowingAdd) {
            NavigationStack {
                Form {
                    Section(L10n.t("Thông tin", en: "Details")) {
                        TextField(L10n.t("Tên danh mục", en: "Category name"), text: $newName)
                    }
                    Section(L10n.t("Biểu tượng", en: "Icon")) {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                            ForEach(symbolOptions, id: \.self) { sym in
                                Button {
                                    newSymbol = sym
                                } label: {
                                    Image(systemName: sym)
                                        .font(.system(size: 18))
                                        .foregroundStyle(newSymbol == sym ? VelaColor.accent : VelaColor.textSecondary)
                                        .frame(width: 44, height: 44)
                                        .background(RoundedRectangle(cornerRadius: 10).fill(newSymbol == sym ? VelaColor.accent.opacity(0.15) : VelaColor.secondarySurface))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .navigationTitle(L10n.t("Danh mục mới", en: "New category"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(L10n.t("Hủy", en: "Cancel")) { isShowingAdd = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L10n.t("Thêm", en: "Add")) {
                            let clean = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !clean.isEmpty else { return }
                            modelContext.insert(Category(name: clean, sfSymbol: newSymbol, kind: selectedKind, isDefault: false, sortOrder: categories.count))
                            try? modelContext.save()
                            isShowingAdd = false
                        }
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}

struct BudgetSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [BudgetSettings]
    @Query private var bills: [Bill]
    @State private var budgetText = ""
    @State private var usdRateText = ""

    private var settings: BudgetSettings {
        settingsList.first ?? BudgetSettings()
    }

    var body: some View {
        Form {
            Section(L10n.t("Cách tính hạn mức kỳ", en: "Period budget source")) {
                Picker(L10n.t("Nguồn chi kỳ này", en: "Source mode"), selection: Binding(
                    get: { settings.sourceMode },
                    set: { settings.sourceMode = $0; try? modelContext.save() }
                )) {
                    ForEach(BudgetSourceMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }

                if settings.sourceMode == .fixedBudget {
                    HStack {
                        Text(L10n.t("Hạn mức tháng", en: "Monthly budget"))
                        Spacer()
                        TextField("12tr", text: $budgetText)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .onSubmit {
                                if let value = VNDFormatter.parseAmount(budgetText), value > 0 {
                                    settings.monthlyBudgetAmount = value
                                    try? modelContext.save()
                                }
                            }
                    }
                }
            }

            Section(L10n.t("Kỳ lương & nhắc lịch", en: "Payday & alerts")) {
                Stepper(
                    L10n.t("Ngày bắt đầu kỳ: \(settings.periodStartDay)", en: "Period start day: \(settings.periodStartDay)"),
                    value: Binding(
                        get: { settings.periodStartDay },
                        set: { settings.periodStartDay = $0; try? modelContext.save() }
                    ),
                    in: 1...31
                )

                Stepper(
                    L10n.t("Cảnh báo sắp hạn: \(settings.dueSoonWindowDays) ngày", en: "Due soon window: \(settings.dueSoonWindowDays)d"),
                    value: Binding(
                        get: { settings.dueSoonWindowDays },
                        set: { settings.dueSoonWindowDays = $0; try? modelContext.save() }
                    ),
                    in: 3...14
                )
            }

            Section(L10n.t("Quy đổi ngoại tệ (Gói USD)", en: "FX conversion (USD plans)")) {
                HStack {
                    Text(L10n.t("Tỷ giá USD/VND", en: "USD/VND rate"))
                    Spacer()
                    TextField("25500", text: $usdRateText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .onSubmit {
                            saveUSDRate()
                        }
                }

                Stepper(
                    L10n.t("Phí ngoại tệ thẻ: \(String(format: "%.1f", settings.foreignCardFeePercent))%", en: "Card FX fee: \(String(format: "%.1f", settings.foreignCardFeePercent))%"),
                    value: Binding(
                        get: { settings.foreignCardFeePercent },
                        set: { settings.foreignCardFeePercent = $0; try? modelContext.save() }
                    ),
                    in: 0.0...6.0,
                    step: 0.5
                )
            }
        }
        .navigationTitle(L10n.t("Ngân sách & Kỳ lương", en: "Budget & Payday"))
        .onAppear {
            budgetText = "\(settings.monthlyBudgetAmount)"
            usdRateText = "\(settings.usdToVndRate)"
        }
        .onDisappear {
            if let value = VNDFormatter.parseAmount(budgetText), value > 0 {
                settings.monthlyBudgetAmount = value
            }
            saveUSDRate()
            try? modelContext.save()
            if !bills.isEmpty {
                NotificationService.rescheduleBillReminders(for: bills, settings: settings)
            }
        }
    }

    private func saveUSDRate() {
        let digits = usdRateText.filter(\.isNumber)
        if let value = Int64(digits), value >= 1_000 {
            settings.usdToVndRate = value
            try? modelContext.save()
        }
    }
}

struct AppearanceSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [BudgetSettings]
    @State private var languageStore = LanguageStore.shared

    private var settings: BudgetSettings {
        settingsList.first ?? BudgetSettings()
    }

    var body: some View {
        Form {
            Section(L10n.t("Ngôn ngữ", en: "Language")) {
                Picker(L10n.t("Ngôn ngữ", en: "Language"), selection: $languageStore.selection) {
                    ForEach(AppLanguage.allCases) { item in
                        Text(item.displayName).tag(item)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            Section(L10n.t("Chế độ màu", en: "Appearance")) {
                Picker(L10n.t("Giao diện", en: "Appearance"), selection: Binding(
                    get: { settings.appearance },
                    set: { settings.appearance = $0; try? modelContext.save() }
                )) {
                    ForEach(AppAppearance.allCases, id: \.self) { item in
                        Text(item.displayName).tag(item)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            Section(L10n.t("Riêng tư", en: "Privacy")) {
                Toggle(L10n.t("Ẩn số dư khi mở app", en: "Hide balances on launch"), isOn: Binding(
                    get: { settings.hideBalancesByDefault },
                    set: { settings.hideBalancesByDefault = $0; try? modelContext.save() }
                ))
            }
        }
        .navigationTitle(L10n.t("Giao diện & Ngôn ngữ", en: "Appearance & Language"))
    }
}

struct SecuritySettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [BudgetSettings]
    @Query private var bills: [Bill]
    @State private var statusText: String?

    private var settings: BudgetSettings {
        settingsList.first ?? BudgetSettings()
    }

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: settings.dailyReminderHour,
                    minute: settings.dailyReminderMinute,
                    second: 0,
                    of: Date()
                ) ?? Date()
            },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                settings.dailyReminderHour = comps.hour ?? 21
                settings.dailyReminderMinute = comps.minute ?? 0
                try? modelContext.save()
                NotificationService.rescheduleDailyCheckIn(
                    enabled: settings.dailyReminderEnabled,
                    hour: settings.dailyReminderHour,
                    minute: settings.dailyReminderMinute
                )
            }
        )
    }

    var body: some View {
        Form {
            Section(L10n.t("Bảo vệ ứng dụng", en: "App lock")) {
                Toggle(L10n.t("Khóa app bằng Face ID", en: "Lock app with Face ID"), isOn: Binding(
                    get: { settings.appLockEnabled },
                    set: { settings.appLockEnabled = $0; try? modelContext.save() }
                ))
            }

            Section(L10n.t("Nhắc ghi chép mỗi tối", en: "Nightly reminder")) {
                Toggle(L10n.t("Nhắc ghi chi tiêu hằng ngày", en: "Daily spending reminder"), isOn: Binding(
                    get: { settings.dailyReminderEnabled },
                    set: { newValue in
                        settings.dailyReminderEnabled = newValue
                        try? modelContext.save()
                        let hour = settings.dailyReminderHour
                        let minute = settings.dailyReminderMinute
                        Task {
                            if newValue {
                                _ = await NotificationService.requestAuthorization()
                            }
                            NotificationService.rescheduleDailyCheckIn(enabled: newValue, hour: hour, minute: minute)
                        }
                    }
                ))

                if settings.dailyReminderEnabled {
                    DatePicker(L10n.t("Giờ nhắc", en: "Reminder time"), selection: reminderTimeBinding, displayedComponents: .hourAndMinute)
                }
            }

            Section(L10n.t("Thông báo hóa đơn", en: "Bill reminders")) {
                Button(L10n.t("Cấp quyền & đồng bộ lịch nhắc", en: "Authorize & sync reminders")) {
                    Task {
                        let granted = await NotificationService.requestAuthorization()
                        await MainActor.run {
                            NotificationService.rescheduleBillReminders(for: bills, settings: settings)
                            NotificationService.rescheduleDailyCheckIn(
                                enabled: settings.dailyReminderEnabled,
                                hour: settings.dailyReminderHour,
                                minute: settings.dailyReminderMinute
                            )
                            statusText = granted
                                ? L10n.t("Đã bật thông báo nhắc hóa đơn.", en: "Bill reminders enabled.")
                                : L10n.t("Hãy bật thông báo cho Vela trong Cài đặt iPhone.", en: "Please enable notifications for Vela in iPhone Settings.")
                        }
                    }
                }
            }
        }
        .navigationTitle(L10n.t("Bảo mật & Thông báo", en: "Security & Alerts"))
        .alert(L10n.t("Thông báo", en: "Notice"), isPresented: Binding(get: { statusText != nil }, set: { if !$0 { statusText = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(statusText ?? "")
        }
    }
}

struct DataSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var transactions: [Transaction]
    @Query private var settingsList: [BudgetSettings]

    @State private var exportJSONDoc: VelaBackupDocument?
    @State private var exportCSVDoc: VelaCSVDocument?
    @State private var isExportingJSON = false
    @State private var isExportingCSV = false
    @State private var isImportingJSON = false
    @State private var pendingRestoreData: Data?
    @State private var showRestoreConfirm = false
    @State private var showDemoConfirm = false
    @State private var showResetConfirm = false
    @State private var statusAlert: String?

    private var settings: BudgetSettings {
        settingsList.first ?? BudgetSettings()
    }

    private var daysSinceLastBackup: Int? {
        guard let last = settings.lastBackupDate else { return nil }
        return Calendar.current.dateComponents([.day], from: last, to: Date()).day
    }

    private var needsBackupReminder: Bool {
        guard !transactions.isEmpty else { return false }
        guard let days = daysSinceLastBackup else { return true }
        return days >= 30
    }

    var body: some View {
        Form {
            Section(L10n.t("Sao lưu & Xuất báo cáo", en: "Backup & Export")) {
                if let last = settings.lastBackupDate {
                    HStack {
                        Text(L10n.t("Sao lưu gần nhất", en: "Last backup"))
                        Spacer()
                        Text(VelaDateFormat.fullDay(last))
                            .font(.system(size: 13))
                            .monospacedDigit()
                            .foregroundStyle(needsBackupReminder ? VelaColor.caution : VelaColor.textSecondary)
                    }
                }

                Button {
                    do {
                        let data = try BackupService.exportJSON(context: modelContext)
                        exportJSONDoc = VelaBackupDocument(data: data)
                        isExportingJSON = true
                    } catch {
                        statusAlert = error.localizedDescription
                    }
                } label: {
                    Label(L10n.t("Sao lưu dữ liệu (JSON)", en: "Export backup (JSON)"), systemImage: "square.and.arrow.up")
                }

                Button {
                    isImportingJSON = true
                } label: {
                    Label(L10n.t("Khôi phục từ JSON", en: "Restore from JSON"), systemImage: "square.and.arrow.down")
                }

                Button {
                    exportCSVDoc = VelaCSVDocument(text: BackupService.exportCSV(transactions: transactions))
                    isExportingCSV = true
                } label: {
                    Label(L10n.t("Xuất báo cáo CSV", en: "Export CSV report"), systemImage: "tablecells")
                }

                if needsBackupReminder {
                    Text(L10n.t("Đã hơn 30 ngày bạn chưa sao lưu (hoặc chưa từng sao lưu). Nên lưu file JSON vào iCloud Drive trong ứng dụng Tệp để an toàn khi đổi máy.", en: "Over 30 days since your last backup. Save a JSON backup to iCloud Drive for safety."))
                        .font(.system(size: 12))
                        .foregroundStyle(VelaColor.caution)
                } else {
                    Text(L10n.t("Lưu file vào iCloud Drive trong ứng dụng Tệp để bảo vệ dữ liệu khi đổi iPhone.", en: "Save the file to iCloud Drive in Files to keep your data safe when switching devices."))
                        .font(.system(size: 12))
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }

            Section(L10n.t("Dữ liệu trải nghiệm", en: "Sample Data")) {
                Button {
                    showDemoConfirm = true
                } label: {
                    Label(L10n.t("Nạp dữ liệu mẫu", en: "Load sample data"), systemImage: "tray.and.arrow.down")
                }
                Text(L10n.t("Hữu ích khi test trên Appetize.io hoặc máy mới. Thao tác này thay thế dữ liệu hiện có.", en: "Useful for testing on Appetize.io or a new device. Replaces existing data."))
                    .font(.system(size: 12))
                    .foregroundStyle(VelaColor.textSecondary)
            }

            Section {
                Button(role: .destructive) {
                    showResetConfirm = true
                } label: {
                    Label(L10n.t("Xóa toàn bộ dữ liệu", en: "Delete all data"), systemImage: "trash")
                }
            }
        }
        .navigationTitle(L10n.t("Sao lưu & Dữ liệu", en: "Backup & Data"))
        .fileExporter(isPresented: $isExportingJSON, document: exportJSONDoc, contentType: .json, defaultFilename: "Vela-Backup.json") { result in
            if case .success = result {
                let current = DefaultCategories.ensureSettings(in: modelContext)
                current.lastBackupDate = Date()
                try? modelContext.save()
                statusAlert = L10n.t("Đã xuất file sao lưu JSON.", en: "JSON backup exported.")
            }
        }
        .fileExporter(isPresented: $isExportingCSV, document: exportCSVDoc, contentType: .commaSeparatedText, defaultFilename: "Vela-Transactions.csv") { result in
            if case .success = result { statusAlert = L10n.t("Đã xuất báo cáo CSV.", en: "CSV report exported.") }
        }
        .fileImporter(isPresented: $isImportingJSON, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                pendingRestoreData = try Data(contentsOf: url)
                showRestoreConfirm = true
            } catch {
                statusAlert = error.localizedDescription
            }
        }
        .confirmationDialog(L10n.t("Khôi phục sẽ thay thế toàn bộ dữ liệu hiện tại.", en: "Restoring will replace all current data."), isPresented: $showRestoreConfirm, titleVisibility: .visible) {
            Button(L10n.t("Khôi phục & thay thế", en: "Restore & replace"), role: .destructive) {
                guard let data = pendingRestoreData else { return }
                pendingRestoreData = nil
                do {
                    try BackupService.importJSON(data, into: modelContext)
                    let bills = (try? modelContext.fetch(FetchDescriptor<Bill>())) ?? []
                    let restoredSettings = DefaultCategories.ensureSettings(in: modelContext)
                    NotificationService.rescheduleBillReminders(for: bills, settings: restoredSettings)
                    NotificationService.rescheduleDailyCheckIn(
                        enabled: restoredSettings.dailyReminderEnabled,
                        hour: restoredSettings.dailyReminderHour,
                        minute: restoredSettings.dailyReminderMinute
                    )
                    statusAlert = L10n.t("Đã khôi phục toàn bộ dữ liệu.", en: "All data restored.")
                } catch {
                    statusAlert = error.localizedDescription
                }
            }
            Button(L10n.t("Hủy", en: "Cancel"), role: .cancel) { pendingRestoreData = nil }
        }
        .confirmationDialog(L10n.t("Nạp dữ liệu mẫu sẽ thay thế dữ liệu hiện tại.", en: "Loading sample data will replace current data."), isPresented: $showDemoConfirm, titleVisibility: .visible) {
            Button(L10n.t("Nạp dữ liệu mẫu", en: "Load sample data")) {
                SampleDataSeeder.seedDemoData(into: modelContext)
                statusAlert = L10n.t("Đã nạp dữ liệu mẫu. Quay lại Tổng quan để trải nghiệm.", en: "Sample data loaded. Return to Overview to explore.")
            }
            Button(L10n.t("Hủy", en: "Cancel"), role: .cancel) {}
        }
        .confirmationDialog(L10n.t("Xóa toàn bộ giao dịch, ví, hóa đơn và mục tiêu?", en: "Delete all transactions, wallets, bills, and goals?"), isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button(L10n.t("Xóa toàn bộ", en: "Delete all"), role: .destructive) {
                SampleDataSeeder.clearAllData(in: modelContext)
                statusAlert = L10n.t("Đã xóa sạch dữ liệu.", en: "All data deleted.")
            }
            Button(L10n.t("Hủy", en: "Cancel"), role: .cancel) {}
        }
        .alert("Vela", isPresented: Binding(get: { statusAlert != nil }, set: { if !$0 { statusAlert = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(statusAlert ?? "")
        }
    }
}

struct AboutVelaView: View {
    @State private var isShowingOnboarding = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                VelaCard(padding: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        MonochromeIconWell(
                            systemName: "chart.line.uptrend.xyaxis",
                            size: 48,
                            iconSize: 21,
                            tint: VelaColor.accent,
                            background: VelaColor.accent.opacity(0.14)
                        )
                        Text("Vela · v1.0")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(VelaColor.textPrimary)
                        Text(L10n.t("Ứng dụng quản lý chi tiêu cá nhân miễn phí dành cho mọi người.", en: "A free, private personal finance tracker built for everyday use."))
                            .font(.system(size: 14))
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                }

                VelaGroupedCard {
                    commitmentRow(
                        symbol: "checkmark.seal",
                        title: L10n.t("Miễn phí 100%", en: "100% free"),
                        subtitle: L10n.t("Không khóa tính năng, không gói trả phí.", en: "No paywalls, no locked features.")
                    )
                    Divider().overlay(VelaColor.hairline).padding(.leading, 62)
                    commitmentRow(
                        symbol: "eye.slash",
                        title: L10n.t("Không quảng cáo", en: "No ads"),
                        subtitle: L10n.t("Trải nghiệm gọn gàng, không làm phiền.", en: "Clean, distraction-free experience.")
                    )
                    Divider().overlay(VelaColor.hairline).padding(.leading, 62)
                    commitmentRow(
                        symbol: "lock.shield",
                        title: L10n.t("Offline & Riêng tư", en: "Offline & private"),
                        subtitle: L10n.t("Không tài khoản, không máy chủ, dữ liệu nằm hoàn toàn trên iPhone của bạn.", en: "No account, no cloud server — your data stays on your iPhone.")
                    )
                }

                Button {
                    isShowingOnboarding = true
                } label: {
                    Text(L10n.t("Xem lại hướng dẫn thiết lập", en: "Replay onboarding"))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(VelaColor.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.secondarySurface))
                }
                .buttonStyle(.plain)
            }
            .padding(VelaSpacing.screenMargin)
        }
        .background(VelaColor.canvas.ignoresSafeArea())
        .navigationTitle(L10n.t("Về Vela", en: "About Vela"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isShowingOnboarding) {
            OnboardingView(onFinish: { isShowingOnboarding = false })
        }
    }

    private func commitmentRow(symbol: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            MonochromeIconWell(systemName: symbol, size: 36, iconSize: 16, tint: VelaColor.accent, background: VelaColor.accent.opacity(0.12))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(VelaColor.textPrimary)
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(VelaColor.textSecondary)
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
    }
}
