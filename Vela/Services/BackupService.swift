import Foundation
import SwiftData

enum BackupError: LocalizedError, Equatable, Sendable {
    case unsupportedSchemaVersion(Int)
    case corruptedData

    var errorDescription: String? {
        switch self {
        case .unsupportedSchemaVersion(let version):
            return L10n.t("Phiên bản sao lưu (\(version)) chưa được hỗ trợ.", en: "Backup version (\(version)) is not supported.")
        case .corruptedData:
            return L10n.t("File sao lưu không hợp lệ hoặc bị hỏng.", en: "Backup file is invalid or corrupted.")
        }
    }
}

struct BackupPayload: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 3

    struct WalletDTO: Codable, Equatable, Sendable {
        let id: UUID
        let name: String
        let sfSymbol: String
        let kindRaw: String
        let initialBalance: Int64
        let isDefault: Bool
        let isArchived: Bool
        let sortOrder: Int
    }

    struct CategoryDTO: Codable, Equatable, Sendable {
        let id: UUID
        let name: String
        let sfSymbol: String
        let kindRaw: String
        let isHidden: Bool
        let isDefault: Bool
        let sortOrder: Int
    }

    struct CategoryBudgetDTO: Codable, Equatable, Sendable {
        let id: UUID
        let categoryID: UUID?
        let monthlyLimit: Int64
    }

    struct DebtRecordDTO: Codable, Equatable, Sendable {
        let id: UUID
        let personName: String
        let amount: Int64
        let kindRaw: String
        let dueDate: Date?
        let note: String
        let isSettled: Bool
        let createdAt: Date
        let settledDate: Date?
        let settledTransactionID: UUID?
    }

    struct TransactionDTO: Codable, Equatable, Sendable {
        let id: UUID
        let amount: Int64
        let note: String
        let date: Date
        let typeRaw: String
        let paymentMethodRaw: String
        let categoryID: UUID?
        let walletID: UUID?
        let destinationWalletID: UUID?
        let linkedBillID: UUID?
        let rawInput: String?
        let createdAt: Date
    }

    struct BillDTO: Codable, Equatable, Sendable {
        let id: UUID
        let name: String
        let expectedAmount: Int64
        let isVariableAmount: Bool
        let categoryID: UUID?
        let cycleRaw: String
        let nextDueDate: Date
        let reminderDaysBefore: Int
        let installmentCurrent: Int?
        let installmentTotal: Int?
        let isCompleted: Bool
        let keywords: [String]
        let kindRaw: String?
        let sfSymbol: String?
        let subscriptionStateRaw: String?
        let currencyRaw: String?
        let foreignAmount: Double?
        let applyForeignFee: Bool?
        let trialEndDate: Date?
        let sharedTotalMembers: Int?
        let autoRenew: Bool?
        let walletID: UUID?
        let managementURL: String?
    }

    struct BillPaymentDTO: Codable, Equatable, Sendable {
        let id: UUID
        let billID: UUID?
        let transactionID: UUID?
        let paidDate: Date
        let dueDateForCycle: Date
        let actualAmount: Int64
    }

    struct SavingsGoalDTO: Codable, Equatable, Sendable {
        let id: UUID
        let name: String
        let sfSymbol: String
        let targetAmount: Int64
        let targetDate: Date?
        let plannedPerPeriod: Int64
    }

    struct SavingsContributionDTO: Codable, Equatable, Sendable {
        let id: UUID
        let goalID: UUID?
        let walletID: UUID?
        let amount: Int64
        let date: Date
        let note: String
    }

    struct BudgetSettingsDTO: Codable, Equatable, Sendable {
        let id: UUID
        let sourceModeRaw: String
        let monthlyBudgetAmount: Int64
        let periodStartDay: Int
        let dueSoonWindowDays: Int
        let appLockEnabled: Bool
        let appearanceRaw: String?
        let hideBalancesByDefault: Bool?
        let dailyReminderEnabled: Bool?
        let dailyReminderHour: Int?
        let dailyReminderMinute: Int?
        let lastBackupDate: Date?
        let usdToVndRate: Int64?
        let foreignCardFeePercent: Double?
    }

    let schemaVersion: Int
    let exportedAt: Date
    let wallets: [WalletDTO]?
    let categories: [CategoryDTO]
    let categoryBudgets: [CategoryBudgetDTO]?
    let debts: [DebtRecordDTO]?
    let transactions: [TransactionDTO]
    let bills: [BillDTO]
    let billPayments: [BillPaymentDTO]
    let goals: [SavingsGoalDTO]
    let contributions: [SavingsContributionDTO]
    let settings: BudgetSettingsDTO?
}

