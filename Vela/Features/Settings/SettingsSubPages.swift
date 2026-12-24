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
            Section("Ví đang sử dụng") {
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
                                    Text(wallet.name)
                                        .foregroundStyle(VelaColor.textPrimary)
                                    if wallet.isDefault {
                                        Text("Mặc định")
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
                Section("Ví đã lưu trữ") {
                    ForEach(archived) { wallet in
                        HStack(spacing: 12) {
                            Image(systemName: wallet.sfSymbol)
                                .foregroundStyle(VelaColor.textTertiary)
                                .frame(width: 24)
                            Text(wallet.name)
                                .foregroundStyle(VelaColor.textSecondary)
                            Spacer()
                            Button("Khôi phục") {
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
                    Label("Thêm ví mới", systemImage: "plus.circle")
                }
            }
        }
        .navigationTitle("Ví & Tài khoản")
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
                Picker("Loại", selection: $selectedKind) {
                    Text("Chi tiêu").tag(TransactionType.expense)
                    Text("Thu nhập").tag(TransactionType.income)
                }
                .pickerStyle(.segmented)
            }

            Section("Danh mục") {
                ForEach(filtered) { category in
                    HStack(spacing: 12) {
                        Image(systemName: category.sfSymbol)
                            .foregroundStyle(category.isHidden ? VelaColor.textTertiary : VelaColor.textPrimary)
                            .frame(width: 24)
                        Text(category.name)
                            .foregroundStyle(category.isHidden ? VelaColor.textTertiary : VelaColor.textPrimary)
                        Spacer()
                        Button(category.isHidden ? "Hiện" : "Ẩn") {
                            category.isHidden.toggle()
                            try? modelContext.save()
                        }
                        .font(.system(size: 13))
                        .foregroundStyle(VelaColor.accent)
                    }
                    .swipeActions {
                        if !category.isDefault {
                            Button("Xóa", role: .destructive) {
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
                    Label("Thêm danh mục mới", systemImage: "plus.circle")
                }
            }
        }
        .navigationTitle("Danh mục thu chi")
        .sheet(isPresented: $isShowingAdd) {
            NavigationStack {
                Form {
                    Section("Thông tin") {
                        TextField("Tên danh mục", text: $newName)
                    }
                    Section("Biểu tượng") {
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
                .navigationTitle("Danh mục mới")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Hủy") { isShowingAdd = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Thêm") {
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
    @State private var budgetText = ""
    @State private var usdRateText = ""

    private var settings: BudgetSettings {
        settingsList.first ?? BudgetSettings()
    }

    var body: some View {
        Form {
            Section("Cách tính hạn mức kỳ") {
                Picker("Nguồn chi kỳ này", selection: Binding(
                    get: { settings.sourceMode },
                    set: { settings.sourceMode = $0; try? modelContext.save() }
                )) {
                    ForEach(BudgetSourceMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }

                if settings.sourceMode == .fixedBudget {
                    HStack {
                        Text("Hạn mức tháng")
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

            Section("Kỳ lương & nhắc lịch") {
                Stepper(
                    "Ngày bắt đầu kỳ: \(settings.periodStartDay)",
                    value: Binding(
                        get: { settings.periodStartDay },
                        set: { settings.periodStartDay = $0; try? modelContext.save() }
                    ),
                    in: 1...31
                )

                Stepper(
                    "Cảnh báo sắp hạn: \(settings.dueSoonWindowDays) ngày",
                    value: Binding(
                        get: { settings.dueSoonWindowDays },
                        set: { settings.dueSoonWindowDays = $0; try? modelContext.save() }
                    ),
                    in: 3...14
                )
            }

            Section("Quy đổi ngoại tệ (Gói USD)") {
                HStack {
                    Text("Tỷ giá USD/VND")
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
                    "Phí ngoại tệ thẻ: \(String(format: "%.1f", settings.foreignCardFeePercent))%",
                    value: Binding(
                        get: { settings.foreignCardFeePercent },
                        set: { settings.foreignCardFeePercent = $0; try? modelContext.save() }
                    ),
                    in: 0.0...6.0,
                    step: 0.5
                )
            }
        }
        .navigationTitle("Ngân sách & Kỳ lương")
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

    private var settings: BudgetSettings {
        settingsList.first ?? BudgetSettings()
    }

    var body: some View {
        Form {
            Section("Chế độ màu") {
                Picker("Giao diện", selection: Binding(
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

            Section("Riêng tư") {
                Toggle("Ẩn số dư khi mở app", isOn: Binding(
                    get: { settings.hideBalancesByDefault },
                    set: { settings.hideBalancesByDefault = $0; try? modelContext.save() }
                ))
            }
        }
        .navigationTitle("Giao diện")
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
            Section("Bảo vệ ứng dụng") {
                Toggle("Khóa app bằng Face ID", isOn: Binding(
                    get: { settings.appLockEnabled },
                    set: { settings.appLockEnabled = $0; try? modelContext.save() }
                ))
            }

            Section("Nhắc ghi chép mỗi tối") {
                Toggle("Nhắc ghi chi tiêu hằng ngày", isOn: Binding(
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
                    DatePicker("Giờ nhắc", selection: reminderTimeBinding, displayedComponents: .hourAndMinute)
                }
            }

            Section("Thông báo hóa đơn") {
                Button("Cấp quyền & đồng bộ lịch nhắc") {
                    Task {
                        let granted = await NotificationService.requestAuthorization()
                        await MainActor.run {
                            NotificationService.rescheduleBillReminders(for: bills)
                            NotificationService.rescheduleDailyCheckIn(
                                enabled: settings.dailyReminderEnabled,
                                hour: settings.dailyReminderHour,
                                minute: settings.dailyReminderMinute
                            )
                            statusText = granted ? "Đã bật thông báo nhắc hóa đơn." : "Hãy bật thông báo cho Vela trong Cài đặt iPhone."
                        }
                    }
                }
            }
        }
        .navigationTitle("Bảo mật & Thông báo")
        .alert("Thông báo", isPresented: Binding(get: { statusText != nil }, set: { if !$0 { statusText = nil } })) {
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
            Section("Sao lưu & Xuất báo cáo") {
                if let last = settings.lastBackupDate {
                    HStack {
                        Text("Sao lưu gần nhất")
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
                    Label("Sao lưu dữ liệu (JSON)", systemImage: "square.and.arrow.up")
                }

                Button {
                    isImportingJSON = true
                } label: {
                    Label("Khôi phục từ JSON", systemImage: "square.and.arrow.down")
                }

                Button {
                    exportCSVDoc = VelaCSVDocument(text: BackupService.exportCSV(transactions: transactions))
                    isExportingCSV = true
                } label: {
                    Label("Xuất báo cáo CSV", systemImage: "tablecells")
                }

                if needsBackupReminder {
                    Text("Đã hơn 30 ngày bạn chưa sao lưu (hoặc chưa từng sao lưu). Nên lưu file JSON vào iCloud Drive trong ứng dụng Tệp để an toàn khi đổi máy.")
                        .font(.system(size: 12))
                        .foregroundStyle(VelaColor.caution)
                } else {
                    Text("Lưu file vào iCloud Drive trong ứng dụng Tệp để bảo vệ dữ liệu khi đổi iPhone.")
                        .font(.system(size: 12))
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }

            Section("Dữ liệu trải nghiệm") {
                Button {
                    showDemoConfirm = true
                } label: {
                    Label("Nạp dữ liệu mẫu", systemImage: "tray.and.arrow.down")
                }
                Text("Hữu ích khi test trên Appetize.io hoặc máy mới. Thao tác này thay thế dữ liệu hiện có.")
                    .font(.system(size: 12))
                    .foregroundStyle(VelaColor.textSecondary)
            }

            Section {
                Button(role: .destructive) {
                    showResetConfirm = true
                } label: {
                    Label("Xóa toàn bộ dữ liệu", systemImage: "trash")
                }
            }
        }
        .navigationTitle("Sao lưu & Dữ liệu")
        .fileExporter(isPresented: $isExportingJSON, document: exportJSONDoc, contentType: .json, defaultFilename: "Vela-Backup.json") { result in
            if case .success = result {
                let current = DefaultCategories.ensureSettings(in: modelContext)
                current.lastBackupDate = Date()
                try? modelContext.save()
                statusAlert = "Đã xuất file sao lưu JSON."
            }
        }
        .fileExporter(isPresented: $isExportingCSV, document: exportCSVDoc, contentType: .commaSeparatedText, defaultFilename: "Vela-Transactions.csv") { result in
            if case .success = result { statusAlert = "Đã xuất báo cáo CSV." }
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
        .confirmationDialog("Khôi phục sẽ thay thế toàn bộ dữ liệu hiện tại.", isPresented: $showRestoreConfirm, titleVisibility: .visible) {
            Button("Khôi phục & thay thế", role: .destructive) {
                guard let data = pendingRestoreData else { return }
                pendingRestoreData = nil
                do {
                    try BackupService.importJSON(data, into: modelContext)
                    let bills = (try? modelContext.fetch(FetchDescriptor<Bill>())) ?? []
                    NotificationService.rescheduleBillReminders(for: bills)
                    statusAlert = "Đã khôi phục toàn bộ dữ liệu."
                } catch {
                    statusAlert = error.localizedDescription
                }
            }
            Button("Hủy", role: .cancel) { pendingRestoreData = nil }
        }
        .confirmationDialog("Nạp dữ liệu mẫu sẽ thay thế dữ liệu hiện tại.", isPresented: $showDemoConfirm, titleVisibility: .visible) {
            Button("Nạp dữ liệu mẫu") {
                SampleDataSeeder.seedDemoData(into: modelContext)
                statusAlert = "Đã nạp dữ liệu mẫu. Quay lại Tổng quan để trải nghiệm."
            }
            Button("Hủy", role: .cancel) {}
        }
        .confirmationDialog("Xóa toàn bộ giao dịch, ví, hóa đơn và mục tiêu?", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("Xóa toàn bộ", role: .destructive) {
                SampleDataSeeder.clearAllData(in: modelContext)
                statusAlert = "Đã xóa sạch dữ liệu."
            }
            Button("Hủy", role: .cancel) {}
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
                        Text("Ứng dụng quản lý chi tiêu cá nhân miễn phí dành cho mọi người.")
                            .font(.system(size: 14))
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                }

                VelaGroupedCard {
                    commitmentRow(
                        symbol: "checkmark.seal",
                        title: "Miễn phí 100%",
                        subtitle: "Không khóa tính năng, không gói trả phí."
                    )
                    Divider().overlay(VelaColor.hairline).padding(.leading, 62)
                    commitmentRow(
                        symbol: "eye.slash",
                        title: "Không quảng cáo",
                        subtitle: "Trải nghiệm gọn gàng, không làm phiền."
                    )
                    Divider().overlay(VelaColor.hairline).padding(.leading, 62)
                    commitmentRow(
                        symbol: "lock.shield",
                        title: "Offline & Riêng tư",
                        subtitle: "Không tài khoản, không máy chủ, dữ liệu nằm hoàn toàn trên iPhone của bạn."
                    )
                }

                Button {
                    isShowingOnboarding = true
                } label: {
                    Text("Xem lại hướng dẫn thiết lập")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(VelaColor.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Capsule().fill(VelaColor.secondarySurface))
                }
                .buttonStyle(.plain)
            }
            .padding(VelaSpacing.screenMargin)
        }
        .background(VelaColor.canvas.ignoresSafeArea())
        .navigationTitle("Về Vela")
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
