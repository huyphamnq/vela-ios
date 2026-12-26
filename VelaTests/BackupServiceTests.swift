import SwiftData
import XCTest
@testable import Vela

@MainActor
final class BackupServiceTests: XCTestCase {
    private func makeInMemoryContainer() throws -> ModelContainer {
        let schema = Schema([
            Wallet.self,
            Vela.Category.self,
            CategoryBudget.self,
            DebtRecord.self,
            Transaction.self,
            Bill.self,
            BillPayment.self,
            SavingsGoal.self,
            SavingsContribution.self,
            BudgetSettings.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    func testRoundTripV2PreservesWalletsBudgetsDebtsAndRelationships() throws {
        let sourceContainer = try makeInMemoryContainer()
        let src = sourceContainer.mainContext
        DefaultCategories.seed(into: src)
        let settings = DefaultCategories.ensureSettings(in: src)
        settings.periodStartDay = 25
        settings.monthlyBudgetAmount = 15_000_000
        settings.appearance = .light
        settings.usdToVndRate = 26_000
        settings.foreignCardFeePercent = 2.5

        let vcb = Wallet(name: "Vietcombank", kind: .bank, initialBalance: 10_000_000, isDefault: true)
        let cash = Wallet(name: "Tiền mặt", kind: .cash, initialBalance: 1_000_000)
        src.insert(vcb)
        src.insert(cash)

        let categories = try src.fetch(FetchDescriptor<Vela.Category>())
        let food = categories.first(where: { $0.name == "Ăn uống" })
        let home = categories.first(where: { $0.name == "Hóa đơn & Nhà cửa" })

        src.insert(CategoryBudget(category: food, monthlyLimit: 3_000_000))
        src.insert(DebtRecord(personName: "Minh Anh", amount: 500_000, kind: .lent))

        let bill = Bill(name: "Tiền nhà", expectedAmount: 3_500_000, category: home, cycle: .monthly, nextDueDate: Date())
        src.insert(bill)
        let claude = Bill(
            name: "Claude Pro",
            expectedAmount: 533_000,
            category: home,
            cycle: .monthly,
            nextDueDate: Date(),
            kind: .subscription,
            sfSymbol: "cpu",
            subscriptionState: .trial,
            currency: .usd,
            foreignAmount: 20,
            applyForeignFee: true,
            trialEndDate: Date(),
            sharedTotalMembers: 2,
            autoRenew: true,
            wallet: vcb,
            managementURL: "https://claude.ai/settings/billing"
        )
        src.insert(claude)
        let tx = Transaction(amount: 3_500_000, note: "Tiền nhà", type: .expense, paymentMethod: .bankTransfer, category: home, wallet: vcb, linkedBillID: bill.id)
        src.insert(tx)
        let payment = BillPayment(bill: bill, transactionID: tx.id, paidDate: Date(), dueDateForCycle: bill.nextDueDate, actualAmount: 3_500_000)
        src.insert(payment)
        if !bill.payments.contains(where: { $0.id == payment.id }) {
            bill.payments.append(payment)
        }

        let transfer = Transaction(amount: 500_000, note: "Rút tiền", type: .transfer, wallet: vcb, destinationWallet: cash)
        src.insert(transfer)

        let goal = SavingsGoal(name: "Du lịch Nhật", targetAmount: 35_000_000, plannedPerPeriod: 2_000_000)
        src.insert(goal)
        let contribution = SavingsContribution(goal: goal, wallet: vcb, amount: 1_500_000, note: "Tháng 12")
        src.insert(contribution)
        if !goal.contributions.contains(where: { $0.id == contribution.id }) {
            goal.contributions.append(contribution)
        }

        try src.save()

        let jsonData = try BackupService.exportJSON(context: src)

        let destContainer = try makeInMemoryContainer()
        let dst = destContainer.mainContext
        DefaultCategories.seed(into: dst)
        try BackupService.importJSON(jsonData, into: dst)

        XCTAssertEqual(try dst.fetchCount(FetchDescriptor<Wallet>()), 2)
        XCTAssertEqual(try dst.fetchCount(FetchDescriptor<Vela.Category>()), DefaultCategories.seeds.count)
        XCTAssertEqual(try dst.fetchCount(FetchDescriptor<CategoryBudget>()), 1)
        XCTAssertEqual(try dst.fetchCount(FetchDescriptor<DebtRecord>()), 1)
        XCTAssertEqual(try dst.fetchCount(FetchDescriptor<Transaction>()), 2)
        XCTAssertEqual(try dst.fetchCount(FetchDescriptor<Bill>()), 2)
        XCTAssertEqual(try dst.fetchCount(FetchDescriptor<BillPayment>()), 1)
        XCTAssertEqual(try dst.fetchCount(FetchDescriptor<SavingsGoal>()), 1)
        XCTAssertEqual(try dst.fetchCount(FetchDescriptor<SavingsContribution>()), 1)

        let restoredBills = try dst.fetch(FetchDescriptor<Bill>())
        let restoredClaude = try XCTUnwrap(restoredBills.first(where: { $0.name == "Claude Pro" }))
        XCTAssertEqual(restoredClaude.kind, .subscription)
        XCTAssertEqual(restoredClaude.currency, .usd)
        XCTAssertEqual(restoredClaude.foreignAmount, 20)
        XCTAssertEqual(restoredClaude.sharedTotalMembers, 2)
        XCTAssertEqual(restoredClaude.subscriptionState, .trial)
        XCTAssertEqual(restoredClaude.wallet?.name, "Vietcombank")
        XCTAssertEqual(restoredClaude.managementURL, "https://claude.ai/settings/billing")

        let restoredSettings = try XCTUnwrap(dst.fetch(FetchDescriptor<BudgetSettings>()).first)
        XCTAssertEqual(restoredSettings.periodStartDay, 25)
        XCTAssertEqual(restoredSettings.appearance, .light)
        XCTAssertEqual(restoredSettings.usdToVndRate, 26_000)
        XCTAssertEqual(restoredSettings.foreignCardFeePercent, 2.5)
    }

    func testCorruptJSONAndUnsupportedVersionLeaveExistingDataUntouched() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        context.insert(Transaction(amount: 65_000, note: "Bún bò Huế", type: .expense))
        try context.save()

        XCTAssertThrowsError(try BackupService.importJSON(Data("not-json".utf8), into: context)) { error in
            XCTAssertEqual(error as? BackupError, .corruptedData)
        }
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Transaction>()), 1)

        let futurePayload = """
        {"schemaVersion":99,"exportedAt":"2026-12-23T00:00:00Z","categories":[],"transactions":[],"bills":[],"billPayments":[],"goals":[],"contributions":[],"settings":null}
        """
        XCTAssertThrowsError(try BackupService.importJSON(Data(futurePayload.utf8), into: context)) { error in
            XCTAssertEqual(error as? BackupError, .unsupportedSchemaVersion(99))
        }
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Transaction>()), 1)
    }

    func testV1BackupImportsCleanly() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let v1 = """
        {"schemaVersion":1,"exportedAt":"2026-12-23T00:00:00Z","categories":[],"transactions":[],"bills":[],"billPayments":[],"goals":[],"contributions":[],"settings":null}
        """
        try BackupService.importJSON(Data(v1.utf8), into: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Vela.Category>()), DefaultCategories.seeds.count)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Wallet>()), 2)

        let v2 = """
        {"schemaVersion":2,"exportedAt":"2026-12-23T00:00:00Z","categories":[],"transactions":[],"bills":[],"billPayments":[],"goals":[],"contributions":[],"settings":null}
        """
        try BackupService.importJSON(Data(v2.utf8), into: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Vela.Category>()), DefaultCategories.seeds.count)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Wallet>()), 2)
    }

    func testBackupExcludesAPIKey() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        _ = DefaultCategories.ensureSettings(in: context)
        try context.save()

        let jsonData = try BackupService.exportJSON(context: context)
        let jsonString = String(decoding: jsonData, as: UTF8.self)
        XCTAssertFalse(jsonString.lowercased().contains("apikey"))
        XCTAssertFalse(jsonString.lowercased().contains("secret"))
        XCTAssertFalse(jsonString.lowercased().contains("token"))
    }

    func testRestoreWithoutAppearanceDefaultsToSystemAndCompletedOnboarding() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let payload = """
        {"schemaVersion":3,"exportedAt":"2026-12-26T00:00:00Z","categories":[],"transactions":[],"bills":[],"billPayments":[],"goals":[],"contributions":[],"settings":{"id":"00000000-0000-0000-0000-000000000001","sourceModeRaw":"fixedBudget","monthlyBudgetAmount":10000000,"periodStartDay":1,"dueSoonWindowDays":7,"appLockEnabled":false}}
        """
        try BackupService.importJSON(Data(payload.utf8), into: context)
        let restoredSettings = try XCTUnwrap(context.fetch(FetchDescriptor<BudgetSettings>()).first)
        XCTAssertEqual(restoredSettings.appearance, .system)
        XCTAssertTrue(restoredSettings.hasCompletedOnboarding)
    }
}
