import Foundation

final class VietnameseRegexParser: TransactionParsingService, Sendable {
    init() {}

    func parse(
        text: String,
        defaultMethod: PaymentMethod = .bankTransfer,
        referenceDate: Date = Date(),
        availableCategories: [String] = DefaultCategoryNames.all
    ) async throws -> ParsedTransaction {
        parseSync(
            text: text,
            defaultMethod: defaultMethod,
            referenceDate: referenceDate,
            availableCategories: availableCategories
        )
    }

    func parseSync(
        text: String,
        defaultMethod: PaymentMethod = .bankTransfer,
        referenceDate: Date = Date(),
        availableCategories: [String] = DefaultCategoryNames.all
    ) -> ParsedTransaction {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = Self.foldDiacritics(trimmed)
        let lines = trimmed.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let type = Self.detectType(normalized: normalized, raw: trimmed)
        let paymentMethod = Self.detectPaymentMethod(normalized: normalized, fallback: defaultMethod)
        let amount = Self.extractBestAmount(from: lines)
        let note = Self.extractNote(from: lines, original: trimmed, amount: amount)
        let date = Self.extractDate(from: trimmed) ?? referenceDate
        let category = Self.suggestCategory(
            for: Self.foldDiacritics(note + " " + trimmed),
            type: type,
            available: availableCategories
        )

        let confidence: Double = amount == nil ? 0.2 : (lines.count > 1 ? 0.78 : 0.85)
        return ParsedTransaction(
            amount: amount,
            note: note,
            date: date,
            type: type,
            paymentMethod: paymentMethod,
            suggestedCategoryName: category,
            confidence: confidence,
            source: .offlineHeuristic
        )
    }

