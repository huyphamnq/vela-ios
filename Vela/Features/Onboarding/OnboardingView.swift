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
                Spacer()
                Button(onFinish == nil ? "Bỏ qua" : "Đóng") {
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
                            Text("Chào mừng đến với Vela")
                                .font(.system(size: 28, weight: .semibold))
                                .tracking(-0.6)
                                .foregroundStyle(VelaColor.textPrimary)
                                .multilineTextAlignment(.center)
                            Text("Theo dõi số dư đa ví, hóa đơn định kỳ và mức chi an toàn mỗi ngày.")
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
                            title: "Mức chi an toàn mỗi ngày",
                            description: "Biết ngay hôm nay còn được tiêu bao nhiêu mà không lệch ngân sách."
                        )
                        welcomeFeatureRow(
                            symbol: "bolt",
                            title: "Ghi thu chi trong 2 giây",
                            description: "Bàn phím máy tính tích hợp, gõ tự nhiên tiếng Việt và chia nhóm."
                        )
                        welcomeFeatureRow(
                            symbol: "calendar.badge.clock",
                            title: "Hóa đơn & gói đăng ký",
                            description: "Nhắc hạn thanh toán, quy đổi USD và theo dõi sổ nợ rõ ràng."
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
                    Text(onFinish == nil ? "Thiết lập nhanh" : "Thiết lập lại")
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
                        Text("Thử với dữ liệu mẫu")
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
                Button("Bỏ qua") {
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
                GlassCircleButton(systemName: "chevron.left", accessibilityLabel: "Quay lại", size: 52) {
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
                    Text(setupStep == 0 ? "Tiếp tục" : (onFinish == nil ? "Bắt đầu dùng Vela" : "Lưu thiết lập"))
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
                Text("Ví & Hạn mức")
                    .font(.system(size: 28, weight: .semibold))
                    .tracking(-0.6)
                    .foregroundStyle(VelaColor.textPrimary)
                Text("Có thể để trống hoặc chỉnh lại bất cứ lúc nào trong Cài đặt.")
                    .font(.system(size: 14))
                    .foregroundStyle(VelaColor.textSecondary)
            }

            VelaCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Số dư ban đầu")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                    balanceField(title: "Ngân hàng", symbol: "building.columns", placeholder: "Ví dụ: 5tr", text: $bankBalanceText)
                    Divider().overlay(VelaColor.hairline)
                    balanceField(title: "Tiền mặt", symbol: "banknote", placeholder: "Ví dụ: 500k", text: $cashBalanceText)
                    Divider().overlay(VelaColor.hairline)
                    Toggle(isOn: $includeCreditCard) {
                        HStack(spacing: 10) {
                            MonochromeIconWell(systemName: "creditcard", size: 34, iconSize: 15)
                            Text("Thêm ví Thẻ tín dụng")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(VelaColor.textPrimary)
                        }
                    }
                    .tint(VelaColor.accent)
                }
            }

            VelaCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Hạn mức chi tiêu mỗi tháng")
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

                    Text("Ngày nhận lương")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)

                    HStack(spacing: 8) {
                        ForEach(paydayPresets, id: \.self) { day in
                            let isActive = periodStartDay == day
                            Button {
                                UISelectionFeedbackGenerator().selectionChanged()
                                periodStartDay = day
                            } label: {
                                Text("Ngày \(day)")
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
                Text("Giao diện & Thói quen")
                    .font(.system(size: 28, weight: .semibold))
                    .tracking(-0.6)
                    .foregroundStyle(VelaColor.textPrimary)
                Text("Một lời nhắc nhẹ mỗi tối giúp bạn giữ sổ chi đều đặn hơn.")
                    .font(.system(size: 14))
                    .foregroundStyle(VelaColor.textSecondary)
            }

            VelaCard(padding: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Chế độ màu")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)

                    Picker("Giao diện", selection: $selectedAppearance) {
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
                        Text("Nhắc ghi chi tiêu mỗi tối")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(VelaColor.textPrimary)
                        Text("Thông báo nhẹ lúc 21:00 · Đổi giờ trong Cài đặt")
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
                    Text("Thử trước với dữ liệu mẫu")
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
