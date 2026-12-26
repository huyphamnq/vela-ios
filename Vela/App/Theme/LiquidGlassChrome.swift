import SwiftUI
import UIKit

enum VelaTab: Int, CaseIterable, Identifiable {
    case home
    case activity
    case bills
    case insights

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: return L10n.t("Tổng quan", en: "Overview")
        case .activity: return L10n.t("Sổ chi", en: "Ledger")
        case .bills: return L10n.t("Hóa đơn", en: "Bills")
        case .insights: return L10n.t("Báo cáo", en: "Insights")
        }
    }

    var sfSymbol: String {
        switch self {
        case .home: return "house"
        case .activity: return "calendar"
        case .bills: return "doc.text"
        case .insights: return "chart.pie"
        }
    }
}

/// Zero-allocation date formatting helpers.
enum VelaDateFormat {
    static func dayMonth(_ date: Date) -> String {
        date.formatted(.dateTime.day(.twoDigits).month(.twoDigits))
    }

    static func monthTitle(_ date: Date) -> String {
        let month = Calendar.current.component(.month, from: date)
        let year = Calendar.current.component(.year, from: date)
        let currentYear = Calendar.current.component(.year, from: Date())
        if L10n.isEnglish {
            let short = date.formatted(.dateTime.locale(Locale(identifier: "en_US")).month(.abbreviated))
            return year == currentYear ? short : "\(short) \(year)"
        }
        return year == currentYear ? "Tháng \(month)" : "Th.\(month)/\(year)"
    }

    static func fullDay(_ date: Date) -> String {
        date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year())
    }
}

/// Solid opaque iOS grouped card (borderless in Light Mode, subtle hairline in Dark Mode).
struct VelaCard<Content: View>: View {
    var radius: CGFloat = VelaRadius.card
    var padding: CGFloat = VelaSpacing.cardPadding
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(VelaColor.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(colorScheme == .dark ? VelaColor.hairline : Color.clear, lineWidth: 0.5)
            )
    }
}

/// Clean flat hero card (kept for compatibility with sub-sheets without fake glass gradients or glow).
struct VelaGlassHeroCard<Content: View>: View {
    var radius: CGFloat = VelaRadius.hero
    var padding: CGFloat = VelaSpacing.heroPadding
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(VelaColor.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(colorScheme == .dark ? VelaColor.hairline : Color.clear, lineWidth: 0.5)
            )
    }
}

struct VelaGroupedCard<Content: View>: View {
    var radius: CGFloat = VelaRadius.card
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(VelaColor.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(colorScheme == .dark ? VelaColor.hairline : Color.clear, lineWidth: 0.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// Reusable iOS grouped section header with optional right action link.
struct VelaSectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(VelaColor.textSecondary)
                .padding(.leading, 4)
            Spacer()
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VelaColor.accent)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Monochrome SF Symbol inside a neutral 36x36pt rounded-square well.
struct MonochromeIconWell: View {
    let systemName: String
    var size: CGFloat = 36
    var iconSize: CGFloat = 16
    var tint: Color = VelaColor.textPrimary
    var background: Color = VelaColor.secondarySurface

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: VelaRadius.iconWell, style: .continuous)
                .fill(background)
                .frame(width: size, height: size)
            Image(systemName: systemName)
                .font(.system(size: iconSize, weight: .regular))
                .foregroundStyle(tint)
        }
        .accessibilityHidden(true)
    }
}

struct StatusPill: View {
    let text: String
    let tint: Color
    let background: Color
    var showDot: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if showDot {
                Circle()
                    .fill(tint)
                    .frame(width: 6, height: 6)
            }
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(background))
    }
}

struct VelaLiquidGlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(shape.fill(VelaColor.glassFallbackFill))
                .overlay(shape.strokeBorder(VelaColor.hairline, lineWidth: 0.5))
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                content
                    .glassEffect(.regular.interactive(), in: shape)
            } else {
                subtleMaterialChrome(content)
            }
            #else
            subtleMaterialChrome(content)
            #endif
        }
    }

    private func subtleMaterialChrome(_ content: Content) -> some View {
        content
            .background(shape.fill(.ultraThinMaterial))
            .overlay(shape.strokeBorder(VelaColor.hairline, lineWidth: 0.5))
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.08),
                radius: 10,
                y: 4
            )
    }
}

extension View {
    func velaLiquidGlass<S: InsettableShape>(in shape: S) -> some View {
        modifier(VelaLiquidGlassSurface(shape: shape))
    }
}