    private static func detectType(normalized: String, raw: String) -> TransactionType {
        // Specific phrases avoid false positives on "thường", "tiền vé", or outgoing "chuyển đến:".
        let incomePhrases = [
            "nhan luong", "luong thang", "nhan thuong", "tien thuong", "giai thuong",
            "hoan tien", "nhan tien ve", "tien chuyen ve", "cong tien",
            "refund", "cashback", "salary", "bonus"
        ]
        if incomePhrases.contains(where: { normalized.contains($0) }) {
            return .income
        }
        // Require standalone '+' before a monetary token (rejects "iCloud+ 59.000đ", "K+ 175k", "+84 ...").
        let cleanedPhone = raw.replacingOccurrences(of: #"\+84[\d\s.-]+"#, with: " ", options: .regularExpression)
        if cleanedPhone.range(
            of: #"(?<![a-zA-Z0-9])\+\s*\d{1,3}(?:[.,]\d{3})+|\b(?<![a-zA-Z0-9])\+\s*\d+(?:[.,]\d{1,2})?\s*(?:vnd|vnđ|đ|₫|k|tr|trieu|triệu)\b"#,
            options: [.regularExpression, .caseInsensitive]
        ) != nil {
            return .income
        }
        return .expense
    }

    private static func detectPaymentMethod(normalized: String, fallback: PaymentMethod) -> PaymentMethod {
        if normalized.contains("the tin dung") || normalized.contains("visa") || normalized.contains("mastercard") {
            return .card
        }
        if normalized.contains("tien mat") || normalized.contains("cash") {
            return .cash
        }
        let bankMarkers = ["chuyen khoan", "vietcombank", "vcb", "techcombank", "tcb", "mbbank", "mb bank", "vpbank", "bidv", "acb", "tpbank", "momo", "zalopay", "napas", "stk", "so tai khoan", "ma giao dich"]
        if bankMarkers.contains(where: { normalized.contains($0) }) {
            return .bankTransfer
        }
        return fallback
    }

    private static let suffixRegex = try? NSRegularExpression(
        pattern: #"(?<!\d)([+-]?\s*\d{1,3}(?:[.,]\d{3})+|\d+(?:[.,]\d{1,2})?)\s*(triệu|trieu|tr|k|nghìn|nghin|vnđ|vnd|đ|₫)(?![a-zA-Z])"#,
        options: [.caseInsensitive]
    )
    private static let plainFormattedRegex = try? NSRegularExpression(
        pattern: #"(?<!\d)(\d{1,3}(?:[.,]\d{3})+)(?!\d)"#
    )
    private static let plainIntRegex = try? NSRegularExpression(
        pattern: #"(?<!\d)(\d{4,9})(?!\d)"#
    )
    private static let dateRegex = try? NSRegularExpression(
        pattern: #"\b(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})\b"#
    )

    private static func extractBestAmount(from lines: [String]) -> Int64? {
        var candidates: [(value: Int64, score: Int)] = []

        let zeroFeePattern = #"\bphi(?:\s+(?:giao\s+dich|chuyen\s+tien|dv|dich\s+vu))?\s*:?\s*0(?:\s*(?:vnd|vnđ|d|₫))?\b"#
        let noiseLineMarkers = [
            "so tai khoan", "stk", "ma giao dich", "ma gd", "ma tham chieu",
            "reference", "tai khoan nhan", "so du", "trace", "so hd",
            "ma hoa don", "hotline", "sdt", "ref:"
        ]

        for line in lines {
            let folded = foldDiacritics(line)
            let isPriorityLabel = folded.contains("so tien") || folded.contains("tong cong") || folded.contains("thanh toan") || folded.contains("amount")

            // Skip explicit zero-fee lines (without dropping "Vé phim", "Học phí", "Phí gửi xe", etc.).
            if !isPriorityLabel && folded.range(of: zeroFeePattern, options: .regularExpression) != nil {
                continue
            }
            if noiseLineMarkers.contains(where: { folded.contains($0) }) {
                continue
            }

            let sanitized = stripDatesAndTimes(from: line)
            let labelBonus = isPriorityLabel ? 50 : 0

            if let regex = suffixRegex {
                let ns = sanitized as NSString
                for match in regex.matches(in: sanitized, range: NSRange(location: 0, length: ns.length)) {
                    let numStr = ns.substring(with: match.range(at: 1))
                        .replacingOccurrences(of: " ", with: "")
                        .replacingOccurrences(of: "+", with: "")
                        .replacingOccurrences(of: "-", with: "")
                    let unit = foldDiacritics(ns.substring(with: match.range(at: 2)))
                    if let parsed = parseScaledNumber(numStr, unit: unit), parsed >= 1_000 {
                        let currencyBonus = (unit == "vnd" || unit == "d" || unit == "₫") ? 35 : 30
                        candidates.append((parsed, labelBonus + currencyBonus))
                    }
                }
            }

            if let regex = plainFormattedRegex {
                let ns = sanitized as NSString
                for match in regex.matches(in: sanitized, range: NSRange(location: 0, length: ns.length)) {
                    let digitsOnly = ns.substring(with: match.range(at: 1))
                        .replacingOccurrences(of: ".", with: "")
                        .replacingOccurrences(of: ",", with: "")
                    if let parsed = Int64(digitsOnly), parsed >= 1_000, parsed <= 10_000_000_000 {
                        candidates.append((parsed, labelBonus + 18))
                    }
                }
            }

            if candidates.isEmpty, let regex = plainIntRegex {
                let ns = sanitized as NSString
                for match in regex.matches(in: sanitized, range: NSRange(location: 0, length: ns.length)) {
                    let rawNum = ns.substring(with: match.range(at: 1))
                    if let parsed = Int64(rawNum), parsed >= 1_000, !(parsed >= 1990 && parsed <= 2100) {
                        candidates.append((parsed, labelBonus + 5))
                    }
                }
            }
        }

        return candidates.max(by: { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score < rhs.score }
            return lhs.value < rhs.value
        })?.value
    }

