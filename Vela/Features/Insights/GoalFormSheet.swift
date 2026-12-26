import SwiftData
import SwiftUI

struct GoalFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    var editingGoal: SavingsGoal?

    @State private var name: String = ""
    @State private var targetText: String = ""
    @State private var plannedPerPeriodText: String = ""
    @State private var sfSymbol: String = "safari"
    @State private var hasTargetDate: Bool = false
    @State private var targetDate: Date = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()

    private let symbolOptions = ["safari", "shield", "airplane", "laptopcomputer", "car.fill", "house", "heart", "gift"]

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.t("Quỹ mục tiêu", en: "Savings goal")) {
                    TextField(L10n.t("Tên (ví dụ: Du lịch Nhật)", en: "Name (e.g. Japan trip)"), text: $name)
                    TextField(L10n.t("Số tiền đích (ví dụ: 35tr)", en: "Target amount (e.g. 35tr)"), text: $targetText)
                    TextField(L10n.t("Trích mỗi kỳ (ví dụ: 2tr)", en: "Planned per period (e.g. 2tr)"), text: $plannedPerPeriodText)
                }

                Section(L10n.t("Biểu tượng", en: "Icon")) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(symbolOptions, id: \.self) { sym in
                            Button {
                                sfSymbol = sym
                            } label: {
                                Image(systemName: sym)
                                    .font(.system(size: 18))
                                    .foregroundStyle(sfSymbol == sym ? VelaColor.accent : VelaColor.textSecondary)
                                    .frame(width: 44, height: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(sfSymbol == sym ? VelaColor.accent.opacity(0.14) : VelaColor.secondarySurface)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(L10n.t("Hạn mục tiêu", en: "Target date")) {
                    Toggle(L10n.t("Đặt ngày đích", en: "Set target date"), isOn: $hasTargetDate)
                    if hasTargetDate {
                        DatePicker(L10n.t("Ngày đích", en: "Target date"), selection: $targetDate, displayedComponents: .date)
                    }
                }

                if let editingGoal {
                    Section {
                        Button(role: .destructive) {
                            modelContext.delete(editingGoal)
                            try? modelContext.save()
                            dismiss()
                        } label: {
                            Text(L10n.t("Xóa mục tiêu", en: "Delete goal"))
                        }
                    }
                }
            }
            .navigationTitle(editingGoal == nil ? L10n.t("Mục tiêu mới", en: "New goal") : L10n.t("Sửa mục tiêu", en: "Edit goal"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("Hủy", en: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("Lưu", en: "Save")) { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || (VNDFormatter.parseAmount(targetText) ?? 0) <= 0)
                }
            }
            .onAppear(perform: hydrate)
        }
    }

    private func hydrate() {
        guard let goal = editingGoal else { return }
        name = goal.name
        targetText = "\(goal.targetAmount)"
        plannedPerPeriodText = goal.plannedPerPeriod > 0 ? "\(goal.plannedPerPeriod)" : ""
        sfSymbol = goal.sfSymbol
        if let td = goal.targetDate {
            hasTargetDate = true
            targetDate = td
        }
    }

    private func save() {
        guard let target = VNDFormatter.parseAmount(targetText), target > 0 else { return }
        let planned = VNDFormatter.parseAmount(plannedPerPeriodText) ?? 0
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        if let editingGoal {
            editingGoal.name = cleanName
            editingGoal.targetAmount = target
            editingGoal.plannedPerPeriod = planned
            editingGoal.sfSymbol = sfSymbol
            editingGoal.targetDate = hasTargetDate ? targetDate : nil
        } else {
            let goal = SavingsGoal(
                name: cleanName,
                sfSymbol: sfSymbol,
                targetAmount: target,
                targetDate: hasTargetDate ? targetDate : nil,
                plannedPerPeriod: planned
            )
            modelContext.insert(goal)
        }

        try? modelContext.save()
        dismiss()
    }
}
