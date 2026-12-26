import AppIntents
import Foundation
import SwiftData

struct LogVelaTransactionIntent: AppIntent {
    static let title: LocalizedStringResource = "Ghi giao dịch Vela / Log Vela Transaction"
    static let description = IntentDescription(
        "Ghi nhanh giao dịch vào Vela (hỗ trợ Automation Apple Pay). / Quickly log a transaction in Vela (supports Apple Pay Automation)."
    )
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Số tiền / Amount")
    var amount: Double

    @Parameter(title: "Nội dung / Merchant")
    var note: String

    @Parameter(title: "Thu nhập / Income", default: false)
    var isIncome: Bool

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let rounded = Int64(amount.rounded())
        guard rounded > 0 else {
            return .result(
                dialog: IntentDialog(
                    stringLiteral: L10n.t("Số tiền phải lớn hơn 0.", en: "Amount must be greater than 0.")
                )
            )
        }

        let context = VelaModelContainer.shared.mainContext
        DefaultCategories.seed(into: context)
        DefaultCategories.seedDefaultWallets(into: context)
        let settings = DefaultCategories.ensureSettings(in: context)

        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let wallets = (try? context.fetch(FetchDescriptor<Wallet>())) ?? []
        let bills = (try? context.fetch(FetchDescriptor<Bill>())) ?? []

        let activeWallets = wallets.filter { !$0.isArchived }
        let wallet = activeWallets.first(where: { $0.isDefault }) ?? activeWallets.first

        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let parseInput = trimmedNote.isEmpty ? "\(rounded)" : "\(trimmedNote) \(rounded)"
        let parsed = VietnameseRegexParser().parseSync(
            text: parseInput,
            defaultMethod: .card,
            referenceDate: Date(),
            availableCategories: categories.map(\.name)
        )

        let txType: TransactionType = isIncome ? .income : .expense
        let category = categories.first(where: { $0.kind == txType && $0.name == parsed.suggestedCategoryName })
            ?? categories.first(where: { $0.kind == txType && !$0.isHidden })

        let finalNote: String
        if !trimmedNote.isEmpty {
            finalNote = trimmedNote
        } else if let catName = category?.name {
            finalNote = L10n.categoryName(catName)
        } else {
            finalNote = txType.displayName
        }

        var matchedBill: Bill? = nil
        if !isIncome {
            var billCandidate = parsed
            billCandidate.amount = rounded
            billCandidate.type = .expense
            let period = BudgetPeriod.current(for: Date(), startDay: settings.periodStartDay)
            if let best = BillMatcher.bestMatch(
                for: billCandidate,
                bills: bills,
                in: period,
                now: Date(),
                usdRate: settings.usdToVndRate,
                fxFeePercent: settings.foreignCardFeePercent
            ) {
                matchedBill = bills.first(where: { $0.id == best.billID })
            }
        }

        let tx = Transaction(
            amount: rounded,
            note: finalNote,
            date: Date(),
            type: txType,
            paymentMethod: .card,
            category: category,
            wallet: wallet,
            linkedBillID: matchedBill?.id,
            rawInput: "Shortcut: \(parseInput)"
        )
        context.insert(tx)

        if let matchedBill {
            BillRollover.applyPayment(
                to: matchedBill,
                actualAmount: rounded,
                paidDate: Date(),
                linkedTransactionID: tx.id
            )
            NotificationService.rescheduleBillReminders(for: bills, settings: settings)
        }

        try? context.save()
        let formatted = VNDFormatter.format(rounded)
        return .result(
            dialog: IntentDialog(
                stringLiteral: L10n.t("Đã ghi \(formatted) — \(finalNote)", en: "Logged \(formatted) — \(finalNote)")
            )
        )
    }
}

struct QuickLogTextIntent: AppIntent {
    static let title: LocalizedStringResource = "Ghi nhanh bằng chữ / Quick Log Text"
    static let description = IntentDescription(
        "Phân tích văn bản giao dịch (VD: cafe 45k) và lưu vào Vela. / Parse transaction text (e.g. coffee 45k) and save to Vela."
    )
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Văn bản / Text")
    var inputText: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .result(
                dialog: IntentDialog(
                    stringLiteral: L10n.t("Vui lòng nhập nội dung giao dịch.", en: "Please enter a transaction description.")
                )
            )
        }

        let context = VelaModelContainer.shared.mainContext
        DefaultCategories.seed(into: context)
        DefaultCategories.seedDefaultWallets(into: context)
        let settings = DefaultCategories.ensureSettings(in: context)

        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let wallets = (try? context.fetch(FetchDescriptor<Wallet>())) ?? []
        let bills = (try? context.fetch(FetchDescriptor<Bill>())) ?? []

        let activeWallets = wallets.filter { !$0.isArchived }
        let wallet = activeWallets.first(where: { $0.isDefault }) ?? activeWallets.first

        let parsed = try await HybridTransactionParser().parse(
            text: trimmed,
            defaultMethod: .bankTransfer,
            referenceDate: Date(),
            availableCategories: categories.map(\.name)
        )

        guard let amount = parsed.amount, amount > 0 else {
            return .result(
                dialog: IntentDialog(
                    stringLiteral: L10n.t("Không tìm thấy số tiền hợp lệ trong văn bản.", en: "No valid amount found in text.")
                )
            )
        }

        let category = categories.first(where: { $0.kind == parsed.type && $0.name == parsed.suggestedCategoryName })
            ?? categories.first(where: { $0.kind == parsed.type && !$0.isHidden })

        let finalNote = parsed.note.isEmpty
            ? (category.map { L10n.categoryName($0.name) } ?? parsed.type.displayName)
            : parsed.note

        var matchedBill: Bill? = nil
        if parsed.type == .expense {
            let period = BudgetPeriod.current(for: Date(), startDay: settings.periodStartDay)
            if let best = BillMatcher.bestMatch(
                for: parsed,
                bills: bills,
                in: period,
                now: Date(),
                usdRate: settings.usdToVndRate,
                fxFeePercent: settings.foreignCardFeePercent
            ) {
                matchedBill = bills.first(where: { $0.id == best.billID })
            }
        }

        let tx = Transaction(
            amount: amount,
            note: finalNote,
            date: parsed.date,
            type: parsed.type,
            paymentMethod: parsed.paymentMethod,
            category: category,
            wallet: wallet,
            linkedBillID: matchedBill?.id,
            rawInput: "Shortcut: \(trimmed)"
        )
        context.insert(tx)

        if let matchedBill {
            BillRollover.applyPayment(
                to: matchedBill,
                actualAmount: amount,
                paidDate: parsed.date,
                linkedTransactionID: tx.id
            )
            NotificationService.rescheduleBillReminders(for: bills, settings: settings)
        }

        try? context.save()
        let formatted = VNDFormatter.format(amount)
        return .result(
            dialog: IntentDialog(
                stringLiteral: L10n.t("Đã ghi \(formatted) — \(finalNote)", en: "Logged \(formatted) — \(finalNote)")
            )
        )
    }
}

struct VelaShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogVelaTransactionIntent(),
            phrases: [
                "Log transaction in \(.applicationName)",
                "Ghi giao dịch trong \(.applicationName)"
            ],
            shortTitle: "Ghi giao dịch",
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: QuickLogTextIntent(),
            phrases: [
                "Quick log in \(.applicationName)",
                "Ghi nhanh trong \(.applicationName)"
            ],
            shortTitle: "Ghi nhanh",
            systemImageName: "text.cursor"
        )
    }
}
