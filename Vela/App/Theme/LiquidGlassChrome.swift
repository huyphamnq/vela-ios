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
        case .home: return "Tổng quan"
        case .activity: return "Sổ chi"
        case .bills: return "Hóa đơn"
        case .insights: return "Báo cáo"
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
        return year == currentYear ? "Tháng \(month)" : "Th.\(month)/\(year)"
    }

    static func fullDay(_ date: Date) -> String {
        date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year())
    }
}

/// Layer 1 solid opaque card with crisp hairline border.
struct VelaCard<Content: View>: View {
    var radius: CGFloat = VelaRadius.card
    var padding: CGFloat = VelaSpacing.cardPadding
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
                    .strokeBorder(VelaColor.hairline, lineWidth: 1)
            )
    }
}

/// Flagship hero card with subtle optical glass specular rim for the Total Balance block.
struct VelaGlassHeroCard<Content: View>: View {
    var radius: CGFloat = VelaRadius.hero
    var padding: CGFloat = VelaSpacing.heroPadding
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(VelaColor.card)
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    colorScheme == .dark
                                        ? Color.white.opacity(0.08)
                                        : Color.white.opacity(0.85),
                                    colorScheme == .dark
                                        ? VelaColor.accent.opacity(0.04)
                                        : VelaColor.accent.opacity(0.03),
                                    Color.clear
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                colorScheme == .dark ? Color.white.opacity(0.20) : Color.white.opacity(0.95),
                                VelaColor.hairline
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.06), radius: 20, y: 8)
    }
}

struct VelaGroupedCard<Content: View>: View {
    var radius: CGFloat = VelaRadius.card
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
                .strokeBorder(VelaColor.hairline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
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
    var showDot: Bool = true

    var body: some View {
        HStack(spacing: 5) {
            if showDot {
                Circle()
                    .fill(tint)
                    .frame(width: 6, height: 6)
            }
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(background))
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
                .overlay(shape.strokeBorder(VelaColor.hairline, lineWidth: 1))
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                content
                    .glassEffect(.regular.interactive(), in: shape)
            } else {
                luminousFallbackGlass(content)
            }
            #else
            luminousFallbackGlass(content)
            #endif
        }
    }

    private func luminousFallbackGlass(_ content: Content) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color.white.opacity(0.14), Color(white: 0.10, opacity: 0.52)]
                                : [Color.white.opacity(0.88), Color.white.opacity(0.62)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white.opacity(0.28), Color.white.opacity(0.06)]
                            : [Color.white.opacity(0.95), Color.black.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.36 : 0.12), radius: 22, y: 10)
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
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(VelaColor.textPrimary)
                .frame(width: size, height: size)
                .contentShape(Circle())
                .velaLiquidGlass(in: Circle())
        }
        .buttonStyle(VelaPressScaleStyle(scale: 0.94))
        .accessibilityLabel(accessibilityLabel)
    }
}

struct VelaMonthSwitcher: View {
    @Binding var selectedMonth: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            .accessibilityLabel("Tháng trước")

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
            .accessibilityLabel("Tháng sau")
        }
        .padding(.horizontal, 4)
        .frame(height: 36)
        .velaLiquidGlass(in: Capsule())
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

/// Lush full-width floating Liquid Glass dock with 4 balanced tabs and a prominent center `+` action orb.
struct VelaFloatingTabBar: View {
    @Binding var selectedTab: VelaTab
    let onQuickCapture: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Namespace private var tabNamespace

    var body: some View {
        Group {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *), !reduceTransparency {
                GlassEffectContainer(spacing: 8) {
                    dockContent
                }
            } else {
                dockContent
            }
            #else
            dockContent
            #endif
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }

    private var dockContent: some View {
        HStack(spacing: 2) {
            tabButton(.home)
            tabButton(.activity)

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onQuickCapture()
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [VelaColor.accent, VelaColor.accent.opacity(0.86)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 48, height: 48)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.32), lineWidth: 1)
                        )
                        .shadow(color: VelaColor.accent.opacity(0.30), radius: 10, y: 4)
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(VelaColor.onAccent)
                }
                .frame(width: 58, height: 58)
                .contentShape(Circle())
            }
            .buttonStyle(VelaPressScaleStyle(scale: 0.93))
            .accessibilityLabel("Ghi giao dịch mới")

            tabButton(.bills)
            tabButton(.insights)
        }
        .padding(.horizontal, 8)
        .frame(height: 68)
        .frame(maxWidth: .infinity)
        .velaLiquidGlass(in: Capsule())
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
                withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                    selectedTab = tab
                }
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.sfSymbol)
                    .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                    .symbolVariant(isSelected ? .fill : .none)
                    .symbolEffect(.bounce.byLayer, value: isSelected)
                    .frame(height: 22)
                Text(tab.title)
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? VelaColor.textPrimary : VelaColor.textSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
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
