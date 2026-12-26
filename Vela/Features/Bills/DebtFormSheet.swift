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
                Section(L10n.t("Thông tin khoản nợ", en: "Debt details")) {
                    Picker(L10n.t("Loại", en: "Type"), selection: $kind) {
                        ForEach(DebtKind.allCases, id: \.self) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    TextField(L10n.t("Tên người (ví dụ: Minh Anh)", en: "Person (e.g. Alex)"), text: $personName)
                    TextField(L10n.t("Số tiền (ví dụ: 500k)", en: "Amount (e.g. 500k)"), text: $amountText)
                    TextField(L10n.t("Ghi chú", en: "Note"), text: $note)
                }

                Section(L10n.t("Hạn trả", en: "Due date")) {
                    Toggle(L10n.t("Đặt ngày hẹn trả", en: "Set due date"), isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker(L10n.t("Ngày hẹn", en: "Due date"), selection: $dueDate, displayedComponents: .date)
                    }
                }

                if let editingDebt {
                    Section {
                        Button(role: .destructive) {
                            modelContext.delete(editingDebt)
                            try? modelContext.save()
                            dismiss()
                        } label: {
                            Text(L10n.t("Xóa khoản nợ", en: "Delete debt"))
                        }
                    }
                }
            }
            .navigationTitle(editingDebt == nil ? L10n.t("Thêm khoản nợ", en: "Add debt") : L10n.t("Sửa khoản nợ", en: "Edit debt"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("Hủy", en: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("Lưu", en: "Save")) { save() }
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
