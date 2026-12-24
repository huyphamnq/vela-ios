import Foundation

struct BillMatchCandidate: Equatable, Sendable {
    let billID: UUID
    let billName: String
    let expectedAmount: Int64
    let score: Double
}

@MainActor
enum BillMatcher {
    static func bestMatch(
        for parsed: ParsedTransaction,
        bills: [Bill],
        in period: BudgetPeriod,
        now: Date,
        usdRate: Int64 = 25_500,
        fxFeePercent: Double = 3.0,
        calendar: Calendar = .current
    ) -> BillMatchCandidate? {
        guard parsed.type == .expense else { return nil }
        let noteFolded = VietnameseRegexParser.foldDiacritics(parsed.note)
        guard !noteFolded.isEmpty || parsed.amount != nil else { return nil }

        var best: BillMatchCandidate?

        for bill in bills {
            guard bill.isActiveForBilling else { continue }
            let dueStart = calendar.startOfDay(for: bill.nextDueDate)
            guard dueStart < period.endExclusive else { continue }

            let alreadyPaid = bill.payments.contains {
                calendar.isDate($0.dueDateForCycle, inSameDayAs: dueStart)
            }
            if alreadyPaid { continue }

            let resolvedAmount = bill.resolvedTotalAmountVND(usdRate: usdRate, fxFeePercent: fxFeePercent)
            let keywordScore = computeKeywordScore(noteFolded: noteFolded, bill: bill)
            let amountScore = computeAmountScore(
                parsedAmount: parsed.amount,
                expectedAmount: resolvedAmount,
                isVariable: bill.isVariableAmount
            )
            let totalScore = keywordScore * 0.55 + amountScore * 0.45

            // Strong keyword match on variable bill (e.g. EVN electricity) can match on its own.
            let passes = totalScore >= 0.55 || (bill.isVariableAmount && keywordScore >= 0.85)
            guard passes else { continue }

            let candidate = BillMatchCandidate(
                billID: bill.id,
                billName: bill.name,
                expectedAmount: resolvedAmount,
                score: min(1.0, totalScore)
            )
            if best == nil || candidate.score > best!.score {
                best = candidate
            }
        }

        return best
    }

    private static func computeKeywordScore(noteFolded: String, bill: Bill) -> Double {
        guard !noteFolded.isEmpty else { return 0 }
        let nameFolded = VietnameseRegexParser.foldDiacritics(bill.name)
        var terms: [String] = bill.keywords.map { VietnameseRegexParser.foldDiacritics($0) }
        terms.append(nameFolded)
        terms.append(contentsOf: nameFolded.split(separator: " ").map(String.init).filter { $0.count >= 3 && $0 != "tien" })

        let matched = terms.filter { !$0.isEmpty && noteFolded.contains($0) }
        guard !matched.isEmpty else { return 0 }
        if matched.contains(nameFolded) {
            return 1.0
        }
        return min(0.92, 0.55 + Double(matched.count) * 0.2)
    }

    private static func computeAmountScore(parsedAmount: Int64?, expectedAmount: Int64, isVariable: Bool) -> Double {
        guard let amount = parsedAmount, expectedAmount > 0 else { return 0 }
        let diff = abs(Double(amount - expectedAmount)) / Double(expectedAmount)
        if diff == 0 { return 1.0 }
        if diff <= 0.05 { return 0.9 }
        if diff <= (isVariable ? 0.35 : 0.12) { return 0.6 }
        return 0
    }
}
