import Foundation
import SwiftData

enum TransactionType: String, Codable, CaseIterable, Identifiable, Sendable {
    case expense
    case income
    case transfer

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .expense: return L10n.t("Chi tiêu", en: "Expense")
        case .income: return L10n.t("Thu nhập", en: "Income")
        case .transfer: return L10n.t("Chuyển ví", en: "Transfer")
        }
    }
}

enum PaymentMethod: String, Codable, CaseIterable, Sendable {
    case bankTransfer
    case card
    case cash
    case other

    var displayName: String {
        switch self {
        case .bankTransfer: return L10n.t("Chuyển khoản", en: "Transfer")
        case .card: return L10n.t("Thẻ", en: "Card")
        case .cash: return L10n.t("Tiền mặt", en: "Cash")
        case .other: return L10n.t("Khác", en: "Other")
        }
    }

    var shortLabel: String {
        displayName
    }

    var sfSymbol: String {
        switch self {
        case .bankTransfer: return "building.columns"
        case .card: return "creditcard"
        case .cash: return "banknote"
        case .other: return "ellipsis.circle"
        }
    }

    static func fromLegacyRaw(_ raw: String) -> PaymentMethod {
        if raw == "applePay" { return .card }
        return PaymentMethod(rawValue: raw) ?? .bankTransfer
    }
}

enum WalletKind: String, Codable, CaseIterable, Sendable {
    case bank
    case cash
    case creditCard
    case eWallet

    var displayName: String {
        switch self {
        case .bank: return L10n.t("Ngân hàng", en: "Bank")
        case .cash: return L10n.t("Tiền mặt", en: "Cash")
        case .creditCard: return L10n.t("Thẻ tín dụng", en: "Credit Card")
        case .eWallet: return L10n.t("Ví điện tử", en: "E-Wallet")
        }
    }

    var defaultSymbol: String {
        switch self {
        case .bank: return "building.columns"
        case .cash: return "banknote"
        case .creditCard: return "creditcard"
        case .eWallet: return "wallet.pass"
        }
    }
}

enum DebtKind: String, Codable, CaseIterable, Sendable {
    case lent
    case borrowed

    var displayName: String {
        switch self {
        case .lent: return L10n.t("Cho vay", en: "Lent")
        case .borrowed: return L10n.t("Đi vay", en: "Borrowed")
        }
    }
}

enum AppAppearance: String, Codable, CaseIterable, Sendable {
    case system
    case dark
    case light

    var displayName: String {
        switch self {
        case .system: return L10n.t("Theo hệ thống", en: "System")
        case .dark: return L10n.t("Tối", en: "Dark")
        case .light: return L10n.t("Sáng", en: "Light")
        }
    }
}

enum BillKind: String, Codable, CaseIterable, Sendable {
    case utility
    case subscription

    var displayName: String {
        switch self {
        case .utility: return L10n.t("Hóa đơn", en: "Bill")
        case .subscription: return L10n.t("Gói đăng ký", en: "Subscription")
        }
    }
}

enum SubscriptionState: String, Codable, CaseIterable, Sendable {
    case active
    case trial
    case paused
    case cancelled

    var displayName: String {
        switch self {
        case .active: return L10n.t("Đang dùng", en: "Active")
        case .trial: return L10n.t("Dùng thử", en: "Trial")
        case .paused: return L10n.t("Tạm dừng", en: "Paused")
        case .cancelled: return L10n.t("Đã hủy", en: "Cancelled")
        }
    }
}

enum BillCurrency: String, Codable, CaseIterable, Sendable {
    case vnd
    case usd

    var displayName: String {
        switch self {
        case .vnd: return "VND"
        case .usd: return "USD"
        }
    }
}

enum BillCycle: String, Codable, CaseIterable, Sendable {
    case monthly
    case quarterly
    case yearly
    case oneTime
    case installment

