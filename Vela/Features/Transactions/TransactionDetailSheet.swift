import SwiftData
import SwiftUI

struct TransactionDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]

    let transaction: Transaction

    @State private var note: String = ""
    @State private var amountText: String = ""
    @State private var type: TransactionType = .expense
    @State private var paymentMethod: PaymentMethod = .bankTransfer
    @State private var date: Date = Date()
    @State private var selectedCategoryID: UUID?
    @State private var selectedWalletID: UUID?
    @State private var destWalletID: UUID?
    @State private var showDeleteConfirm = false

    private var activeWallets: [Wallet] {
        wallets.filter { !$0.isArchived }
    }

    private var matchingCategories: [Category] {
        categories.filter { !$0.isHidden && $0.kind == type }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Chi tiết giao dịch") {
                    Picker("Loại", selection: $type) {
                        ForEach(TransactionType.allCases, id: \.self) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    TextField("Nội dung", text: $note)
                    TextField("Số tiền (VND)", text: $amountText)

                    if type != .transfer {
                        Picker("Danh mục", selection: $selectedCategoryID) {
                            ForEach(matchingCategories) { cat in
                                Text(cat.name).tag(Optional(cat.id))
                            }
                        }
                    }

                    Picker(type == .transfer ? "Từ ví" : "Ví", selection: $selectedWalletID) {
                        ForEach(activeWallets) { w in
                            Text(w.name).tag(Optional(w.id))
                        }
                    }

                    if type == .transfer {
                        Picker("Đến ví", selection: $destWalletID) {
                            ForEach(activeWallets) { w in
                                Text(w.name).tag(Optional(w.id))
                            }
                        }
                    } else {
                        Picker("Phương thức", selection: $paymentMethod) {
                            ForEach(PaymentMethod.allCases, id: \.self) { method in
                                Text(method.displayName).tag(method)
                            }
                        }
                    }

                    DatePicker("Ngày", selection: $date)
                }

                if transaction.linkedBillID != nil {
                    Section {
                        Label("Giao dịch này đã được khớp với hóa đơn.", systemImage: "checkmark.circle")
                            .font(.system(size: 13))
                            .foregroundStyle(VelaColor.positive)
                    }
                }

                Section {
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Text("Xóa giao dịch")
                    }
                }
            }
            .navigationTitle("Sửa giao dịch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") { save() }
                        .disabled((VNDFormatter.parseAmount(amountText) ?? 0) <= 0)
                }
            }
            .confirmationDialog("Xóa giao dịch này?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Xóa", role: .destructive) {
                    if let billID = transaction.linkedBillID {
                        let txID = transaction.id
                        let descriptor = FetchDescriptor<BillPayment>(predicate: #Predicate { $0.transactionID == txID })
                        if let payments = try? modelContext.fetch(descriptor) {
                            for payment in payments where payment.bill?.id == billID {
                                payment.transactionID = nil
                            }
                        }
                    }
                    modelContext.delete(transaction)
                    try? modelContext.save()
                    dismiss()
                }
            }
            .onAppear {
                note = transaction.note
                amountText = "\(transaction.amount)"
                type = transaction.type
                paymentMethod = transaction.paymentMethod
                date = transaction.date
                selectedCategoryID = transaction.category?.id
                selectedWalletID = transaction.wallet?.id
                destWalletID = transaction.destinationWallet?.id
            }
        }
    }

    private func save() {
        guard let amount = VNDFormatter.parseAmount(amountText), amount > 0 else { return }
        transaction.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        transaction.amount = amount
        transaction.type = type
        transaction.paymentMethod = paymentMethod
        transaction.date = date
        transaction.category = type == .transfer ? nil : categories.first(where: { $0.id == selectedCategoryID })
        transaction.wallet = activeWallets.first(where: { $0.id == selectedWalletID })
        transaction.destinationWallet = type == .transfer ? activeWallets.first(where: { $0.id == destWalletID }) : nil
        try? modelContext.save()
        dismiss()
    }
}
