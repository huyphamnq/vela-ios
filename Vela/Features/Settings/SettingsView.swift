import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct VelaBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data = Data()) { self.data = data }
    init(configuration: ReadConfiguration) throws { self.data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct VelaCSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    var text: String

    init(text: String = "") { self.text = text }
    init(configuration: ReadConfiguration) throws {
        self.text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var wallets: [Wallet]
    @Query private var categories: [Category]
    @Query private var transactions: [Transaction]
    @Query private var settingsList: [BudgetSettings]

    private var settings: BudgetSettings {
        settingsList.first ?? BudgetSettings()
    }

    private var needsBackupReminder: Bool {
        guard !transactions.isEmpty else { return false }
        guard let last = settings.lastBackupDate else { return true }
        return (Calendar.current.dateComponents([.day], from: last, to: Date()).day ?? 0) >= 30
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    // Header Card
                    NavigationLink(destination: AboutVelaView()) {
                        VelaCard(radius: VelaRadius.card, padding: 16) {
                            HStack(spacing: 14) {
                                MonochromeIconWell(
                                    systemName: "chart.line.uptrend.xyaxis",
                                    size: 46,
                                    iconSize: 20,
                                    tint: VelaColor.accent,
                                    background: VelaColor.accent.opacity(0.14)
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Vela")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(VelaColor.textPrimary)
                                    Text(L10n.t("Miễn phí · Offline · v1.0", en: "Free · Offline · v1.0"))
                                        .font(.system(size: 13))
                                        .foregroundStyle(VelaColor.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(VelaColor.textTertiary)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    // Group 1: Quản lý tài chính
                    settingsGroup(title: L10n.t("Quản lý tài chính", en: "Finance")) {
                        settingsRowLink(
                            symbol: "wallet.pass",
                            title: L10n.t("Ví & Tài khoản", en: "Wallets & Accounts"),
                            detail: L10n.t("\(wallets.filter { !$0.isArchived }.count) ví", en: "\(wallets.filter { !$0.isArchived }.count) wallets")
                        ) {
                            WalletsSettingsView()
                        }
                        settingsDivider
                        settingsRowLink(
                            symbol: "square.grid.2x2",
                            title: L10n.t("Danh mục thu chi", en: "Categories"),
                            detail: L10n.t("\(categories.filter { !$0.isHidden }.count) mục", en: "\(categories.filter { !$0.isHidden }.count) active")
                        ) {
                            CategoriesSettingsView()
                        }
                        settingsDivider
                        settingsRowLink(
                            symbol: "slider.horizontal.3",
                            title: L10n.t("Ngân sách & Kỳ lương", en: "Budget & Payday"),
                            detail: L10n.t("Ngày \(settings.periodStartDay)", en: "Day \(settings.periodStartDay)")
                        ) {
                            BudgetSettingsView()
                        }
                    }

                    // Group 2: Giao diện & Bảo mật
                    settingsGroup(title: L10n.t("Giao diện & Bảo mật", en: "Appearance & Security")) {
                        settingsRowLink(
                            symbol: "circle.lefthalf.filled",
                            title: L10n.t("Giao diện & Ngôn ngữ", en: "Appearance & Language"),
                            detail: "\(settings.appearance.displayName) · \(LanguageStore.shared.isEnglish ? "EN" : "VI")"
                        ) {
                            AppearanceSettingsView()
                        }
                        settingsDivider
                        settingsRowLink(
                            symbol: "lock.shield",
                            title: L10n.t("Bảo mật & Thông báo", en: "Security & Alerts"),
                            detail: settings.appLockEnabled ? L10n.t("Face ID bật", en: "Face ID on") : L10n.t("Tắt", en: "Off")
                        ) {
                            SecuritySettingsView()
                        }
                    }

                    // Group 3: Dữ liệu
                    settingsGroup(title: L10n.t("Dữ liệu", en: "Data")) {
                        settingsRowLink(
                            symbol: "externaldrive",
                            title: L10n.t("Sao lưu & Dữ liệu", en: "Backup & Data"),
                            detail: needsBackupReminder ? L10n.t("Nên sao lưu", en: "Backup due") : L10n.t("JSON · CSV · Mẫu", en: "JSON · CSV · Demo"),
                            detailColor: needsBackupReminder ? VelaColor.caution : VelaColor.textSecondary
                        ) {
                            DataSettingsView()
                        }
                    }
                }
                .padding(.horizontal, VelaSpacing.screenMargin)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .background(VelaColor.canvas.ignoresSafeArea())
            .navigationTitle(L10n.t("Cài đặt", en: "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("Xong", en: "Done")) { dismiss() }
                }
            }
            .onAppear {
                _ = DefaultCategories.ensureSettings(in: modelContext)
                DefaultCategories.seedDefaultWallets(into: modelContext)
            }
        }
    }

    private func settingsGroup<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(VelaColor.textSecondary)
                .padding(.leading, 4)

            VelaGroupedCard {
                content()
            }
        }
    }

    private func settingsRowLink<Dest: View>(
        symbol: String,
        title: String,
        detail: String,
        detailColor: Color = VelaColor.textSecondary,
        @ViewBuilder destination: () -> Dest
    ) -> some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 12) {
                MonochromeIconWell(systemName: symbol, size: 34, iconSize: 15)
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(detailColor)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(VelaColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var settingsDivider: some View {
        Divider().overlay(VelaColor.hairline).padding(.leading, 60)
    }
}
