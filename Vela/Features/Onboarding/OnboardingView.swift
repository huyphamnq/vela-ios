import SwiftData
import SwiftUI
import UIKit

private enum OnboardingStage {
    case intro
    case setup
}

struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]
    @Query private var settingsList: [BudgetSettings]

    var onFinish: (() -> Void)? = nil

    @State private var stage: OnboardingStage = .intro
    @State private var setupStep: Int = 0
    @State private var languageStore = LanguageStore.shared

    @State private var bankBalanceText: String = ""
    @State private var cashBalanceText: String = ""
    @State private var includeCreditCard: Bool = false
    @State private var monthlyBudgetText: String = "10000000"
    @State private var periodStartDay: Int = 1
    @State private var selectedAppearance: AppAppearance = .system
    @State private var enableDailyReminder: Bool = true

    private let budgetPresets: [(label: String, amount: Int64)] = [
        ("5tr", 5_000_000),
        ("8tr", 8_000_000),
        ("10tr", 10_000_000),
        ("15tr", 15_000_000),
        ("20tr", 20_000_000)
    ]
    private let paydayPresets = [1, 5, 10, 25]

    private var settings: BudgetSettings {
        settingsList.first ?? BudgetSettings()
    }

    var body: some View {
        VStack(spacing: 0) {
            if stage == .intro {
                introStageView
                    .transition(.asymmetric(
                        insertion: .opacity,
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            } else {
                setupStageView
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .opacity
                    ))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VelaColor.canvas.ignoresSafeArea())
        .onAppear {
            let current = DefaultCategories.ensureSettings(in: modelContext)
            DefaultCategories.seedDefaultWallets(into: modelContext)
            monthlyBudgetText = "\(current.monthlyBudgetAmount)"
            periodStartDay = current.periodStartDay
            selectedAppearance = current.appearance
            enableDailyReminder = onFinish == nil ? true : current.dailyReminderEnabled
        }
    }

    // MARK: - Stage 1: Calm Native Welcome Screen

    private var introStageView: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    UISelectionFeedbackGenerator().selectionChanged()
                    languageStore.toggleQuickLanguage()
                } label: {
                    Text(languageStore.isEnglish ? "VI" : "EN")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(VelaColor.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(VelaColor.secondarySurface))
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.t("Đổi ngôn ngữ", en: "Switch language"))

                Spacer()
                Button(onFinish == nil ? L10n.t("Bỏ qua", en: "Skip") : L10n.t("Đóng", en: "Close")) {
                    UISelectionFeedbackGenerator().selectionChanged()
                    if let onFinish {
                        onFinish()
                    } else {
                        withAnimation(reduceMotion ? nil : VelaMotion.smooth) {
                            stage = .setup
                        }
                    }
                }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(VelaColor.textSecondary)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, VelaSpacing.screenMargin)
            .padding(.top, 8)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 32) {
                    VStack(spacing: 16) {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(VelaColor.primaryButtonFill)
                            .frame(width: 64, height: 64)
                            .overlay(
                                Image(systemName: "chart.line.uptrend.xyaxis")
                                    .font(.system(size: 28, weight: .medium))
                                    .foregroundStyle(VelaColor.primaryButtonText)
                            )

                        VStack(spacing: 8) {
                            Text(L10n.t("Chào mừng đến với Vela", en: "Welcome to Vela"))
                                .font(.system(size: 28, weight: .semibold))
                                .tracking(-0.6)
                                .foregroundStyle(VelaColor.textPrimary)
                                .multilineTextAlignment(.center)
                            Text(L10n.t("Theo dõi số dư đa ví, hóa đơn định kỳ và mức chi an toàn mỗi ngày.", en: "Track multiple wallets, recurring bills, and your daily safe-to-spend."))
                                .font(.system(size: 15))
                                .foregroundStyle(VelaColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 8)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 28)

                    VStack(alignment: .leading, spacing: 20) {
                        welcomeFeatureRow(
                            symbol: "gauge.with.dots.needle.bottom.50percent",
                            title: L10n.t("Mức chi an toàn mỗi ngày", en: "Daily safe-to-spend"),
                            description: L10n.t("Biết ngay hôm nay còn được tiêu bao nhiêu mà không lệch ngân sách.", en: "Know how much you can safely spend today without going off budget.")
                        )
                        welcomeFeatureRow(
                            symbol: "bolt",
                            title: L10n.t("Ghi thu chi trong 2 giây", en: "Log expenses in 2 seconds"),
                            description: L10n.t("Bàn phím máy tính, quét hóa đơn ảnh và gõ tự nhiên tiếng Việt.", en: "Calculator keypad, receipt photo OCR, and quick natural text.")
                        )
                        welcomeFeatureRow(
                            symbol: "calendar.badge.clock",
                            title: L10n.t("Hóa đơn & gói đăng ký", en: "Bills & subscriptions"),
                            description: L10n.t("Nhắc hạn thanh toán, quy đổi USD và theo dõi sổ nợ rõ ràng.", en: "Due-date reminders, USD conversion, and clear debt tracking.")
                        )
                    }
                    .padding(.horizontal, 4)
                }
                .padding(.horizontal, VelaSpacing.screenMargin)
            }

            VStack(spacing: 12) {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(reduceMotion ? nil : VelaMotion.smooth) {
                        stage = .setup
                    }
                } label: {
                    Text(onFinish == nil ? L10n.t("Thiết lập nhanh", en: "Quick setup") : L10n.t("Thiết lập lại", en: "Reconfigure"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(VelaColor.primaryButtonText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VelaColor.primaryButtonFill))
                }
                .buttonStyle(VelaPressScaleStyle(scale: 0.98))

                if onFinish == nil {
                    Button {
                        complete(seedDemo: true)
                    } label: {
                        Text(L10n.t("Thử với dữ liệu mẫu", en: "Try with sample data"))
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(VelaColor.accent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, VelaSpacing.screenMargin)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
    }

    private func welcomeFeatureRow(symbol: String, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            MonochromeIconWell(
                systemName: symbol,
                size: 40,
                iconSize: 18,
                tint: VelaColor.accent,
                background: VelaColor.accent.opacity(0.12)
            )
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(VelaColor.textPrimary)
                Text(description)
                    .font(.system(size: 13))
                    .foregroundStyle(VelaColor.textSecondary)
            }
        }
    }

    // MARK: - Stage 2: 2-Step Fast Setup

    private var setupStageView: some View {
        VStack(spacing: 20) {
            HStack {
                HStack(spacing: 6) {
                    ForEach(0..<2, id: \.self) { idx in
                        Capsule()
                            .fill(idx == setupStep ? VelaColor.accent : VelaColor.secondarySurface)
                            .frame(width: idx == setupStep ? 24 : 8, height: 6)
                            .animation(reduceMotion ? nil : VelaMotion.snappy, value: setupStep)
                    }
                }
                Spacer()
                Button(L10n.t("Bỏ qua", en: "Skip")) {
                    if let onFinish {
                        onFinish()
                    } else {
                        complete(seedDemo: false)
                    }
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(VelaColor.textSecondary)
                .buttonStyle(VelaPressScaleStyle(scale: 0.94))
            }
            .padding(.top, 12)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    if setupStep == 0 {
                        setupWalletsAndBudget
                    } else {
                        setupAppearanceAndReminder
                    }
                }
                .padding(.top, 4)
            }

            HStack(spacing: 12) {
                GlassCircleButton(systemName: "chevron.left", accessibilityLabel: L10n.t("Quay lại", en: "Back"), size: 52) {
                    withAnimation(reduceMotion ? nil : VelaMotion.smooth) {
                        if setupStep > 0 {
                            setupStep -= 1
                        } else {
                            stage = .intro
                        }
                    }
                }

                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    if setupStep == 0 {
                        withAnimation(reduceMotion ? nil : VelaMotion.smooth) {
                            setupStep = 1
                        }
                    } else {
                        complete(seedDemo: false)
                    }
                } label: {
                    Text(setupStep == 0 ? L10n.t("Tiếp tục", en: "Continue") : (onFinish == nil ? L10n.t("Bắt đầu dùng Vela", en: "Start using Vela") : L10n.t("Lưu thiết lập", en: "Save setup")))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(VelaColor.primaryButtonText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VelaColor.primaryButtonFill))
                }
                .buttonStyle(VelaPressScaleStyle(scale: 0.97))
            }
        }
        .padding(.horizontal, VelaSpacing.screenMargin)
        .padding(.bottom, 18)
    }

    private var setupWalletsAndBudget: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("Ví & Hạn mức", en: "Wallets & Budget"))
                    .font(.system(size: 28, weight: .semibold))
                    .tracking(-0.6)
                    .foregroundStyle(VelaColor.textPrimary)
                Text(L10n.t("Có thể để trống hoặc chỉnh lại bất cứ lúc nào trong Cài đặt.", en: "Leave blank or adjust anytime in Settings."))
                    .font(.system(size: 14))
                    .foregroundStyle(VelaColor.textSecondary)
            }

            VelaCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L10n.t("Số dư ban đầu", en: "Starting balance"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                    balanceField(title: L10n.t("Ngân hàng", en: "Bank"), symbol: "building.columns", placeholder: L10n.t("Ví dụ: 5tr", en: "e.g. 5tr"), text: $bankBalanceText)
                    Divider().overlay(VelaColor.hairline)
                    balanceField(title: L10n.t("Tiền mặt", en: "Cash"), symbol: "banknote", placeholder: L10n.t("Ví dụ: 500k", en: "e.g. 500k"), text: $cashBalanceText)
                    Divider().overlay(VelaColor.hairline)
                    Toggle(isOn: $includeCreditCard) {
                        HStack(spacing: 10) {
                            MonochromeIconWell(systemName: "creditcard", size: 34, iconSize: 15)
                            Text(L10n.t("Thêm ví Thẻ tín dụng", en: "Add Credit Card wallet"))
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(VelaColor.textPrimary)
                        }
                    }
                    .tint(VelaColor.accent)
                }
            }

            VelaCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L10n.t("Hạn mức chi tiêu mỗi tháng", en: "Monthly spending budget"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)

                    TextField("10000000", text: $monthlyBudgetText)
                        .font(.system(size: 22, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.secondarySurface))

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(budgetPresets, id: \.amount) { preset in
                                let isActive = VNDFormatter.parseAmount(monthlyBudgetText) == preset.amount
                                Button {
                                    UISelectionFeedbackGenerator().selectionChanged()
                                    monthlyBudgetText = "\(preset.amount)"
                                } label: {
                                    Text(preset.label)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(isActive ? VelaColor.primaryButtonText : VelaColor.textPrimary)
                                        .padding(.horizontal, 14)
                                        .frame(height: 36)
                                        .background(RoundedRectangle(cornerRadius: VelaRadius.control, style: .continuous).fill(isActive ? VelaColor.primaryButtonFill : VelaColor.secondarySurface))
                                }
                                .buttonStyle(VelaPressScaleStyle(scale: 0.94))
                            }
                        }
                    }

                    Divider().overlay(VelaColor.hairline)

                    Text(L10n.t("Ngày nhận lương", en: "Payday start"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)

                    HStack(spacing: 8) {
                        ForEach(paydayPresets, id: \.self) { day in
                            let isActive = periodStartDay == day
                            Button {
                                UISelectionFeedbackGenerator().selectionChanged()
                                periodStartDay = day
                            } label: {
                                Text(L10n.t("Ngày \(day)", en: "Day \(day)"))
                                    .font(.system(size: 12.5, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(isActive ? VelaColor.primaryButtonText : VelaColor.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 36)
                                    .background(RoundedRectangle(cornerRadius: VelaRadius.control, style: .continuous).fill(isActive ? VelaColor.primaryButtonFill : VelaColor.secondarySurface))
                            }
                            .buttonStyle(VelaPressScaleStyle(scale: 0.94))
                        }
                    }
                }
            }
        }
    }

    private var setupAppearanceAndReminder: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("Giao diện & Thói quen", en: "Appearance & Habits"))
                    .font(.system(size: 28, weight: .semibold))
                    .tracking(-0.6)
                    .foregroundStyle(VelaColor.textPrimary)
                Text(L10n.t("Một lời nhắc nhẹ mỗi tối giúp bạn giữ sổ chi đều đặn hơn.", en: "A gentle nightly reminder helps keep your ledger up to date."))
                    .font(.system(size: 14))
                    .foregroundStyle(VelaColor.textSecondary)
            }

            VelaCard(padding: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L10n.t("Chế độ màu", en: "Appearance"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)

                    Picker(L10n.t("Giao diện", en: "Appearance"), selection: $selectedAppearance) {
                        ForEach(AppAppearance.allCases, id: \.self) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: selectedAppearance) { _, newValue in
                        settings.appearance = newValue
                        try? modelContext.save()
                    }
                }
            }

            VelaCard(padding: 18) {
                Toggle(isOn: $enableDailyReminder) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t("Nhắc ghi chi tiêu mỗi tối", en: "Nightly spending reminder"))
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(VelaColor.textPrimary)
                        Text(L10n.t("Thông báo nhẹ lúc 21:00 · Đổi giờ trong Cài đặt", en: "Gentle alert at 21:00 · Change in Settings"))
                            .font(.system(size: 12))
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                }
                .tint(VelaColor.accent)
            }

            if onFinish == nil {
                Button {
                    complete(seedDemo: true)
                } label: {
                    Text(L10n.t("Thử trước với dữ liệu mẫu", en: "Try with sample data"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(VelaColor.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.secondarySurface))
                }
                .buttonStyle(VelaPressScaleStyle(scale: 0.96))
            }
        }
    }

    private func balanceField(title: String, symbol: String, placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 10) {
            MonochromeIconWell(systemName: symbol, size: 34, iconSize: 15)
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(VelaColor.textPrimary)
            Spacer()
            TextField(placeholder, text: text)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 15, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(VelaColor.textPrimary)
                .frame(maxWidth: 130)
        }
    }

    private func complete(seedDemo: Bool) {
        if seedDemo {
            SampleDataSeeder.seedDemoData(into: modelContext)
        } else {
            let current = DefaultCategories.ensureSettings(in: modelContext)
            DefaultCategories.seedDefaultWallets(into: modelContext)
            let refreshedWallets = (try? modelContext.fetch(FetchDescriptor<Wallet>())) ?? wallets

            if let bankBal = VNDFormatter.parseAmount(bankBalanceText), bankBal >= 0,
               let bankWallet = refreshedWallets.first(where: { $0.kind == .bank }) {
                bankWallet.initialBalance = bankBal
            }
            if let cashBal = VNDFormatter.parseAmount(cashBalanceText), cashBal >= 0,
               let cashWallet = refreshedWallets.first(where: { $0.kind == .cash }) {
                cashWallet.initialBalance = cashBal
            }
            if includeCreditCard && !refreshedWallets.contains(where: { $0.kind == .creditCard }) {
                modelContext.insert(Wallet(name: "Thẻ tín dụng", kind: .creditCard, initialBalance: 0, sortOrder: refreshedWallets.count))
            }

            if let budget = VNDFormatter.parseAmount(monthlyBudgetText), budget > 0 {
                current.monthlyBudgetAmount = budget
            }
            current.periodStartDay = periodStartDay
            current.appearance = selectedAppearance
            current.dailyReminderEnabled = enableDailyReminder
            current.hasCompletedOnboarding = true
            try? modelContext.save()
        }

        let current = DefaultCategories.ensureSettings(in: modelContext)
        if enableDailyReminder {
            let hour = current.dailyReminderHour
            let minute = current.dailyReminderMinute
            Task {
                _ = await NotificationService.requestAuthorization()
                NotificationService.rescheduleDailyCheckIn(enabled: true, hour: hour, minute: minute)
            }
        }
        onFinish?()
    }
}
