import Foundation
import Observation

enum AppLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case vi
    case en

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return L10n.t("Theo hệ thống", en: "System")
        case .vi: return "Tiếng Việt"
        case .en: return "English"
        }
    }
}

enum L10n {
    static let storageKey = "vela.appLanguage"

    static var currentLanguage: AppLanguage {
        guard let raw = UserDefaults.standard.string(forKey: storageKey),
              let lang = AppLanguage(rawValue: raw) else {
            return .system
        }
        return lang
    }

    static var isEnglish: Bool {
        switch currentLanguage {
        case .en:
            return true
        case .vi:
            return false
        case .system:
            return Locale.preferredLanguages.first?.lowercased().hasPrefix("en") == true
        }
    }

    static var resolvedCode: String {
        isEnglish ? "en" : "vi"
    }

    static func t(_ vi: String, en: String) -> String {
        isEnglish ? en : vi
    }

    static func categoryName(_ raw: String) -> String {
        guard isEnglish else { return raw }
        switch raw {
        case "Ăn uống": return "Food & Dining"
        case "Di chuyển": return "Transport"
        case "Mua sắm": return "Shopping"
        case "Hóa đơn & Nhà cửa": return "Bills & Home"
        case "Giải trí": return "Entertainment"
        case "Sức khỏe": return "Health"
        case "Giáo dục": return "Education"
        case "Khác": return "Other"
        case "Lương": return "Salary"
        case "Thưởng": return "Bonus"
        case "Hoàn tiền": return "Refund"
        default: return raw
        }
    }

    static func walletDisplayName(_ raw: String) -> String {
        guard isEnglish else { return raw }
        switch raw {
        case "Ngân hàng": return "Bank"
        case "Tiền mặt": return "Cash"
        case "Thẻ tín dụng": return "Credit Card"
        default: return raw
        }
    }
}

@Observable
@MainActor
final class LanguageStore {
    static let shared = LanguageStore()

    var selection: AppLanguage {
        didSet {
            UserDefaults.standard.set(selection.rawValue, forKey: L10n.storageKey)
        }
    }

    init() {
        self.selection = L10n.currentLanguage
    }

    var isEnglish: Bool {
        switch selection {
        case .en:
            return true
        case .vi:
            return false
        case .system:
            return Locale.preferredLanguages.first?.lowercased().hasPrefix("en") == true
        }
    }

    var resolvedCode: String {
        isEnglish ? "en" : "vi"
    }

    var locale: Locale {
        Locale(identifier: isEnglish ? "en_US" : "vi_VN")
    }

    func toggleQuickLanguage() {
        selection = isEnglish ? .vi : .en
    }
}
