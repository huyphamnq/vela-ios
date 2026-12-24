import Foundation

enum ParserSource: String, Equatable, Sendable {
    case appleIntelligence
    case offlineHeuristic

    var displayLabel: String {
        switch self {
        case .appleIntelligence: return "Apple Intelligence"
        case .offlineHeuristic: return "Offline"
        }
    }
}

struct ParsedTransaction: Equatable, Sendable {
    var amount: Int64?
    var note: String
    var date: Date
    var type: TransactionType
    var paymentMethod: PaymentMethod
    var suggestedCategoryName: String?
    var confidence: Double
    var source: ParserSource
}

protocol TransactionParsingService: Sendable {
    func parse(
        text: String,
        defaultMethod: PaymentMethod,
        referenceDate: Date,
        availableCategories: [String]
    ) async throws -> ParsedTransaction
}

final class HybridTransactionParser: TransactionParsingService, Sendable {
    private let appleParser: (any TransactionParsingService)?
    private let fallbackParser: any TransactionParsingService

    init(
        appleParser: (any TransactionParsingService)? = FoundationModelParser(),
        fallbackParser: any TransactionParsingService = VietnameseRegexParser()
    ) {
        self.appleParser = appleParser
        self.fallbackParser = fallbackParser
    }

    func parse(
        text: String,
        defaultMethod: PaymentMethod,
        referenceDate: Date,
        availableCategories: [String]
    ) async throws -> ParsedTransaction {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return ParsedTransaction(
                amount: nil,
                note: "",
                date: referenceDate,
                type: .expense,
                paymentMethod: defaultMethod,
                suggestedCategoryName: nil,
                confidence: 0,
                source: .offlineHeuristic
            )
        }

        if let appleParser {
            if let result = try? await appleParser.parse(
                text: trimmed,
                defaultMethod: defaultMethod,
                referenceDate: referenceDate,
                availableCategories: availableCategories
            ), result.amount != nil {
                return result
            }
        }

        return try await fallbackParser.parse(
            text: trimmed,
            defaultMethod: defaultMethod,
            referenceDate: referenceDate,
            availableCategories: availableCategories
        )
    }
}
