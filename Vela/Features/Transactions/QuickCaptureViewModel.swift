import Foundation
import Observation
import SwiftData

@Observable
@MainActor
final class QuickCaptureViewModel {
    var mode: TransactionType = .expense
    var expression: String = ""
    var noteText: String = ""
    var date: Date = Date()
    var paymentMethod: PaymentMethod = .bankTransfer
    var selectedCategoryID: UUID?
    var selectedWalletID: UUID?
    var destinationWalletID: UUID?

    // Natural-language quick input state
    var naturalInputText: String = ""
    var matchedBill: BillMatchCandidate?
    var linkMatchedBill: Bool = false
    var splitMembersCount: Int = 1
    var splitCreateDebt: Bool = true
    var isParsing: Bool = false
    var errorMessage: String?

    var isGroupSplit: Bool {
        mode == .expense && splitMembersCount > 1
    }

    var splitUserShare: Int64 {
        let total = computedAmount
        guard isGroupSplit else { return total }
        return total / Int64(max(1, splitMembersCount))
    }

    var splitOtherShare: Int64 {
        guard isGroupSplit else { return 0 }
        return max(0, computedAmount - splitUserShare)
    }

    private var hasExplicitPaymentMethod = false

    func clearExpression() {
        errorMessage = nil
        expression = ""
    }

    func syncPaymentMethod(for wallet: Wallet?) {
        guard !hasExplicitPaymentMethod, let wallet else { return }
        switch wallet.kind {
        case .cash: paymentMethod = .cash
        case .creditCard: paymentMethod = .card
        case .bank, .eWallet: paymentMethod = .bankTransfer
        }
    }

    var computedAmount: Int64 {
        Self.evaluateExpression(expression)
    }

    var hasOperator: Bool {
        expression.contains("+") || expression.contains("-") || expression.contains("×") || expression.contains("÷")
    }

    func appendKey(_ key: String) {
        errorMessage = nil
        switch key {
        case "⌫":
            if !expression.isEmpty {
                expression.removeLast()
            }
        case "+", "-", "×", "÷":
            guard !expression.isEmpty else { return }
            if let last = expression.last, "+-×÷".contains(last) {
                expression.removeLast()
            }
            expression.append(key)
        case "000":
            if expression.isEmpty || expression.last.map({ "+-×÷".contains($0) }) == true {
                return
            }
            if expression.count < 14 {
                expression.append("000")
            }
        default:
            if expression == "0" && key == "0" { return }
            if expression == "0" {
                expression = key
            } else if expression.count < 16 {
                expression.append(key)
            }
        }
    }

    func evaluateInPlace() {
        let value = computedAmount
        expression = value > 0 ? "\(value)" : ""
    }

    func applyNaturalLanguage(
        categories: [Category],
        bills: [Bill],
        settings: BudgetSettings
    ) async {
        let trimmed = naturalInputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        await applyParsedText(trimmed, categories: categories, bills: bills, settings: settings)
    }

