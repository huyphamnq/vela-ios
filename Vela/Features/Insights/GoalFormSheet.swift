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
                Section("Quỹ mục tiêu") {
                    TextField("Tên (ví dụ: Du lịch Nhật)", text: $name)
                    TextField("Số tiền đích (ví dụ: 35tr)", text: $targetText)
                    TextField("Trích mỗi kỳ (ví dụ: 2tr)", text: $plannedPerPeriodText)
                }

                Section("Biểu tượng") {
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

                Section("Hạn mục tiêu") {
                    Toggle("Đặt ngày đích", isOn: $hasTargetDate)
                    if hasTargetDate {
                        DatePicker("Ngày đích", selection: $targetDate, displayedComponents: .date)
                    }
                }

                if let editingGoal {
                    Section {
                        Button(role: .destructive) {
                            modelContext.delete(editingGoal)
                            try? modelContext.save()
                            dismiss()
                        } label: {
                            Text("Xóa mục tiêu")
                        }
                    }
                }
            }
            .navigationTitle(editingGoal == nil ? "Mục tiêu mới" : "Sửa mục tiêu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") { save() }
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
