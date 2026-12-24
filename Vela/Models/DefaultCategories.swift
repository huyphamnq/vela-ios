import Foundation
import SwiftData

struct CategorySeed: Sendable {
    let name: String
    let sfSymbol: String
    let kind: TransactionType
    let sortOrder: Int
}

@MainActor
enum DefaultCategories {
    static let seeds: [CategorySeed] = [
        // Expense (8 monochrome SF Symbols matching spec §5.4.D)
        CategorySeed(name: "Ăn uống", sfSymbol: "fork.knife", kind: .expense, sortOrder: 0),
        CategorySeed(name: "Di chuyển", sfSymbol: "car.fill", kind: .expense, sortOrder: 1),
        CategorySeed(name: "Mua sắm", sfSymbol: "bag", kind: .expense, sortOrder: 2),
        CategorySeed(name: "Hóa đơn & Nhà cửa", sfSymbol: "house", kind: .expense, sortOrder: 3),
        CategorySeed(name: "Giải trí", sfSymbol: "play.square", kind: .expense, sortOrder: 4),
        CategorySeed(name: "Sức khỏe", sfSymbol: "heart", kind: .expense, sortOrder: 5),
        CategorySeed(name: "Giáo dục", sfSymbol: "book", kind: .expense, sortOrder: 6),
        CategorySeed(name: "Khác", sfSymbol: "circle.grid.2x2", kind: .expense, sortOrder: 7),
        // Income (3 monochrome SF Symbols)
        CategorySeed(name: "Lương", sfSymbol: "banknote", kind: .income, sortOrder: 100),
        CategorySeed(name: "Thưởng", sfSymbol: "gift", kind: .income, sortOrder: 101),
        CategorySeed(name: "Hoàn tiền", sfSymbol: "arrow.down.left.circle", kind: .income, sortOrder: 102)
    ]

    static func seed(into context: ModelContext) {
        let descriptor = FetchDescriptor<Category>(predicate: #Predicate { $0.isDefault })
        let existingCount = (try? context.fetchCount(descriptor)) ?? 0
        guard existingCount == 0 else { return }

        for item in seeds {
            let category = Category(
                name: item.name,
                sfSymbol: item.sfSymbol,
                kind: item.kind,
                isHidden: false,
                isDefault: true,
                sortOrder: item.sortOrder
            )
            context.insert(category)
        }
    }

    static func seedDefaultWallets(into context: ModelContext) {
        let existingCount = (try? context.fetchCount(FetchDescriptor<Wallet>())) ?? 0
        guard existingCount == 0 else { return }

        let bank = Wallet(
            name: "Ngân hàng",
            sfSymbol: "building.columns",
            kind: .bank,
            initialBalance: 0,
            isDefault: true,
            sortOrder: 0
        )
        let cash = Wallet(
            name: "Tiền mặt",
            sfSymbol: "banknote",
            kind: .cash,
            initialBalance: 0,
            isDefault: false,
            sortOrder: 1
        )
        context.insert(bank)
        context.insert(cash)
    }

    static func ensureSettings(in context: ModelContext) -> BudgetSettings {
        let descriptor = FetchDescriptor<BudgetSettings>()
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let settings = BudgetSettings()
        context.insert(settings)
        return settings
    }
}