    func applyReceiptImageData(
        _ data: Data,
        categories: [Category],
        bills: [Bill],
        settings: BudgetSettings
    ) async {
        isParsing = true
        errorMessage = nil
        defer { isParsing = false }

        do {
            let recognized = try await ReceiptOCRService.recognizeText(from: data)
            naturalInputText = recognized
            await applyParsedText(recognized, categories: categories, bills: bills, settings: settings)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func applyParsedText(
        _ text: String,
        categories: [Category],
        bills: [Bill],
        settings: BudgetSettings
    ) async {
        isParsing = true
        defer { isParsing = false }

        let parser = HybridTransactionParser()

        do {
            let result = try await parser.parse(
                text: text,
                defaultMethod: .bankTransfer,
                referenceDate: Date(),
                availableCategories: categories.map(\.name)
            )
            if let amount = result.amount, amount > 0 {
                expression = "\(amount)"
            }
            if !result.note.isEmpty {
                noteText = result.note
            }
            mode = result.type
            paymentMethod = result.paymentMethod
            hasExplicitPaymentMethod = true
            date = result.date

            if let suggested = result.suggestedCategoryName,
               let matchCat = categories.first(where: { $0.name == suggested }) {
                selectedCategoryID = matchCat.id
            }

            let period = BudgetPeriod.current(for: Date(), startDay: settings.periodStartDay)
            let candidate = BillMatcher.bestMatch(
                for: result,
                bills: bills,
                in: period,
                now: Date(),
                usdRate: settings.usdToVndRate,
                fxFeePercent: settings.foreignCardFeePercent
            )
            matchedBill = candidate
            linkMatchedBill = candidate != nil
        } catch {
            errorMessage = L10n.t("Không thể phân tích nội dung.", en: "Could not parse input.")
        }
    }

    var canSave: Bool {
        guard computedAmount > 0 else { return false }
        if mode == .transfer {
            return selectedWalletID != nil && destinationWalletID != nil && selectedWalletID != destinationWalletID
        }
        return true
    }

    func save(
        context: ModelContext,
        categories: [Category],
        wallets: [Wallet],
        bills: [Bill],
        settings: BudgetSettings? = nil
    ) -> Bool {
        let amount = computedAmount
        guard amount > 0 else {
            errorMessage = L10n.t("Nhập số tiền lớn hơn 0.", en: "Enter an amount greater than 0.")
            return false
        }

        let sourceWallet = wallets.first(where: { $0.id == selectedWalletID }) ?? wallets.first(where: { $0.isDefault && !$0.isArchived }) ?? wallets.first
        let destWallet = mode == .transfer ? wallets.first(where: { $0.id == destinationWalletID }) : nil
        if mode == .transfer && (sourceWallet == nil || destWallet == nil || sourceWallet?.id == destWallet?.id) {
            errorMessage = L10n.t("Chọn 2 ví khác nhau để chuyển tiền.", en: "Select two different wallets to transfer.")
            return false
        }

        let category = mode == .transfer ? nil : (categories.first(where: { $0.id == selectedCategoryID }) ?? categories.first(where: { $0.kind == mode && !$0.isHidden }))
        let cleanNote = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackNote = mode == .transfer ? L10n.t("Chuyển ví", en: "Transfer") : (category.map { L10n.categoryName($0.name) } ?? mode.displayName)
        let finalNote = cleanNote.isEmpty ? fallbackNote : cleanNote

        let targetBill: Bill? = (mode == .expense && linkMatchedBill ? matchedBill : nil).flatMap { cand in
            bills.first(where: { $0.id == cand.billID })
        }

        let txAmount = (isGroupSplit && !splitCreateDebt) ? splitUserShare : amount
        let tx = Transaction(
            amount: txAmount,
            note: finalNote,
            date: date,
            type: mode,
            paymentMethod: paymentMethod,
            category: category,
            wallet: sourceWallet,
            destinationWallet: destWallet,
            linkedBillID: targetBill?.id,
            rawInput: naturalInputText.isEmpty ? nil : naturalInputText
        )
        context.insert(tx)

        if isGroupSplit && splitCreateDebt && splitOtherShare > 0 {
            let dueDate = Calendar.current.date(byAdding: .day, value: 7, to: date)
            let debt = DebtRecord(
                personName: L10n.t("\(finalNote) (\(splitMembersCount - 1) người)", en: "\(finalNote) (\(splitMembersCount - 1) people)"),
                amount: splitOtherShare,
                kind: .lent,
                dueDate: dueDate,
                note: L10n.t("Chia \(splitMembersCount) người · Tổng \(VNDFormatter.format(amount))", en: "Split \(splitMembersCount) ways · Total \(VNDFormatter.format(amount))")
            )
            context.insert(debt)
        }

        if let targetBill {
            BillRollover.applyPayment(
                to: targetBill,
                actualAmount: txAmount,
                paidDate: date,
                linkedTransactionID: tx.id
            )
            NotificationService.rescheduleBillReminders(for: bills, settings: settings)
        }

        try? context.save()
        return true
    }

    static func evaluateExpression(_ expr: String) -> Int64 {
        let cleaned = expr.replacingOccurrences(of: " ", with: "")
        guard !cleaned.isEmpty else { return 0 }

        var numbers: [Double] = []
        var ops: [Character] = []
        var current = ""

        for ch in cleaned {
            if "+-×÷".contains(ch) {
                if !current.isEmpty {
                    numbers.append(Double(current) ?? 0)
                    current = ""
                }
                ops.append(ch)
            } else if ch.isNumber {
                current.append(ch)
            }
        }
        if !current.isEmpty {
            numbers.append(Double(current) ?? 0)
        }
        guard !numbers.isEmpty else { return 0 }

        // Pass 1: multiplication and division
        var collapsedNums: [Double] = [numbers[0]]
        var collapsedOps: [Character] = []
        for i in 0..<min(ops.count, numbers.count - 1) {
            let op = ops[i]
            let next = numbers[i + 1]
            if op == "×" {
                collapsedNums[collapsedNums.count - 1] *= next
            } else if op == "÷" {
                if next != 0 {
                    collapsedNums[collapsedNums.count - 1] /= next
                }
            } else {
                collapsedOps.append(op)
                collapsedNums.append(next)
            }
        }

        // Pass 2: addition and subtraction
        var total = collapsedNums[0]
        for i in 0..<min(collapsedOps.count, collapsedNums.count - 1) {
            let op = collapsedOps[i]
            let next = collapsedNums[i + 1]
            total = op == "+" ? total + next : total - next
        }

        guard total.isFinite else { return 0 }
        return max(0, Int64(total.rounded()))
    }
}
