import SwiftUI
import UIKit

enum VelaColor {
    static let canvas = dynamic(light: 0xF2F2F7, dark: 0x000000)
    static let card = dynamic(light: 0xFFFFFF, dark: 0x1C1C1E)
    static let secondarySurface = dynamic(light: 0xEFEFF4, dark: 0x2C2C2E)
    static let hairline = dynamic(light: 0x000000, lightAlpha: 0.07, dark: 0xFFFFFF, darkAlpha: 0.10)

    static let glassFill = dynamic(light: 0xFFFFFF, lightAlpha: 0.82, dark: 0x1C1C1E, darkAlpha: 0.82)
    static let glassFallbackFill = dynamic(light: 0xFFFFFF, dark: 0x1C1C1E)
    static let glassHighlight = dynamic(light: 0xFFFFFF, lightAlpha: 0.90, dark: 0xFFFFFF, darkAlpha: 0.12)
    static let tabActivePill = dynamic(light: 0x000000, lightAlpha: 0.06, dark: 0xFFFFFF, darkAlpha: 0.11)

    static let textPrimary = dynamic(light: 0x111113, dark: 0xF5F5F7)
    static let textSecondary = dynamic(light: 0x636366, dark: 0x98989F)
    static let textTertiary = dynamic(light: 0x8E8E93, dark: 0x636366)

    static let accent = dynamic(light: 0x1D4ED8, dark: 0x60A5FA)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x090A0C)
    static let primaryButtonFill = dynamic(light: 0x111113, dark: 0xF5F5F7)
    static let primaryButtonText = dynamic(light: 0xFFFFFF, dark: 0x111113)

    static let positive = dynamic(light: 0x15803D, dark: 0x30D158)
    static let positiveSoft = dynamic(light: 0x15803D, lightAlpha: 0.10, dark: 0x30D158, darkAlpha: 0.16)
    static let caution = dynamic(light: 0xB45309, dark: 0xFF9F0A)
    static let cautionSoft = dynamic(light: 0xB45309, lightAlpha: 0.10, dark: 0xFF9F0A, darkAlpha: 0.16)
    static let overdue = dynamic(light: 0xDC2626, dark: 0xFF453A)
    static let overdueSoft = dynamic(light: 0xDC2626, lightAlpha: 0.10, dark: 0xFF453A, darkAlpha: 0.16)

    static let chartStep1 = accent
    static let chartStep2 = positive
    static let chartStep3 = caution
    static let chartStep4 = dynamic(light: 0x475569, dark: 0x94A3B8)
    static let chartStep5 = dynamic(light: 0x94A3B8, dark: 0x52525B)

    static func chartColor(at index: Int) -> Color {
        switch index {
        case 0: return chartStep1
        case 1: return chartStep2
        case 2: return chartStep3
        case 3: return chartStep4
        default: return chartStep5
        }
    }

    private static func dynamic(
        light: UInt32,
        lightAlpha: CGFloat = 1.0,
        dark: UInt32,
        darkAlpha: CGFloat = 1.0
    ) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            let alpha = traits.userInterfaceStyle == .dark ? darkAlpha : lightAlpha
            let red = CGFloat((hex >> 16) & 0xFF) / 255.0
            let green = CGFloat((hex >> 8) & 0xFF) / 255.0
            let blue = CGFloat(hex & 0xFF) / 255.0
            return UIColor(red: red, green: green, blue: blue, alpha: alpha)
        })
    }
}

enum VelaSpacing {
    static let screenMargin: CGFloat = 20
    static let heroPadding: CGFloat = 20
    static let cardPadding: CGFloat = 16
    static let sectionGap: CGFloat = 24
    static let rowPaddingV: CGFloat = 12
    static let tabBarClearance: CGFloat = 100
}

enum VelaRadius {
    static let hero: CGFloat = 20
    static let card: CGFloat = 16
    static let inset: CGFloat = 12
    static let control: CGFloat = 10
    static let iconWell: CGFloat = 10
    static let sheetTop: CGFloat = 28
}