@MainActor
enum BackupService {
    static func exportJSON(context: ModelContext) throws -> Data {
        let wallets = try context.fetch(FetchDescriptor<Wallet>())
        let categories = try context.fetch(FetchDescriptor<Category>())
        let budgets = try context.fetch(FetchDescriptor<CategoryBudget>())
        let debts = try context.fetch(FetchDescriptor<DebtRecord>())
        let transactions = try context.fetch(FetchDescriptor<Transaction>())
        let bills = try context.fetch(FetchDescriptor<Bill>())
        let billPayments = try context.fetch(FetchDescriptor<BillPayment>())
        let goals = try context.fetch(FetchDescriptor<SavingsGoal>())
        let contributions = try context.fetch(FetchDescriptor<SavingsContribution>())
        let settings = try context.fetch(FetchDescriptor<BudgetSettings>()).first

        let payload = BackupPayload(
            schemaVersion: BackupPayload.currentSchemaVersion,
            exportedAt: Date(),
            wallets: wallets.map {
                .init(id: $0.id, name: $0.name, sfSymbol: $0.sfSymbol, kindRaw: $0.kindRaw, initialBalance: $0.initialBalance, isDefault: $0.isDefault, isArchived: $0.isArchived, sortOrder: $0.sortOrder)
            },
            categories: categories.map {
                .init(id: $0.id, name: $0.name, sfSymbol: $0.sfSymbol, kindRaw: $0.kindRaw, isHidden: $0.isHidden, isDefault: $0.isDefault, sortOrder: $0.sortOrder)
            },
            categoryBudgets: budgets.map {
                .init(id: $0.id, categoryID: $0.category?.id, monthlyLimit: $0.monthlyLimit)
            },
            debts: debts.map {
                .init(id: $0.id, personName: $0.personName, amount: $0.amount, kindRaw: $0.kindRaw, dueDate: $0.dueDate, note: $0.note, isSettled: $0.isSettled, createdAt: $0.createdAt, settledDate: $0.settledDate, settledTransactionID: $0.settledTransactionID)
            },
            transactions: transactions.map {
                .init(id: $0.id, amount: $0.amount, note: $0.note, date: $0.date, typeRaw: $0.typeRaw, paymentMethodRaw: $0.paymentMethodRaw, categoryID: $0.category?.id, walletID: $0.wallet?.id, destinationWalletID: $0.destinationWallet?.id, linkedBillID: $0.linkedBillID, rawInput: $0.rawInput, createdAt: $0.createdAt)
            },
            bills: bills.map {
                .init(id: $0.id, name: $0.name, expectedAmount: $0.expectedAmount, isVariableAmount: $0.isVariableAmount, categoryID: $0.category?.id, cycleRaw: $0.cycleRaw, nextDueDate: $0.nextDueDate, reminderDaysBefore: $0.reminderDaysBefore, installmentCurrent: $0.installmentCurrent, installmentTotal: $0.installmentTotal, isCompleted: $0.isCompleted, keywords: $0.keywords, kindRaw: $0.kindRaw, sfSymbol: $0.sfSymbol, subscriptionStateRaw: $0.subscriptionStateRaw, currencyRaw: $0.currencyRaw, foreignAmount: $0.foreignAmount, applyForeignFee: $0.applyForeignFee, trialEndDate: $0.trialEndDate, sharedTotalMembers: $0.sharedTotalMembers, autoRenew: $0.autoRenew, walletID: $0.wallet?.id, managementURL: $0.managementURL)
            },
            billPayments: billPayments.map {
                .init(id: $0.id, billID: $0.bill?.id, transactionID: $0.transactionID, paidDate: $0.paidDate, dueDateForCycle: $0.dueDateForCycle, actualAmount: $0.actualAmount)
            },
            goals: goals.map {
                .init(id: $0.id, name: $0.name, sfSymbol: $0.sfSymbol, targetAmount: $0.targetAmount, targetDate: $0.targetDate, plannedPerPeriod: $0.plannedPerPeriod)
            },
            contributions: contributions.map {
                .init(id: $0.id, goalID: $0.goal?.id, walletID: $0.wallet?.id, amount: $0.amount, date: $0.date, note: $0.note)
            },
            settings: settings.map {
                .init(id: $0.id, sourceModeRaw: $0.sourceModeRaw, monthlyBudgetAmount: $0.monthlyBudgetAmount, periodStartDay: $0.periodStartDay, dueSoonWindowDays: $0.dueSoonWindowDays, appLockEnabled: $0.appLockEnabled, appearanceRaw: $0.appearanceRaw, hideBalancesByDefault: $0.hideBalancesByDefault, dailyReminderEnabled: $0.dailyReminderEnabled, dailyReminderHour: $0.dailyReminderHour, dailyReminderMinute: $0.dailyReminderMinute, lastBackupDate: $0.lastBackupDate, usdToVndRate: $0.usdToVndRate, foreignCardFeePercent: $0.foreignCardFeePercent)
            }
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    static func importJSON(_ data: Data, into context: ModelContext) throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload: BackupPayload
        do {
            payload = try decoder.decode(BackupPayload.self, from: data)
        } catch {
            throw BackupError.corruptedData
        }

        // Accept v1, v2, and v3 backups cleanly.
        guard (1...BackupPayload.currentSchemaVersion).contains(payload.schemaVersion) else {
            throw BackupError.unsupportedSchemaVersion(payload.schemaVersion)
        }

        let walletDTOs = payload.wallets ?? []
        let budgetDTOs = payload.categoryBudgets ?? []
        let debtDTOs = payload.debts ?? []

        guard Set(walletDTOs.map(\.id)).count == walletDTOs.count,
              Set(payload.categories.map(\.id)).count == payload.categories.count,
              Set(payload.transactions.map(\.id)).count == payload.transactions.count,
              Set(payload.bills.map(\.id)).count == payload.bills.count,
              Set(payload.goals.map(\.id)).count == payload.goals.count else {
            throw BackupError.corruptedData
        }

        do {
            try deleteAll(in: context)

            var walletMap: [UUID: Wallet] = [:]
            for dto in walletDTOs {
                let wallet = Wallet(id: dto.id, name: dto.name, sfSymbol: dto.sfSymbol, kind: WalletKind(rawValue: dto.kindRaw) ?? .bank, initialBalance: dto.initialBalance, isDefault: dto.isDefault, isArchived: dto.isArchived, sortOrder: dto.sortOrder)
                context.insert(wallet)
                walletMap[dto.id] = wallet
            }

            var categoryMap: [UUID: Category] = [:]
            for dto in payload.categories {
                let category = Category(id: dto.id, name: dto.name, sfSymbol: dto.sfSymbol, kind: TransactionType(rawValue: dto.kindRaw) ?? .expense, isHidden: dto.isHidden, isDefault: dto.isDefault, sortOrder: dto.sortOrder)
                context.insert(category)
                categoryMap[dto.id] = category
            }

            for dto in budgetDTOs {
                context.insert(CategoryBudget(id: dto.id, category: dto.categoryID.flatMap { categoryMap[$0] }, monthlyLimit: dto.monthlyLimit))
            }

            for dto in debtDTOs {
                context.insert(DebtRecord(id: dto.id, personName: dto.personName, amount: dto.amount, kind: DebtKind(rawValue: dto.kindRaw) ?? .lent, dueDate: dto.dueDate, note: dto.note, isSettled: dto.isSettled, createdAt: dto.createdAt, settledDate: dto.settledDate, settledTransactionID: dto.settledTransactionID))
            }

            var billMap: [UUID: Bill] = [:]
            for dto in payload.bills {
                let bill = Bill(
                    id: dto.id,
                    name: dto.name,
                    expectedAmount: dto.expectedAmount,
                    isVariableAmount: dto.isVariableAmount,
                    category: dto.categoryID.flatMap { categoryMap[$0] },
                    cycle: BillCycle(rawValue: dto.cycleRaw) ?? .monthly,
                    nextDueDate: dto.nextDueDate,
                    reminderDaysBefore: dto.reminderDaysBefore,
                    installmentCurrent: dto.installmentCurrent,
                    installmentTotal: dto.installmentTotal,
                    isCompleted: dto.isCompleted,
                    keywords: dto.keywords,
                    kind: BillKind(rawValue: dto.kindRaw ?? "") ?? .utility,
                    sfSymbol: dto.sfSymbol,
                    subscriptionState: SubscriptionState(rawValue: dto.subscriptionStateRaw ?? "") ?? .active,
                    currency: BillCurrency(rawValue: dto.currencyRaw ?? "") ?? .vnd,
                    foreignAmount: dto.foreignAmount,
                    applyForeignFee: dto.applyForeignFee ?? true,
                    trialEndDate: dto.trialEndDate,
                    sharedTotalMembers: dto.sharedTotalMembers ?? 1,
                    autoRenew: dto.autoRenew ?? true,
                    wallet: dto.walletID.flatMap { walletMap[$0] },
                    managementURL: dto.managementURL ?? ""
                )
                context.insert(bill)
                billMap[dto.id] = bill
            }

            for dto in payload.billPayments {
                let bill = dto.billID.flatMap { billMap[$0] }
                let payment = BillPayment(id: dto.id, bill: bill, transactionID: dto.transactionID, paidDate: dto.paidDate, dueDateForCycle: dto.dueDateForCycle, actualAmount: dto.actualAmount)
                context.insert(payment)
                if let bill, !bill.payments.contains(where: { $0.id == payment.id }) {
                    bill.payments.append(payment)
                }
            }

            for dto in payload.transactions {
                context.insert(Transaction(id: dto.id, amount: dto.amount, note: dto.note, date: dto.date, type: TransactionType(rawValue: dto.typeRaw) ?? .expense, paymentMethod: PaymentMethod.fromLegacyRaw(dto.paymentMethodRaw), category: dto.categoryID.flatMap { categoryMap[$0] }, wallet: dto.walletID.flatMap { walletMap[$0] }, destinationWallet: dto.destinationWalletID.flatMap { walletMap[$0] }, linkedBillID: dto.linkedBillID, rawInput: dto.rawInput, createdAt: dto.createdAt))
            }

            var goalMap: [UUID: SavingsGoal] = [:]
            for dto in payload.goals {
                let goal = SavingsGoal(id: dto.id, name: dto.name, sfSymbol: dto.sfSymbol, targetAmount: dto.targetAmount, targetDate: dto.targetDate, plannedPerPeriod: dto.plannedPerPeriod)
                context.insert(goal)
                goalMap[dto.id] = goal
            }

            for dto in payload.contributions {
                let goal = dto.goalID.flatMap { goalMap[$0] }
                let contribution = SavingsContribution(id: dto.id, goal: goal, wallet: dto.walletID.flatMap { walletMap[$0] }, amount: dto.amount, date: dto.date, note: dto.note)
                context.insert(contribution)
                if let goal, !goal.contributions.contains(where: { $0.id == contribution.id }) {
                    goal.contributions.append(contribution)
                }
            }

            if let s = payload.settings {
                context.insert(BudgetSettings(id: s.id, sourceMode: BudgetSourceMode(rawValue: s.sourceModeRaw) ?? .fixedBudget, monthlyBudgetAmount: s.monthlyBudgetAmount, periodStartDay: s.periodStartDay, dueSoonWindowDays: s.dueSoonWindowDays, appLockEnabled: s.appLockEnabled, appearance: AppAppearance(rawValue: s.appearanceRaw ?? "") ?? .system, hideBalancesByDefault: s.hideBalancesByDefault ?? false, hasCompletedOnboarding: true, dailyReminderEnabled: s.dailyReminderEnabled ?? false, dailyReminderHour: s.dailyReminderHour ?? 21, dailyReminderMinute: s.dailyReminderMinute ?? 0, lastBackupDate: s.lastBackupDate, usdToVndRate: s.usdToVndRate ?? 25_500, foreignCardFeePercent: s.foreignCardFeePercent ?? 3.0))
            } else {
                _ = DefaultCategories.ensureSettings(in: context)
            }

            if payload.categories.isEmpty {
                DefaultCategories.seed(into: context)
            }
            if walletDTOs.isEmpty {
                DefaultCategories.seedDefaultWallets(into: context)
            }

            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    static func exportCSV(transactions: [Transaction]) -> String {
        let formatter = ISO8601DateFormatter()
        var rows: [String] = ["\u{FEFF}Ngày,Loại,Số tiền (VND),Nội dung,Danh mục,Ví,Phương thức"]

        for tx in transactions.sorted(by: { $0.date > $1.date }) {
            let dateStr = formatter.string(from: tx.date)
            let typeStr = tx.type.displayName
            let signedAmount = tx.type == .expense ? -tx.amount : tx.amount
            let noteStr = escapeCSV(tx.note)
            let catStr = escapeCSV(tx.category?.name ?? "")
            let walletStr = escapeCSV(tx.wallet?.name ?? "")
            let methodStr = escapeCSV(tx.paymentMethod.displayName)
            rows.append("\(dateStr),\(typeStr),\(signedAmount),\(noteStr),\(catStr),\(walletStr),\(methodStr)")
        }

        return rows.joined(separator: "\n")
    }

    private static func escapeCSV(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }

    private static func deleteAll(in context: ModelContext) throws {
        for item in try context.fetch(FetchDescriptor<BillPayment>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<SavingsContribution>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<CategoryBudget>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<DebtRecord>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<Transaction>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<Bill>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<SavingsGoal>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<Wallet>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<Category>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<BudgetSettings>()) { context.delete(item) }
    }
}
