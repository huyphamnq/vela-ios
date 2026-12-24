import SwiftData
import SwiftUI

struct DebtFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    var editingDebt: DebtRecord?

    @State private var personName: String = ""
    @State private var amountText: String = ""
    @State private var kind: DebtKind = .lent
    @State private var hasDueDate: Bool = false
    @State private var dueDate: Date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var note: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Thông tin khoản nợ") {
                    Picker("Loại", selection: $kind) {
                        ForEach(DebtKind.allCases, id: \.self) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    TextField("Tên người (ví dụ: Minh Anh)", text: $personName)
                    TextField("Số tiền (ví dụ: 500k)", text: $amountText)
                    TextField("Ghi chú", text: $note)
                }

                Section("Hạn trả") {
                    Toggle("Đặt ngày hẹn trả", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker("Ngày hẹn", selection: $dueDate, displayedComponents: .date)
                    }
                }

                if let editingDebt {
                    Section {
                        Button(role: .destructive) {
                            modelContext.delete(editingDebt)
                            try? modelContext.save()
                            dismiss()
                        } label: {
                            Text("Xóa khoản nợ")
                        }
                    }
                }
            }
            .navigationTitle(editingDebt == nil ? "Thêm khoản nợ" : "Sửa khoản nợ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") { save() }
                        .disabled(personName.trimmingCharacters(in: .whitespaces).isEmpty || (VNDFormatter.parseAmount(amountText) ?? 0) <= 0)
                }
            }
            .onAppear(perform: hydrate)
        }
    }

    private func hydrate() {
        guard let debt = editingDebt else { return }
        personName = debt.personName
        amountText = "\(debt.amount)"
        kind = debt.kind
        note = debt.note
        if let dd = debt.dueDate {
            hasDueDate = true
            dueDate = dd
        }
    }

    private func save() {
        guard let amount = VNDFormatter.parseAmount(amountText), amount > 0 else { return }
        let cleanName = personName.trimmingCharacters(in: .whitespacesAndNewlines)

        if let editingDebt {
            editingDebt.personName = cleanName
            editingDebt.amount = amount
            editingDebt.kind = kind
            editingDebt.note = note
            editingDebt.dueDate = hasDueDate ? dueDate : nil
        } else {
            modelContext.insert(DebtRecord(
                personName: cleanName,
                amount: amount,
                kind: kind,
                dueDate: hasDueDate ? dueDate : nil,
                note: note
            ))
        }
        try? modelContext.save()
        dismiss()
    }
}
