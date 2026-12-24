import SwiftUI
import UIKit

enum VelaColor {
    static let canvas = dynamic(light: 0xF7F7F5, dark: 0x090A0C)
    static let card = dynamic(light: 0xFFFFFF, dark: 0x131518)
    static let secondarySurface = dynamic(light: 0xEFEFED, dark: 0x1B1E23)
    static let hairline = dynamic(light: 0x0C0A09, lightAlpha: 0.08, dark: 0xFFFFFF, darkAlpha: 0.08)

    static let glassFill = dynamic(light: 0xFFFFFF, lightAlpha: 0.74, dark: 0x1C1E24, darkAlpha: 0.68)
    static let glassFallbackFill = dynamic(light: 0xFFFFFF, dark: 0x1C1E24)
    static let glassHighlight = dynamic(light: 0xFFFFFF, lightAlpha: 0.92, dark: 0xFFFFFF, darkAlpha: 0.16)
    static let tabActivePill = dynamic(light: 0x0C0A09, lightAlpha: 0.06, dark: 0xFFFFFF, darkAlpha: 0.10)

    static let textPrimary = dynamic(light: 0x0C0A09, dark: 0xF5F5F4)
    static let textSecondary = dynamic(light: 0x57534E, dark: 0xA1A1AA)
    static let textTertiary = dynamic(light: 0x78716C, dark: 0x71717A)

    static let accent = dynamic(light: 0xA16207, dark: 0xD4A853)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x090A0C)

    static let positive = dynamic(light: 0x047857, dark: 0x34D399)
    static let positiveSoft = dynamic(light: 0x047857, lightAlpha: 0.10, dark: 0x34D399, darkAlpha: 0.14)
    static let caution = dynamic(light: 0xB45309, dark: 0xF59E0B)
    static let cautionSoft = dynamic(light: 0xD97706, lightAlpha: 0.12, dark: 0xF59E0B, darkAlpha: 0.14)
    static let overdue = dynamic(light: 0xDC2626, dark: 0xF87171)
    static let overdueSoft = dynamic(light: 0xDC2626, lightAlpha: 0.10, dark: 0xF87171, darkAlpha: 0.14)

    static let chartStep1 = dynamic(light: 0xA16207, dark: 0xD4A853)
    static let chartStep2 = dynamic(light: 0x57534E, dark: 0xA1A1AA)
    static let chartStep3 = dynamic(light: 0x78716C, dark: 0x71717A)
    static let chartStep4 = dynamic(light: 0xA8A29E, dark: 0x52525B)

    static func chartColor(at index: Int) -> Color {
        switch index {
        case 0: return chartStep1
        case 1: return chartStep2
        case 2: return chartStep3
        default: return chartStep4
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
    static let heroPadding: CGFloat = 24
    static let cardPadding: CGFloat = 18
    static let sectionGap: CGFloat = 24
    static let rowPaddingV: CGFloat = 14
    static let tabBarClearance: CGFloat = 112
}

enum VelaRadius {
    static let hero: CGFloat = 24
    static let card: CGFloat = 18
    static let inset: CGFloat = 16
    static let iconWell: CGFloat = 10
    static let sheetTop: CGFloat = 32
}
