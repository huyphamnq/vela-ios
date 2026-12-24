import Foundation
import SwiftData

@MainActor
enum SampleDataSeeder {
    static func seedDemoData(into context: ModelContext) {
        clearAllData(in: context, seedStarterWallets: false)
        DefaultCategories.seed(into: context)
        let settings = DefaultCategories.ensureSettings(in: context)
        settings.sourceMode = .fixedBudget
        settings.monthlyBudgetAmount = 14_000_000
        settings.periodStartDay = 1
        settings.hasCompletedOnboarding = true

        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        func cat(_ name: String) -> Category? {
            categories.first(where: { $0.name == name })
        }

        // Wallets
        let vcb = Wallet(name: "Vietcombank", kind: .bank, initialBalance: 18_500_000, isDefault: true, sortOrder: 0)
        let cash = Wallet(name: "Tiền mặt", kind: .cash, initialBalance: 2_400_000, isDefault: false, sortOrder: 1)
        let card = Wallet(name: "Thẻ tín dụng", kind: .creditCard, initialBalance: 0, isDefault: false, sortOrder: 2)
        context.insert(vcb)
        context.insert(cash)
        context.insert(card)

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func daysAgo(_ offset: Int, hour: Int = 12) -> Date {
            let base = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: 15, second: 0, of: base) ?? base
        }
        func daysAhead(_ offset: Int) -> Date {
            calendar.date(byAdding: .day, value: offset, to: today) ?? today
        }

        // Utility Bills & Installments
        let evn = Bill(name: "Tiền điện EVN", expectedAmount: 650_000, isVariableAmount: true, category: cat("Hóa đơn & Nhà cửa"), cycle: .monthly, nextDueDate: daysAhead(2), keywords: ["evn", "dien"], kind: .utility, wallet: vcb)
        let macbook = Bill(name: "Trả góp MacBook", expectedAmount: 3_500_000, category: cat("Mua sắm"), cycle: .installment, nextDueDate: daysAhead(5), installmentCurrent: 3, installmentTotal: 12, keywords: ["macbook", "tra gop"], kind: .utility, wallet: vcb)
        let rent = Bill(name: "Tiền nhà", expectedAmount: 3_500_000, category: cat("Hóa đơn & Nhà cửa"), cycle: .monthly, nextDueDate: daysAhead(16), keywords: ["tien nha"], kind: .utility, wallet: vcb)

        // Subscriptions (USD conversion, Family Split, Free Trial, Paused Savings)
        let claude = Bill(name: "Claude Pro", expectedAmount: 525_300, category: cat("Hóa đơn & Nhà cửa"), cycle: .monthly, nextDueDate: daysAhead(3), keywords: ["claude", "anthropic"], kind: .subscription, sfSymbol: "cpu", currency: .usd, foreignAmount: 20, applyForeignFee: true, wallet: card, managementURL: "https://claude.ai/settings/billing")
        let icloud = Bill(name: "iCloud+ 200GB", expectedAmount: 59_000, category: cat("Giải trí"), cycle: .monthly, nextDueDate: daysAhead(4), keywords: ["icloud", "apple.com/bill"], kind: .subscription, sfSymbol: "icloud", wallet: card, managementURL: "https://apps.apple.com/account/subscriptions")
        let ytFamily = Bill(name: "YouTube Family", expectedAmount: 149_000, category: cat("Giải trí"), cycle: .monthly, nextDueDate: daysAhead(5), keywords: ["youtube", "yt family"], kind: .subscription, sfSymbol: "play.rectangle.on.rectangle", sharedTotalMembers: 5, wallet: card, managementURL: "https://www.youtube.com/paid_memberships")
        let cursor = Bill(name: "Cursor Pro", expectedAmount: 525_300, category: cat("Hóa đơn & Nhà cửa"), cycle: .monthly, nextDueDate: daysAhead(4), keywords: ["cursor"], kind: .subscription, sfSymbol: "chevron.left.forwardslash.chevron.right", subscriptionState: .trial, currency: .usd, foreignAmount: 20, applyForeignFee: true, trialEndDate: daysAhead(4), wallet: card, managementURL: "https://www.cursor.com/settings")
        let netflix = Bill(name: "Netflix", expectedAmount: 260_000, category: cat("Giải trí"), cycle: .monthly, nextDueDate: daysAhead(20), keywords: ["netflix"], kind: .subscription, sfSymbol: "tv", subscriptionState: .paused, wallet: card, managementURL: "https://www.netflix.com/youraccount")

        [evn, macbook, rent, claude, icloud, ytFamily, cursor, netflix].forEach { context.insert($0) }

        // Transactions
        let rentTx = Transaction(amount: 3_500_000, note: "Tiền nhà tháng này", date: daysAgo(6, hour: 9), type: .expense, paymentMethod: .bankTransfer, category: cat("Hóa đơn & Nhà cửa"), wallet: vcb, linkedBillID: rent.id)
        let rentPay = BillPayment(bill: rent, transactionID: rentTx.id, paidDate: daysAgo(6), dueDateForCycle: daysAgo(6), actualAmount: 3_500_000)
        context.insert(rentPay)
        rent.payments.append(rentPay)