struct GlassCircleButton: View {
    let systemName: String
    let accessibilityLabel: String
    var size: CGFloat = 40
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(VelaColor.textPrimary)
                .frame(width: size, height: size)
                .background(
                    Circle().fill(colorScheme == .dark ? VelaColor.secondarySurface : VelaColor.card)
                )
                .overlay(
                    Circle().strokeBorder(colorScheme == .dark ? VelaColor.hairline : Color.clear, lineWidth: 0.5)
                )
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Circle())
        }
        .buttonStyle(VelaPressScaleStyle(scale: 0.94))
        .accessibilityLabel(accessibilityLabel)
    }
}

struct VelaMonthSwitcher: View {
    @Binding var selectedMonth: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 4) {
            Button {
                shiftMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(VelaColor.textSecondary)
                    .frame(width: 28, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t("Tháng trước", en: "Previous month"))

            Text(VelaDateFormat.monthTitle(selectedMonth))
                .font(.system(size: 13, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(VelaColor.textPrimary)
                .padding(.horizontal, 4)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : VelaMotion.snappy, value: selectedMonth)

            Button {
                shiftMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(VelaColor.textSecondary)
                    .frame(width: 28, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t("Tháng sau", en: "Next month"))
        }
        .padding(.horizontal, 4)
        .frame(height: 36)
        .background(Capsule().fill(VelaColor.card))
        .overlay(Capsule().strokeBorder(colorScheme == .dark ? VelaColor.hairline : Color.clear, lineWidth: 0.5))
    }

    private func shiftMonth(by delta: Int) {
        UISelectionFeedbackGenerator().selectionChanged()
        let next = Calendar.current.date(byAdding: .month, value: delta, to: selectedMonth) ?? selectedMonth
        if reduceMotion {
            selectedMonth = next
        } else {
            withAnimation(VelaMotion.snappy) {
                selectedMonth = next
            }
        }
    }
}

struct VelaProgressTrack: View {
    let progress: Double
    var tint: Color = VelaColor.accent
    var height: CGFloat = 6
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let clamped = min(1.0, max(0.0, progress))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(VelaColor.secondarySurface)
                Capsule()
                    .fill(tint)
                    .frame(width: max(clamped > 0 ? height : 0, proxy.size.width * clamped))
                    .animation(reduceMotion ? nil : VelaMotion.smooth, value: clamped)
            }
        }
        .frame(height: height)
    }
}

/// Restrained floating 4-tab capsule + detached monochrome `+` circular button.
struct VelaFloatingTabBar: View {
    @Binding var selectedTab: VelaTab
    let onQuickCapture: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var tabNamespace

    var body: some View {
        Group {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *), !reduceTransparency {
                GlassEffectContainer(spacing: 12) {
                    dockContent
                }
            } else {
                dockContent
            }
            #else
            dockContent
            #endif
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    private var dockContent: some View {
        HStack(spacing: 12) {
            HStack(spacing: 2) {
                tabButton(.home)
                tabButton(.activity)
                tabButton(.bills)
                tabButton(.insights)
            }
            .padding(.horizontal, 6)
            .frame(height: 60)
            .frame(maxWidth: .infinity)
            .velaLiquidGlass(in: Capsule())

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onQuickCapture()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(VelaColor.primaryButtonText)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(VelaColor.primaryButtonFill))
                    .shadow(
                        color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.16),
                        radius: 8,
                        y: 3
                    )
                    .contentShape(Circle())
            }
            .buttonStyle(VelaPressScaleStyle(scale: 0.94))
            .accessibilityLabel(L10n.t("Ghi giao dịch mới", en: "Log new transaction"))
        }
    }

    private func tabButton(_ tab: VelaTab) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            if selectedTab != tab {
                UISelectionFeedbackGenerator().selectionChanged()
            }
            if reduceMotion {
                selectedTab = tab
            } else {
                withAnimation(VelaMotion.snappy) {
                    selectedTab = tab
                }
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.sfSymbol)
                    .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                    .symbolVariant(isSelected ? .fill : .none)
                    .frame(height: 20)
                Text(tab.title)
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? VelaColor.accent : VelaColor.textSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background {
                if isSelected {
                    Capsule()
                        .fill(VelaColor.tabActivePill)
                        .matchedGeometryEffect(id: "activeTabPill", in: tabNamespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