    private static func parseScaledNumber(_ raw: String, unit: String) -> Int64? {
        let lower = unit.lowercased()
        let multiplier: Double
        if lower == "tr" || lower == "trieu" {
            multiplier = 1_000_000
        } else if lower == "k" || lower == "nghin" {
            multiplier = 1_000
        } else {
            let digits = raw.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: "")
            return Int64(digits)
        }

        // Treat grouped thousands (e.g. "1.000k" -> 1_000 * 1_000 = 1_000_000) as integers.
        if raw.range(of: #"^\d{1,3}(?:[.,]\d{3})+$"#, options: .regularExpression) != nil {
            let digits = raw.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: "")
            guard let whole = Int64(digits), whole > 0 else { return nil }
            return whole * Int64(multiplier)
        }

        let normalizedDecimal = raw.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalizedDecimal), value > 0 else { return nil }
        return Int64((value * multiplier).rounded())
    }

    private static func stripDatesAndTimes(from line: String) -> String {
        var result = line
        let patterns = [
            #"\b\d{1,2}[/-]\d{1,2}[/-]\d{2,4}\b"#,
            #"\b\d{1,2}:\d{2}(?::\d{2})?\b"#,
            #"\b\d{9,}\b"#
        ]
        for pattern in patterns {
            result = result.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
        }
        return result
    }

    private static func extractNote(from lines: [String], original: String, amount: Int64?) -> String {
        // Match explicit label directly on raw `line` so indices are always valid regardless of diacritics/ligatures.
        let labelRegex = #"(?i)^.*?(?:n[oòóỏõọôồốổỗộ]i\s+[dđ]ung|m[oòóỏõọôồốổỗộ]\s+t[aàáảãạ]|l[oòóỏõọơờớởỡợ]i\s+nh[aàáảãạăằắẳẵặâầấẩẫậ]n)\s*:?\s*"#
        for line in lines {
            if let range = line.range(of: labelRegex, options: .regularExpression) {
                let value = line[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
                if !value.isEmpty {
                    return capitalizeFirst(value)
                }
            }
        }

        // Single-line natural language input: strip amount token.
        if lines.count == 1 {
            var cleaned = original
            let amountPatterns = [
                #"[+-]?\s*\d{1,3}(?:[.,]\d{3})+\s*(?:triệu|trieu|tr|k|vnđ|vnd|đ|₫)?"#,
                #"[+-]?\s*\d+(?:[.,]\d{1,2})?\s*(?:triệu|trieu|tr|k|nghìn|nghin|vnđ|vnd|đ|₫)"#,
                #"\b\d{4,9}\b"#
            ]
            for pattern in amountPatterns {
                cleaned = cleaned.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
            }
            cleaned = cleaned.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "-:·,.")))
            if !cleaned.isEmpty {
                return capitalizeFirst(cleaned)
            }
        }

        // Multi-line fallback: skip boilerplate headers, bank brand names, and standalone amounts.
        let ignorePrefixes = [
            "giao dich thanh cong", "chuyen khoan thanh cong", "so tien",
            "so tai khoan", "phi:", "phi ", "ma giao dich", "ma gd",
            "ngay", "thoi gian", "so du", "hotline", "sdt"
        ]
        let bankBrands: Set<String> = [
            "momo", "zalopay", "vietcombank", "vcb", "techcombank", "tcb",
            "mbbank", "mb bank", "vpbank", "bidv", "acb", "tpbank", "agribank", "vib", "sacombank"
        ]

        for line in lines {
            let folded = foldDiacritics(line).trimmingCharacters(in: .whitespacesAndNewlines)
            if bankBrands.contains(folded) { continue }
            if ignorePrefixes.contains(where: { folded.hasPrefix($0) }) { continue }
            if amount != nil && line.range(of: #"^\s*[+-]?\d[\d.,\s]*(?:vnđ|vnd|đ|₫)?\s*$"#, options: [.regularExpression, .caseInsensitive]) != nil {
                continue
            }
            if line.count >= 2 && line.count <= 48 {
                return capitalizeFirst(line)
            }
        }

        return String(original.prefix(48)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func extractDate(from text: String) -> Date? {
        guard let regex = dateRegex else {
            return nil
        }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              let day = Int(ns.substring(with: match.range(at: 1))),
              let month = Int(ns.substring(with: match.range(at: 2))),
              let rawYear = Int(ns.substring(with: match.range(at: 3))) else {
            return nil
        }
        let year = rawYear < 100 ? 2000 + rawYear : rawYear
        guard (1...31).contains(day), (1...12).contains(month), (2020...2100).contains(year) else {
            return nil
        }

        let calendar = Calendar.current
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 12
        guard let date = calendar.date(from: comps) else { return nil }
        // Reject impossible dates like 31/02/2026 that Calendar would otherwise roll over.
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        guard check.year == year && check.month == month && check.day == day else { return nil }
        return date
    }

    static func suggestCategory(for folded: String, type: TransactionType, available: [String]) -> String? {
        let rules: [(TransactionType, String, [String])] = [
            (.income, "Lương", ["luong", "salary"]),
            (.income, "Thưởng", ["nhan thuong", "tien thuong", "giai thuong", "bonus"]),
            (.income, "Hoàn tiền", ["hoan tien", "refund", "cashback"]),
            (.expense, "Ăn uống", ["ca phe", "coffee", "highlands", "starbucks", "phuc long", "tra sua", "bun", "pho", "com", "an sang", "an trua", "an toi", "nha hang", "banh mi", "kfc", "pizza", "grabfood", "shopeefood"]),
            (.expense, "Di chuyển", ["grab", "be ", "xanh sm", "taxi", "xang", "do xang", "gui xe", "ve xe", "ve may bay", "uber"]),
            (.expense, "Mua sắm", ["winmart", "coopmart", "bach hoa", "sieu thi", "shopee", "lazada", "tiki", "tiktok shop", "uniqlo", "mua sam"]),
            (.expense, "Hóa đơn & Nhà cửa", ["tien dien", "evn", "tien nuoc", "tien nha", "thue nha", "internet", "wifi", "fpt", "viettel", "vnpt", "4g", "tra gop", "chung cu"]),
            (.expense, "Giải trí", ["netflix", "spotify", "icloud", "youtube", "cinema", "cgv", "phim", "game", "apple one"]),
            (.expense, "Sức khỏe", ["thuoc", "nha thuoc", "pharmacity", "long chau", "benh vien", "kham", "gym", "yoga"]),
            (.expense, "Giáo dục", ["hoc phi", "sach", "khoa hoc", "udemy", "coursera"])
        ]

        for (ruleType, targetName, keywords) in rules where ruleType == type {
            if keywords.contains(where: { folded.contains($0) }) {
                return available.first(where: { foldDiacritics($0) == foldDiacritics(targetName) }) ?? targetName
            }
        }
        return type == .income
            ? (available.first(where: { foldDiacritics($0).contains("hoan tien") }) ?? "Hoàn tiền")
            : (available.first(where: { foldDiacritics($0) == "khac" }) ?? "Khác")
    }

    static func foldDiacritics(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "d")
            .lowercased()
    }

    private static func capitalizeFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        // Preserve brand casing like "iCloud+" or "iPhone".
        if text.dropFirst().contains(where: { $0.isUppercase }) && first.isLowercase {
            return text
        }
        return first.uppercased() + text.dropFirst()
    }
}

enum DefaultCategoryNames {
    static let all: [String] = [
        "Ăn uống", "Di chuyển", "Mua sắm", "Hóa đơn & Nhà cửa",
        "Giải trí", "Sức khỏe", "Giáo dục", "Khác",
        "Lương", "Thưởng", "Hoàn tiền"
    ]
}
