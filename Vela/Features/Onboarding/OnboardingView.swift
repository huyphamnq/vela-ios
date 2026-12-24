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
    @State private var introPage: Int = 0
    @State private var setupStep: Int = 0

    @State private var bankBalanceText: String = ""
    @State private var cashBalanceText: String = ""
    @State private var includeCreditCard: Bool = false
    @State private var monthlyBudgetText: String = "10000000"
    @State private var periodStartDay: Int = 1
    @State private var selectedAppearance: AppAppearance = .dark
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

    // MARK: - Stage 1: 3 Animated Intro Slides

    private var introStageView: some View {
        VStack(spacing: 20) {
            // Top progress indicators + Skip
            HStack {
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { idx in
                        Capsule()
                            .fill(idx == introPage ? VelaColor.accent : VelaColor.secondarySurface)
                            .frame(width: idx == introPage ? 26 : 8, height: 6)
                            .animation(reduceMotion ? nil : VelaMotion.snappy, value: introPage)
                    }
                }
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
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(VelaColor.textSecondary)
                .buttonStyle(VelaPressScaleStyle(scale: 0.94))
            }
            .padding(.horizontal, VelaSpacing.screenMargin)
            .padding(.top, 12)

            // Swipeable Intro Slides
            TabView(selection: $introPage) {
                introSlideCashflow.tag(0)
                introSlideSplit.tag(1)
                introSlideSubscriptions.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .onChange(of: introPage) { _, _ in
                UISelectionFeedbackGenerator().selectionChanged()
            }

            // Bottom Next / Get Started CTA
            VStack(spacing: 12) {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    if introPage < 2 {
                        withAnimation(reduceMotion ? nil : VelaMotion.smooth) {
                            introPage += 1
                        }
                    } else {
                        withAnimation(reduceMotion ? nil : VelaMotion.smooth) {
                            stage = .setup
                        }
                    }
                } label: {
                    Text(introPage < 2 ? "Tiếp tục" : (onFinish == nil ? "Thiết lập nhanh" : "Thiết lập lại"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(VelaColor.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(Capsule().fill(VelaColor.accent))
                }
                .buttonStyle(VelaPressScaleStyle(scale: 0.97))

                if introPage == 2 && onFinish == nil {
                    Button {
                        complete(seedDemo: true)
                    } label: {
                        Text("Thử trước với dữ liệu mẫu")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                    .buttonStyle(VelaPressScaleStyle(scale: 0.96))
                }
            }
            .padding(.horizontal, VelaSpacing.screenMargin)
            .padding(.bottom, 18)
        }
    }

    private var introSlideCashflow: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 10)
            Group {
                if reduceMotion {
                    cashflowMockCard(expanded: false)
                } else {
                    PhaseAnimator([false, true]) { pulse in
                        cashflowMockCard(expanded: pulse)
                    } animation: { _ in
                        .easeInOut(duration: 2.4)
                    }
                }
            }
            .padding(.horizontal, VelaSpacing.screenMargin)

            VStack(spacing: 10) {
                Text("Nắm trọn dòng tiền,\nnhìn là hiểu ngay.")
                    .font(.system(size: 30, weight: .semibold))
                    .tracking(-0.8)
                    .foregroundStyle(VelaColor.textPrimary)
                    .multilineTextAlignment(.center)
                Text("Theo dõi đa ví, lịch chi tiêu và mức chi an toàn mỗi ngày.")
                    .font(.system(size: 15))
                    .foregroundStyle(VelaColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }
            Spacer(minLength: 16)
        }
    }

    private func cashflowMockCard(expanded: Bool) -> some View {
        VelaGlassHeroCard(radius: 24, padding: 22) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Tổng số dư")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer()
                    StatusPill(
                        text: expanded ? "Hôm nay 420k" : "Hôm nay 365k",
                        tint: VelaColor.accent,
                        background: VelaColor.accent.opacity(0.14),
                        showDot: true
                    )
                }
                VNDAmountText(
                    amount: expanded ? 20_900_000 : 18_500_000,
                    fontSize: 34,
                    weight: .semibold
                )
                HStack(spacing: 12) {
                    miniStatPill(label: "Thu", value: "+24,0tr", color: VelaColor.positive)
                    miniStatPill(label: "Chi", value: "-5,5tr", color: VelaColor.textPrimary)
                }
            }
        }
        .offset(y: expanded ? -4 : 4)
        .scaleEffect(expanded ? 1.015 : 0.995)
    }

    private var introSlideSplit: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 10)
            Group {
                if reduceMotion {
                    splitMockCard(splitActive: true)
                } else {
                    PhaseAnimator([false, true]) { pulse in
                        splitMockCard(splitActive: pulse)
                    } animation: { _ in
                        .spring(response: 0.9, dampingFraction: 0.78)
                    }
                }
            }
            .padding(.horizontal, VelaSpacing.screenMargin)

            VStack(spacing: 10) {
                Text("Ghi trong 2 giây.\nChia nhóm cực gọn.")
                    .font(.system(size: 30, weight: .semibold))
                    .tracking(-0.8)
                    .foregroundStyle(VelaColor.textPrimary)
                    .multilineTextAlignment(.center)
                Text("Bàn phím máy tính mượt tay, tự tách phần bạn và Sổ nợ.")
                    .font(.system(size: 15))
                    .foregroundStyle(VelaColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }
            Spacer(minLength: 16)
        }
    }

    private func splitMockCard(splitActive: Bool) -> some View {
        VelaGlassHeroCard(radius: 24, padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    MonochromeIconWell(systemName: "fork.knife", size: 42, iconSize: 18)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ăn tối nhóm")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(VelaColor.textPrimary)
                        Text("Vietcombank · Hôm nay")
                            .font(.system(size: 12))
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                    Spacer()
                    Text("÷4")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(splitActive ? VelaColor.onAccent : VelaColor.accent)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(Capsule().fill(splitActive ? VelaColor.accent : VelaColor.accent.opacity(0.14)))
                        .scaleEffect(splitActive ? 1.06 : 0.96)
                }

                VNDAmountText(amount: 600_000, fontSize: 32)

                HStack(spacing: 10) {
                    miniStatPill(label: "Phần bạn", value: "150.000 ₫", color: VelaColor.textPrimary)
                    miniStatPill(label: "Sổ nợ thu lại", value: "+450.000 ₫", color: VelaColor.positive)
                }
                .opacity(splitActive ? 1.0 : 0.55)
                .offset(y: splitActive ? 0 : 4)
            }
        }
    }

    private var introSlideSubscriptions: some View {
        VStack(spacing: 26) {
            Spacer(minLength: 10)
            Group {
                if reduceMotion {
                    subscriptionsMockCard(lift: false)
                } else {
                    PhaseAnimator([false, true]) { pulse in
                        subscriptionsMockCard(lift: pulse)
                    } animation: { _ in
                        .easeInOut(duration: 2.2)
                    }
                }
            }
            .padding(.horizontal, VelaSpacing.screenMargin)

            VStack(spacing: 10) {
                Text("Kiểm soát hóa đơn\nvà mọi gói đăng ký.")
                    .font(.system(size: 30, weight: .semibold))
                    .tracking(-0.8)
                    .foregroundStyle(VelaColor.textPrimary)
                    .multilineTextAlignment(.center)
                Text("Hỗ trợ USD, đếm ngược dùng thử và nhắc trước ngày trừ tiền.")
                    .font(.system(size: 15))
                    .foregroundStyle(VelaColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                HStack(spacing: 8) {
                    trustPill("Miễn phí 100%")
                    trustPill("Không quảng cáo")
                    trustPill("Offline")
                }
                .padding(.top, 4)
            }
            Spacer(minLength: 16)
        }
    }

    private func subscriptionsMockCard(lift: Bool) -> some View {
        VelaGroupedCard(radius: 22) {
            mockSubRow(symbol: "cpu", title: "Claude Pro", subtitle: "$20 · Thẻ tín dụng", amount: "525.300 ₫", tint: VelaColor.textPrimary)
                .offset(x: lift ? 2 : 0)
            Divider().overlay(VelaColor.hairline).padding(.leading, 62)
            mockSubRow(symbol: "play.rectangle.on.rectangle", title: "YouTube Family", subtitle: "Chia 5 người", amount: "29.800 ₫", tint: VelaColor.textPrimary)
                .offset(x: lift ? -2 : 0)
            Divider().overlay(VelaColor.hairline).padding(.leading, 62)
            mockSubRow(symbol: "chevron.left.forwardslash.chevron.right", title: "Cursor Pro", subtitle: "Hết dùng thử · 3 ngày", amount: "Dùng thử", tint: VelaColor.caution)
                .offset(x: lift ? 2 : 0)
        }
    }

    private func mockSubRow(symbol: String, title: String, subtitle: String, amount: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            MonochromeIconWell(systemName: symbol, size: 38, iconSize: 16, tint: tint == VelaColor.caution ? VelaColor.caution : VelaColor.textPrimary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(VelaColor.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(tint == VelaColor.caution ? VelaColor.caution : VelaColor.textSecondary)
            }
            Spacer()
            Text(amount)
                .font(.system(size: 14, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private func miniStatPill(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(VelaColor.textSecondary)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.secondarySurface))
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
                        .foregroundStyle(VelaColor.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Capsule().fill(VelaColor.accent))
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
                                        .foregroundStyle(isActive ? VelaColor.onAccent : VelaColor.textPrimary)
                                        .padding(.horizontal, 14)
                                        .frame(height: 34)
                                        .background(Capsule().fill(isActive ? VelaColor.accent : VelaColor.secondarySurface))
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
                                    .foregroundStyle(isActive ? VelaColor.onAccent : VelaColor.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 34)
                                    .background(Capsule().fill(isActive ? VelaColor.accent : VelaColor.secondarySurface))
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
                        .frame(height: 46)
                        .background(Capsule().fill(VelaColor.secondarySurface))
                }
                .buttonStyle(VelaPressScaleStyle(scale: 0.96))
            }
        }
    }

    private func trustPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(VelaColor.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(VelaColor.secondarySurface))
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
