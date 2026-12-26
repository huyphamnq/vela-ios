import Foundation
import SwiftUI

enum VNDFormatter {
    static func format(_ amount: Int64, includeSymbol: Bool = true, showPlus: Bool = false) -> String {
        let isNegative = amount < 0
        let absValue = amount == Int64.min ? Int64.max : abs(amount)
        let grouped = formatDigits(absValue)
        let sign: String
        if isNegative {
            sign = "-"
        } else if showPlus && amount > 0 {
            sign = "+"
        } else {
            sign = ""
        }
        return includeSymbol ? "\(sign)\(grouped) ₫" : "\(sign)\(grouped)"
    }

    static func formatCompact(_ amount: Int64) -> String {
        let isNegative = amount < 0
        let absValue = Double(amount == Int64.min ? Int64.max : abs(amount))
        let sign = isNegative ? "-" : ""

        if absValue >= 1_000_000_000 {
            let scaled = absValue / 1_000_000_000
            return "\(sign)\(trimDecimal(scaled))tỷ"
        }
        if absValue >= 1_000_000 {
            let scaled = absValue / 1_000_000
            return "\(sign)\(trimDecimal(scaled))tr"
        }
        if absValue >= 1_000 {
            let scaled = absValue / 1_000
            return "\(sign)\(trimDecimal(scaled))k"
        }
        return "\(sign)\(Int64(absValue.rounded()))₫"
    }

    static func parseAmount(_ raw: String) -> Int64? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "₫", with: "")
            .replacingOccurrences(of: "vnd", with: "")
            .replacingOccurrences(of: "vnđ", with: "")
            .replacingOccurrences(of: "đ", with: "")
        guard !trimmed.isEmpty else { return nil }

        if trimmed.hasSuffix("tr") || trimmed.hasSuffix("triệu") || trimmed.hasSuffix("trieu") {
            let numPart = trimmed
                .replacingOccurrences(of: "triệu", with: "")
                .replacingOccurrences(of: "trieu", with: "")
                .replacingOccurrences(of: "tr", with: "")
                .replacingOccurrences(of: ",", with: ".")
            guard let val = Double(numPart), val >= 0 else { return nil }
            return Int64((val * 1_000_000).rounded())
        }

        if trimmed.hasSuffix("k") || trimmed.hasSuffix("nghìn") || trimmed.hasSuffix("nghin") {
            let numPart = trimmed
                .replacingOccurrences(of: "nghìn", with: "")
                .replacingOccurrences(of: "nghin", with: "")
                .replacingOccurrences(of: "k", with: "")
                .replacingOccurrences(of: ",", with: ".")
            guard let val = Double(numPart), val >= 0 else { return nil }
            return Int64((val * 1_000).rounded())
        }

        let digits = trimmed
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: "")
        guard !digits.isEmpty, let value = Int64(digits), value >= 0 else { return nil }
        return value
    }

    static func parseSignedAmount(_ raw: String) -> Int64? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let isNegative: Bool
        let magnitudeText: String
        if trimmed.hasPrefix("-") {
            isNegative = true
            magnitudeText = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
        } else if trimmed.hasPrefix("+") {
            isNegative = false
            magnitudeText = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            isNegative = false
            magnitudeText = trimmed
        }

        guard !magnitudeText.isEmpty,
              !magnitudeText.hasPrefix("-"),
              !magnitudeText.hasPrefix("+"),
              let value = parseAmount(magnitudeText) else {
            return nil
        }
        if value == 0 { return 0 }
        return isNegative ? -value : value
    }

    private static func formatDigits(_ value: Int64) -> String {
        let str = String(value)
        var result = ""
        result.reserveCapacity(str.count + str.count / 3)
        for (index, ch) in str.reversed().enumerated() {
            if index > 0 && index % 3 == 0 {
                result.append(".")
            }
            result.append(ch)
        }
        return String(result.reversed())
    }

    private static func trimDecimal(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        let formatted: String
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            formatted = String(format: "%.0f", rounded)
        } else if (rounded * 10).truncatingRemainder(dividingBy: 1) == 0 {
            formatted = String(format: "%.1f", rounded)
        } else {
            formatted = String(format: "%.2f", rounded)
        }
        return formatted.replacingOccurrences(of: ".", with: ",")
    }
}

/// Renders large VND figures with a refined, lighter `₫` unit (`0.62em`, `0.62` opacity)
/// matching Apple Wallet typography from DESIGN.md.
struct VNDAmountText: View {
    let amount: Int64
    let fontSize: CGFloat
    var weight: Font.Weight = .semibold
    var color: Color = VelaColor.textPrimary
    var showPlus: Bool = false
    var useRounded: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let numberPart = VNDFormatter.format(amount, includeSymbol: false, showPlus: showPlus)
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(numberPart)
                .font(.system(size: fontSize, weight: weight, design: useRounded ? .rounded : .default))
                .monospacedDigit()
                .tracking(fontSize >= 32 ? -1.2 : -0.4)
                .foregroundStyle(color)
                .contentTransition(.numericText(value: Double(amount)))
                .animation(reduceMotion ? nil : VelaMotion.numeric, value: amount)

            Text("₫")
                .font(.system(size: fontSize * 0.62, weight: .medium, design: useRounded ? .rounded : .default))
                .foregroundStyle(color.opacity(0.62))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(VNDFormatter.format(amount, showPlus: showPlus))
    }
}
