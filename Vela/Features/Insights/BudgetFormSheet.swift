import SwiftData
import SwiftUI

struct BudgetFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query private var existingBudgets: [CategoryBudget]

    var editingBudget: CategoryBudget?

    @State private var selectedCategoryID: UUID?
    @State private var limitText: String = ""

    private var expenseCategories: [Category] {
        categories.filter { !$0.isHidden && $0.kind == .expense }
    }

    private var usedCategoryIDs: Set<UUID> {
        Set(
            existingBudgets
                .filter { $0.id != editingBudget?.id }
                .compactMap { $0.category?.id }
        )
    }

    private var availableCategories: [Category] {
        expenseCategories.filter { !usedCategoryIDs.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.t("Hạn mức danh mục", en: "Category budget")) {
                    if availableCategories.isEmpty {
                        Text(L10n.t("Tất cả danh mục chi tiêu đã có ngân sách.", en: "All expense categories already have budgets."))
                            .font(.system(size: 14))
                            .foregroundStyle(VelaColor.textSecondary)
                    } else {
                        Picker(L10n.t("Danh mục", en: "Category"), selection: $selectedCategoryID) {
                            ForEach(availableCategories) { category in
                                Label(L10n.categoryName(category.name), systemImage: category.sfSymbol)
                                    .tag(Optional(category.id))
                            }
                        }

                        TextField(L10n.t("Hạn mức tháng (ví dụ: 3tr)", en: "Monthly limit (e.g. 3tr)"), text: $limitText)
                    }
                }

                if let editingBudget {
                    Section {
                        Button(role: .destructive) {
                            modelContext.delete(editingBudget)
                            try? modelContext.save()
                            dismiss()
                        } label: {
                            Text(L10n.t("Xóa ngân sách", en: "Delete budget"))
                        }
                    }
                }
            }
            .navigationTitle(editingBudget == nil ? L10n.t("Thêm ngân sách", en: "Add budget") : L10n.t("Sửa ngân sách", en: "Edit budget"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("Hủy", en: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("Lưu", en: "Save")) { save() }
                        .disabled(availableCategories.isEmpty || selectedCategoryID == nil || (VNDFormatter.parseAmount(limitText) ?? 0) <= 0)
                }
            }
            .onAppear {
                if let budget = editingBudget {
                    selectedCategoryID = budget.category?.id
                    limitText = "\(budget.monthlyLimit)"
                } else {
                    selectedCategoryID = availableCategories.first?.id
                }
            }
        }
    }

    private func save() {
        guard let limit = VNDFormatter.parseAmount(limitText), limit > 0,
              let targetCategoryID = selectedCategoryID else { return }
        let category = categories.first(where: { $0.id == targetCategoryID })
        if let editingBudget {
            editingBudget.category = category
            editingBudget.monthlyLimit = limit
        } else if let duplicate = existingBudgets.first(where: { $0.category?.id == targetCategoryID }) {
            duplicate.monthlyLimit = limit
        } else {
            modelContext.insert(CategoryBudget(category: category, monthlyLimit: limit))
        }
        try? modelContext.save()
        dismiss()
    }
}