    var displayName: String {
        switch self {
        case .monthly: return L10n.t("Hàng tháng", en: "Monthly")
        case .quarterly: return L10n.t("Hàng quý", en: "Quarterly")
        case .yearly: return L10n.t("Hàng năm", en: "Yearly")
        case .oneTime: return L10n.t("Một lần", en: "One-time")
        case .installment: return L10n.t("Trả góp", en: "Installment")
        }
    }
}

enum BillStatus: String, Codable, CaseIterable, Sendable {
    case overdue
    case dueSoon
    case upcoming
    case paid
    case completed

    var displayName: String {
        switch self {
        case .overdue: return L10n.t("Quá hạn", en: "Overdue")
        case .dueSoon: return L10n.t("Sắp đóng", en: "Due soon")
        case .upcoming: return L10n.t("Đang chờ", en: "Upcoming")
        case .paid: return L10n.t("Đã đóng", en: "Paid")
        case .completed: return L10n.t("Hoàn tất", en: "Completed")
        }
    }
}

enum BudgetSourceMode: String, Codable, CaseIterable, Sendable {
    case fixedBudget
    case periodIncome

    var displayName: String {
        switch self {
        case .fixedBudget: return L10n.t("Ngân sách cố định", en: "Fixed budget")
        case .periodIncome: return L10n.t("Theo thu nhập kỳ", en: "Period income")
        }
    }
}

@Model
final class Wallet {
    var id: UUID = UUID()
    var name: String = ""
    var sfSymbol: String = "building.columns"
    var kindRaw: String = WalletKind.bank.rawValue
    var initialBalance: Int64 = 0
    var isDefault: Bool = false
    var isArchived: Bool = false
    var sortOrder: Int = 0

    var kind: WalletKind {
        get { WalletKind(rawValue: kindRaw) ?? .bank }
        set { kindRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        name: String,
        sfSymbol: String? = nil,
        kind: WalletKind = .bank,
        initialBalance: Int64 = 0,
        isDefault: Bool = false,
        isArchived: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.sfSymbol = sfSymbol ?? kind.defaultSymbol
        self.kindRaw = kind.rawValue
        self.initialBalance = initialBalance
        self.isDefault = isDefault
        self.isArchived = isArchived
        self.sortOrder = sortOrder
    }
}

@Model
final class Category {
    var id: UUID = UUID()
    var name: String = ""
    var sfSymbol: String = "circle.grid.2x2"
    var kindRaw: String = TransactionType.expense.rawValue
    var isHidden: Bool = false
    var isDefault: Bool = false
    var sortOrder: Int = 0

