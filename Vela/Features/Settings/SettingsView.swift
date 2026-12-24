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
                                    Text("Miễn phí · Offline · v1.0")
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
                    settingsGroup(title: "Quản lý tài chính") {
                        settingsRowLink(
                            symbol: "wallet.pass",
                            title: "Ví & Tài khoản",
                            detail: "\(wallets.filter { !$0.isArchived }.count) ví"
                        ) {
                            WalletsSettingsView()
                        }
                        settingsDivider
                        settingsRowLink(
                            symbol: "square.grid.2x2",
                            title: "Danh mục thu chi",
                            detail: "\(categories.filter { !$0.isHidden }.count) mục"
                        ) {
                            CategoriesSettingsView()
                        }
                        settingsDivider
                        settingsRowLink(
                            symbol: "slider.horizontal.3",
                            title: "Ngân sách & Kỳ lương",
                            detail: "Ngày \(settings.periodStartDay)"
                        ) {
                            BudgetSettingsView()
                        }
                    }

                    // Group 2: Giao diện & Bảo mật
                    settingsGroup(title: "Giao diện & Bảo mật") {
                        settingsRowLink(
                            symbol: "circle.lefthalf.filled",
                            title: "Giao diện",
                            detail: settings.appearance.displayName
                        ) {
                            AppearanceSettingsView()
                        }
                        settingsDivider
                        settingsRowLink(
                            symbol: "lock.shield",
                            title: "Bảo mật & Thông báo",
                            detail: settings.appLockEnabled ? "Face ID bật" : "Tắt"
                        ) {
                            SecuritySettingsView()
                        }
                    }

                    // Group 3: Dữ liệu
                    settingsGroup(title: "Dữ liệu") {
                        settingsRowLink(
                            symbol: "externaldrive",
                            title: "Sao lưu & Dữ liệu",
                            detail: needsBackupReminder ? "Nên sao lưu" : "JSON · CSV · Mẫu",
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
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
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
