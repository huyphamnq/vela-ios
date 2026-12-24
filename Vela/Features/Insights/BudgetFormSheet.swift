import SwiftData
import SwiftUI

struct BudgetFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    var editingBudget: CategoryBudget?

    @State private var selectedCategoryID: UUID?
    @State private var limitText: String = ""

    private var expenseCategories: [Category] {
        categories.filter { !$0.isHidden && $0.kind == .expense }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Hạn mức danh mục") {
                    Picker("Danh mục", selection: $selectedCategoryID) {
                        ForEach(expenseCategories) { category in
                            Label(category.name, systemImage: category.sfSymbol)
                                .tag(Optional(category.id))
                        }
                    }

                    TextField("Hạn mức tháng (ví dụ: 3tr)", text: $limitText)
                }

                if let editingBudget {
                    Section {
                        Button(role: .destructive) {
                            modelContext.delete(editingBudget)
                            try? modelContext.save()
                            dismiss()
                        } label: {
                            Text("Xóa ngân sách")
                        }
                    }
                }
            }
            .navigationTitle(editingBudget == nil ? "Thêm ngân sách" : "Sửa ngân sách")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") { save() }
                        .disabled(selectedCategoryID == nil || (VNDFormatter.parseAmount(limitText) ?? 0) <= 0)
                }
            }
            .onAppear {
                if let budget = editingBudget {
                    selectedCategoryID = budget.category?.id
                    limitText = "\(budget.monthlyLimit)"
                } else {
                    selectedCategoryID = expenseCategories.first?.id
                }
            }
        }
    }

    private func save() {
        guard let limit = VNDFormatter.parseAmount(limitText), limit > 0 else { return }
        let category = categories.first(where: { $0.id == selectedCategoryID })
        if let editingBudget {
            editingBudget.category = category
            editingBudget.monthlyLimit = limit
        } else {
            modelContext.insert(CategoryBudget(category: category, monthlyLimit: limit))
        }
        try? modelContext.save()
        dismiss()
    }
}
