import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

enum AppleIntelligenceStatus: Sendable {
    case available
    case unavailable

    static var current: AppleIntelligenceStatus {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability {
                return .available
            }
        }
        #endif
        return .unavailable
    }
}

final class FoundationModelParser: TransactionParsingService, Sendable {
    init() {}

    func parse(
        text: String,
        defaultMethod: PaymentMethod,
        referenceDate: Date,
        availableCategories: [String]
    ) async throws -> ParsedTransaction {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), case .available = SystemLanguageModel.default.availability {
            let categoriesList = availableCategories.joined(separator: ", ")
            let prompt = """
            Trích xuất thông tin giao dịch tài chính Việt Nam từ văn bản sau.
            Chỉ trả về JSON hợp lệ theo mẫu (không kèm markdown):
            {"amount": 45000, "note": "Cà phê sáng", "type": "expense", "paymentMethod": "bankTransfer", "category": "Ăn uống"}
            Các loại hợp lệ: expense, income.
            Phương thức hợp lệ: bankTransfer, card, cash, other.
            Danh mục hợp lệ: \(categoriesList).
            Văn bản: \(text)
            """
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            if let parsed = StructuredTransactionDecoder.decode(
                jsonText: response.content,
                defaultMethod: defaultMethod,
                referenceDate: referenceDate,
                source: .appleIntelligence
            ) {
                return parsed
            }
        }
        #endif
        throw ParserError.unavailable
    }
}

enum ParserError: Error, Sendable {
    case unavailable
    case invalidResponse
}

enum StructuredTransactionDecoder {
    struct DTO: Decodable {
        let amount: Int64?
        let note: String?
        let type: String?
        let paymentMethod: String?
        let category: String?
    }

    static func decode(
        jsonText: String,
        defaultMethod: PaymentMethod,
        referenceDate: Date,
        source: ParserSource
    ) -> ParsedTransaction? {
        let cleaned = extractJSONObject(from: jsonText)
        guard let data = cleaned.data(using: .utf8),
              let dto = try? JSONDecoder().decode(DTO.self, from: data) else {
            return nil
        }

        let txType = TransactionType(rawValue: dto.type ?? "") ?? .expense
        let method = PaymentMethod.fromLegacyRaw(dto.paymentMethod ?? "")
        return ParsedTransaction(
            amount: dto.amount.map { max(0, $0) },
            note: dto.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            date: referenceDate,
            type: txType,
            paymentMethod: method,
            suggestedCategoryName: dto.category,
            confidence: dto.amount == nil ? 0.4 : 0.92,
            source: source
        )
    }

    private static func extractJSONObject(from raw: String) -> String {
        guard let start = raw.firstIndex(of: "{"),
              let end = raw.lastIndex(of: "}"),
              start <= end else {
            return raw
        }
        return String(raw[start...end])
    }
}