    var kind: TransactionType {
        get { TransactionType(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        name: String,
        sfSymbol: String,
        kind: TransactionType,
        isHidden: Bool = false,
        isDefault: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.sfSymbol = sfSymbol
        self.kindRaw = kind.rawValue
        self.isHidden = isHidden
        self.isDefault = isDefault
        self.sortOrder = sortOrder
    }
}

@Model
final class CategoryBudget {
    var id: UUID = UUID()
    var category: Category?
    var monthlyLimit: Int64 = 0

    init(
        id: UUID = UUID(),
        category: Category? = nil,
        monthlyLimit: Int64
    ) {
        self.id = id
        self.category = category
        self.monthlyLimit = max(0, monthlyLimit)
    }
}

@Model
final class DebtRecord {
    var id: UUID = UUID()
    var personName: String = ""
    var amount: Int64 = 0
    var kindRaw: String = DebtKind.lent.rawValue
    var dueDate: Date?
    var note: String = ""
    var isSettled: Bool = false
    var createdAt: Date = Date()
    var settledDate: Date?
    var settledTransactionID: UUID? = nil

    var kind: DebtKind {
        get { DebtKind(rawValue: kindRaw) ?? .lent }
        set { kindRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        personName: String,
        amount: Int64,
        kind: DebtKind = .lent,
        dueDate: Date? = nil,
        note: String = "",
        isSettled: Bool = false,
        createdAt: Date = Date(),
        settledDate: Date? = nil,
        settledTransactionID: UUID? = nil
    ) {
        self.id = id
        self.personName = personName
        self.amount = max(0, amount)
        self.kindRaw = kind.rawValue
        self.dueDate = dueDate
        self.note = note
        self.isSettled = isSettled
        self.createdAt = createdAt
        self.settledDate = settledDate
        self.settledTransactionID = settledTransactionID
    }
}

@Model
final class Transaction {
    var id: UUID = UUID()
    var amount: Int64 = 0
    var note: String = ""
    var date: Date = Date()
    var typeRaw: String = TransactionType.expense.rawValue
    var paymentMethodRaw: String = PaymentMethod.bankTransfer.rawValue
    var category: Category?
    var wallet: Wallet?
    var destinationWallet: Wallet?
    var linkedBillID: UUID?
    var rawInput: String?
    var createdAt: Date = Date()

    var type: TransactionType {
        get { TransactionType(rawValue: typeRaw) ?? .expense }
        set { typeRaw = newValue.rawValue }
    }

    var paymentMethod: PaymentMethod {
        get { PaymentMethod.fromLegacyRaw(paymentMethodRaw) }
        set { paymentMethodRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        amount: Int64,
        note: String,
        date: Date = Date(),
        type: TransactionType = .expense,
        paymentMethod: PaymentMethod = .bankTransfer,
        category: Category? = nil,
        wallet: Wallet? = nil,
        destinationWallet: Wallet? = nil,
        linkedBillID: UUID? = nil,
        rawInput: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.amount = max(0, amount)
        self.note = note
        self.date = date
        self.typeRaw = type.rawValue
        self.paymentMethodRaw = paymentMethod.rawValue
        self.category = category
        self.wallet = wallet
        self.destinationWallet = destinationWallet
        self.linkedBillID = linkedBillID
        self.rawInput = rawInput
        self.createdAt = createdAt
    }
}

@Model
final class Bill {
    var id: UUID = UUID()
    var name: String = ""
    var expectedAmount: Int64 = 0
    var isVariableAmount: Bool = false
    var category: Category?
    var cycleRaw: String = BillCycle.monthly.rawValue
    var nextDueDate: Date = Date()
    var reminderDaysBefore: Int = 3
    var installmentCurrent: Int?
    var installmentTotal: Int?
    var isCompleted: Bool = false
    var keywords: [String] = []
    var kindRaw: String = BillKind.utility.rawValue
    var sfSymbol: String? = nil
    var subscriptionStateRaw: String = SubscriptionState.active.rawValue
    var currencyRaw: String = BillCurrency.vnd.rawValue
    var foreignAmount: Double? = nil
    var applyForeignFee: Bool = true
    var trialEndDate: Date? = nil
    var sharedTotalMembers: Int = 1
    var autoRenew: Bool = true
    var wallet: Wallet? = nil
    var managementURL: String = ""

    @Relationship(deleteRule: .cascade, inverse: \BillPayment.bill)
    var payments: [BillPayment] = []

    var cycle: BillCycle {
        get { BillCycle(rawValue: cycleRaw) ?? .monthly }
        set { cycleRaw = newValue.rawValue }
    }

    var kind: BillKind {
        get { BillKind(rawValue: kindRaw) ?? .utility }
        set { kindRaw = newValue.rawValue }
    }

    var subscriptionState: SubscriptionState {
        get { SubscriptionState(rawValue: subscriptionStateRaw) ?? .active }
        set { subscriptionStateRaw = newValue.rawValue }
    }

    var currency: BillCurrency {
        get { BillCurrency(rawValue: currencyRaw) ?? .vnd }
        set { currencyRaw = newValue.rawValue }
    }

    var isActiveForBilling: Bool {
        !isCompleted && subscriptionState != .paused && subscriptionState != .cancelled
    }

    var countsTowardCashflow: Bool {
        !isCompleted && subscriptionState == .active
    }

    func resolvedTotalAmountVND(usdRate: Int64, fxFeePercent: Double) -> Int64 {
        if currency == .usd {
            let feeMultiplier = applyForeignFee ? (1.0 + max(0, fxFeePercent) / 100.0) : 1.0
            let raw = (foreignAmount ?? 0) * Double(usdRate) * feeMultiplier
            return max(0, Int64(raw.rounded()))
        }
        return expectedAmount
    }

    func userShareAmountVND(usdRate: Int64, fxFeePercent: Double) -> Int64 {
        let total = resolvedTotalAmountVND(usdRate: usdRate, fxFeePercent: fxFeePercent)
        return total / Int64(max(1, sharedTotalMembers))
    }

    func otherMembersShareTotalVND(usdRate: Int64, fxFeePercent: Double) -> Int64 {
        guard sharedTotalMembers > 1 else { return 0 }
        let total = resolvedTotalAmountVND(usdRate: usdRate, fxFeePercent: fxFeePercent)
        let userShare = userShareAmountVND(usdRate: usdRate, fxFeePercent: fxFeePercent)
        return max(0, total - userShare)
    }

    func normalizedMonthlyShareVND(usdRate: Int64, fxFeePercent: Double) -> Int64 {
        let share = userShareAmountVND(usdRate: usdRate, fxFeePercent: fxFeePercent)
        switch cycle {
        case .monthly, .installment: return share
        case .quarterly: return share / 3
        case .yearly: return share / 12
        case .oneTime: return 0
        }
    }

    init(
        id: UUID = UUID(),
        name: String,
        expectedAmount: Int64,
        isVariableAmount: Bool = false,
        category: Category? = nil,
        cycle: BillCycle = .monthly,
        nextDueDate: Date,
        reminderDaysBefore: Int = 3,
        installmentCurrent: Int? = nil,
        installmentTotal: Int? = nil,
        isCompleted: Bool = false,
        keywords: [String] = [],
        kind: BillKind = .utility,
        sfSymbol: String? = nil,
        subscriptionState: SubscriptionState = .active,
        currency: BillCurrency = .vnd,
        foreignAmount: Double? = nil,
        applyForeignFee: Bool = true,
        trialEndDate: Date? = nil,
        sharedTotalMembers: Int = 1,
        autoRenew: Bool = true,
        wallet: Wallet? = nil,
        managementURL: String = "",
        payments: [BillPayment] = []
    ) {
        self.id = id
        self.name = name
        self.expectedAmount = max(0, expectedAmount)
        self.isVariableAmount = isVariableAmount
        self.category = category
        self.cycleRaw = cycle.rawValue
        self.nextDueDate = nextDueDate
        self.reminderDaysBefore = max(0, reminderDaysBefore)
        self.installmentCurrent = installmentCurrent
        self.installmentTotal = installmentTotal
        self.isCompleted = isCompleted
        self.keywords = keywords
        self.kindRaw = kind.rawValue
        self.sfSymbol = sfSymbol
        self.subscriptionStateRaw = subscriptionState.rawValue
        self.currencyRaw = currency.rawValue
        self.foreignAmount = foreignAmount
        self.applyForeignFee = applyForeignFee
        self.trialEndDate = trialEndDate
        self.sharedTotalMembers = max(1, sharedTotalMembers)
        self.autoRenew = autoRenew
        self.wallet = wallet
        self.managementURL = managementURL
        self.payments = payments
    }
}

@Model
final class BillPayment {
    var id: UUID = UUID()
    var bill: Bill?
    var transactionID: UUID?
    var paidDate: Date = Date()
    var dueDateForCycle: Date = Date()
    var actualAmount: Int64 = 0

    init(
        id: UUID = UUID(),
        bill: Bill? = nil,
        transactionID: UUID? = nil,
        paidDate: Date,
        dueDateForCycle: Date,
        actualAmount: Int64
    ) {
        self.id = id
        self.bill = bill
        self.transactionID = transactionID
        self.paidDate = paidDate
        self.dueDateForCycle = dueDateForCycle
        self.actualAmount = max(0, actualAmount)
    }
}

@Model
final class SavingsGoal {
    var id: UUID = UUID()
    var name: String = ""
    var sfSymbol: String = "safari"
    var targetAmount: Int64 = 0
    var targetDate: Date?
    var plannedPerPeriod: Int64 = 0

    @Relationship(deleteRule: .cascade, inverse: \SavingsContribution.goal)
    var contributions: [SavingsContribution] = []

    var totalSaved: Int64 {
        max(0, contributions.reduce(0) { $0 + $1.amount })
    }

    init(
        id: UUID = UUID(),
        name: String,
        sfSymbol: String = "safari",
        targetAmount: Int64,
        targetDate: Date? = nil,
        plannedPerPeriod: Int64 = 0,
        contributions: [SavingsContribution] = []
    ) {
        self.id = id
        self.name = name
        self.sfSymbol = sfSymbol
        self.targetAmount = max(0, targetAmount)
        self.targetDate = targetDate
        self.plannedPerPeriod = max(0, plannedPerPeriod)
        self.contributions = contributions
    }
}

@Model
final class SavingsContribution {
    var id: UUID = UUID()
    var goal: SavingsGoal?
    var wallet: Wallet?
    var amount: Int64 = 0
    var date: Date = Date()
    var note: String = ""

    init(
        id: UUID = UUID(),
        goal: SavingsGoal? = nil,
        wallet: Wallet? = nil,
        amount: Int64,
        date: Date = Date(),
        note: String = ""
    ) {
        self.id = id
        self.goal = goal
        self.wallet = wallet
        self.amount = amount
        self.date = date
        self.note = note
    }
}

@Model
final class BudgetSettings {
    var id: UUID = UUID()
    var sourceModeRaw: String = BudgetSourceMode.fixedBudget.rawValue
    var monthlyBudgetAmount: Int64 = 12_000_000
    var periodStartDay: Int = 1
    var dueSoonWindowDays: Int = 7
    var appLockEnabled: Bool = false
    var appearanceRaw: String = AppAppearance.system.rawValue
    var hideBalancesByDefault: Bool = false
    var lastBackupDate: Date? = nil
    var hasCompletedOnboarding: Bool = false
    var dailyReminderEnabled: Bool = false
    var dailyReminderHour: Int = 21
    var dailyReminderMinute: Int = 0
    var usdToVndRate: Int64 = 25_500
    var foreignCardFeePercent: Double = 3.0

    var sourceMode: BudgetSourceMode {
        get { BudgetSourceMode(rawValue: sourceModeRaw) ?? .fixedBudget }
        set { sourceModeRaw = newValue.rawValue }
    }

    var appearance: AppAppearance {
        get { AppAppearance(rawValue: appearanceRaw) ?? .system }
        set { appearanceRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        sourceMode: BudgetSourceMode = .fixedBudget,
        monthlyBudgetAmount: Int64 = 12_000_000,
        periodStartDay: Int = 1,
        dueSoonWindowDays: Int = 7,
        appLockEnabled: Bool = false,
        appearance: AppAppearance = .system,
        hideBalancesByDefault: Bool = false,
        hasCompletedOnboarding: Bool = false,
        dailyReminderEnabled: Bool = false,
        dailyReminderHour: Int = 21,
        dailyReminderMinute: Int = 0,
        lastBackupDate: Date? = nil,
        usdToVndRate: Int64 = 25_500,
        foreignCardFeePercent: Double = 3.0
    ) {
        self.id = id
        self.sourceModeRaw = sourceMode.rawValue
        self.monthlyBudgetAmount = max(0, monthlyBudgetAmount)
        self.periodStartDay = min(31, max(1, periodStartDay))
        self.dueSoonWindowDays = min(30, max(1, dueSoonWindowDays))
        self.appLockEnabled = appLockEnabled
        self.appearanceRaw = appearance.rawValue
        self.hideBalancesByDefault = hideBalancesByDefault
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.dailyReminderEnabled = dailyReminderEnabled
        self.dailyReminderHour = min(23, max(0, dailyReminderHour))
        self.dailyReminderMinute = min(59, max(0, dailyReminderMinute))
        self.lastBackupDate = lastBackupDate
        self.usdToVndRate = max(1_000, usdToVndRate)
        self.foreignCardFeePercent = min(10.0, max(0.0, foreignCardFeePercent))
    }
}