        let demoTransactions: [Transaction] = [
            Transaction(amount: 22_000_000, note: "Lương tháng", date: daysAgo(8, hour: 10), type: .income, paymentMethod: .bankTransfer, category: cat("Lương"), wallet: vcb),
            Transaction(amount: 2_000_000, note: "Thưởng dự án", date: daysAgo(3, hour: 16), type: .income, paymentMethod: .bankTransfer, category: cat("Thưởng"), wallet: vcb),
            Transaction(amount: 55_000, note: "Highlands Coffee", date: daysAgo(0, hour: 8), type: .expense, paymentMethod: .card, category: cat("Ăn uống"), wallet: card),
            Transaction(amount: 82_000, note: "GrabCar đi làm", date: daysAgo(0, hour: 9), type: .expense, paymentMethod: .bankTransfer, category: cat("Di chuyển"), wallet: vcb),
            Transaction(amount: 65_000, note: "Bún bò Huế", date: daysAgo(1, hour: 12), type: .expense, paymentMethod: .cash, category: cat("Ăn uống"), wallet: cash),
            Transaction(amount: 248_000, note: "Siêu thị WinMart", date: daysAgo(1, hour: 18), type: .expense, paymentMethod: .card, category: cat("Mua sắm"), wallet: card),
            Transaction(amount: 120_000, note: "Đổ xăng", date: daysAgo(2, hour: 17), type: .expense, paymentMethod: .cash, category: cat("Di chuyển"), wallet: cash),
            Transaction(amount: 450_000, note: "Ăn tối bạn bè", date: daysAgo(3, hour: 20), type: .expense, paymentMethod: .bankTransfer, category: cat("Ăn uống"), wallet: vcb),
            Transaction(amount: 890_000, note: "Mua áo Uniqlo", date: daysAgo(5, hour: 15), type: .expense, paymentMethod: .card, category: cat("Mua sắm"), wallet: card),
            Transaction(amount: 185_000, note: "Nhà thuốc Long Châu", date: daysAgo(7, hour: 11), type: .expense, paymentMethod: .bankTransfer, category: cat("Sức khỏe"), wallet: vcb),
            Transaction(amount: 1_000_000, note: "Rút tiền mặt", date: daysAgo(2, hour: 14), type: .transfer, paymentMethod: .bankTransfer, wallet: vcb, destinationWallet: cash),
            rentTx
        ]
        demoTransactions.forEach { context.insert($0) }

        // Category Budgets
        let budgets: [(String, Int64)] = [
            ("Ăn uống", 3_500_000),
            ("Di chuyển", 1_200_000),
            ("Mua sắm", 2_500_000),
            ("Hóa đơn & Nhà cửa", 5_000_000)
        ]
        for (name, limit) in budgets {
            if let category = cat(name) {
                context.insert(CategoryBudget(category: category, monthlyLimit: limit))
            }
        }

        // Debts
        context.insert(DebtRecord(personName: "Minh Anh", amount: 1_200_000, kind: .lent, dueDate: daysAhead(10), note: "Ứng tiền vé máy bay"))
        context.insert(DebtRecord(personName: "Hoàng Nam", amount: 500_000, kind: .borrowed, dueDate: daysAhead(6), note: "Ăn chung cuối tuần"))

        // Savings Goals
        let japan = SavingsGoal(name: "Du lịch Nhật", sfSymbol: "airplane", targetAmount: 35_000_000, targetDate: daysAhead(180), plannedPerPeriod: 2_500_000)
        let emergency = SavingsGoal(name: "Quỹ dự phòng", sfSymbol: "shield", targetAmount: 60_000_000, plannedPerPeriod: 3_000_000)
        context.insert(japan)
        context.insert(emergency)
        let c1 = SavingsContribution(goal: japan, wallet: vcb, amount: 1_500_000, date: daysAgo(5), note: "Trích tháng này")
        let c2 = SavingsContribution(goal: emergency, wallet: vcb, amount: 2_000_000, date: daysAgo(5), note: "Đầu tháng")
        context.insert(c1)
        context.insert(c2)
        japan.contributions.append(c1)
        emergency.contributions.append(c2)

        try? context.save()
    }

    static func clearAllData(in context: ModelContext, seedStarterWallets: Bool = true) {
        for item in (try? context.fetch(FetchDescriptor<BillPayment>())) ?? [] { context.delete(item) }
        for item in (try? context.fetch(FetchDescriptor<SavingsContribution>())) ?? [] { context.delete(item) }
        for item in (try? context.fetch(FetchDescriptor<CategoryBudget>())) ?? [] { context.delete(item) }
        for item in (try? context.fetch(FetchDescriptor<DebtRecord>())) ?? [] { context.delete(item) }
        for item in (try? context.fetch(FetchDescriptor<Transaction>())) ?? [] { context.delete(item) }
        for item in (try? context.fetch(FetchDescriptor<Bill>())) ?? [] { context.delete(item) }
        for item in (try? context.fetch(FetchDescriptor<SavingsGoal>())) ?? [] { context.delete(item) }
        for item in (try? context.fetch(FetchDescriptor<Wallet>())) ?? [] { context.delete(item) }
        try? context.save()

        DefaultCategories.seed(into: context)
        if seedStarterWallets {
            DefaultCategories.seedDefaultWallets(into: context)
        }
        _ = DefaultCategories.ensureSettings(in: context)
        try? context.save()
    }
}
