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

    private var canSave: Bool {
        guard (VNDFormatter.parseAmount(amountText) ?? 0) > 0 else { return false }
        if type == .transfer {
            return selectedWalletID != nil && destWalletID != nil && selectedWalletID != destWalletID
        }
        return true
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.t("Chi tiết giao dịch", en: "Transaction details")) {
                    Picker(L10n.t("Loại", en: "Type"), selection: $type) {
                        ForEach(TransactionType.allCases, id: \.self) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: type) { _, newType in
                        if newType == .transfer {
                            if destWalletID == nil || destWalletID == selectedWalletID {
                                destWalletID = activeWallets.first(where: { $0.id != selectedWalletID })?.id
                            }
                        } else {
                            let validCats = categories.filter { !$0.isHidden && $0.kind == newType }
                            if !validCats.contains(where: { $0.id == selectedCategoryID }) {
                                selectedCategoryID = validCats.first?.id
                            }
                        }
                    }

                    TextField(L10n.t("Nội dung", en: "Note"), text: $note)
                    TextField(L10n.t("Số tiền (VND)", en: "Amount (VND)"), text: $amountText)

                    if type != .transfer {
                        Picker(L10n.t("Danh mục", en: "Category"), selection: $selectedCategoryID) {
                            ForEach(matchingCategories) { cat in
                                Text(L10n.categoryName(cat.name)).tag(Optional(cat.id))
                            }
                        }
                    }

                    Picker(type == .transfer ? L10n.t("Từ ví", en: "From wallet") : L10n.t("Ví", en: "Wallet"), selection: $selectedWalletID) {
                        ForEach(activeWallets) { w in
                            Text(L10n.walletDisplayName(w.name)).tag(Optional(w.id))
                        }
                    }

                    if type == .transfer {
                        Picker(L10n.t("Đến ví", en: "To wallet"), selection: $destWalletID) {
                            ForEach(activeWallets) { w in
                                Text(L10n.walletDisplayName(w.name)).tag(Optional(w.id))
                            }
                        }
                    } else {
                        Picker(L10n.t("Phương thức", en: "Method"), selection: $paymentMethod) {
                            ForEach(PaymentMethod.allCases, id: \.self) { method in
                                Text(method.displayName).tag(method)
                            }
                        }
                    }

                    DatePicker(L10n.t("Ngày", en: "Date"), selection: $date)
                }

                if transaction.linkedBillID != nil {
                    Section {
                        Label(L10n.t("Giao dịch này đã được khớp với hóa đơn.", en: "This transaction is linked to a bill."), systemImage: "checkmark.circle")
                            .font(.system(size: 13))
                            .foregroundStyle(VelaColor.positive)
                    }
                }

                Section {
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Text(L10n.t("Xóa giao dịch", en: "Delete transaction"))
                    }
                }
            }
            .navigationTitle(L10n.t("Sửa giao dịch", en: "Edit transaction"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("Đóng", en: "Close")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("Lưu", en: "Save")) { save() }
                        .disabled(!canSave)
                }
            }
            .confirmationDialog(L10n.t("Xóa giao dịch này?", en: "Delete this transaction?"), isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button(L10n.t("Xóa", en: "Delete"), role: .destructive) {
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
        guard canSave, let amount = VNDFormatter.parseAmount(amountText), amount > 0 else { return }
        let resolvedCategory = type == .transfer
            ? nil
            : (matchingCategories.first(where: { $0.id == selectedCategoryID }) ?? matchingCategories.first)
        let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackNote = type == .transfer ? L10n.t("Chuyển ví", en: "Transfer") : (resolvedCategory.map { L10n.categoryName($0.name) } ?? type.displayName)
        transaction.note = cleanNote.isEmpty ? fallbackNote : cleanNote
        transaction.amount = amount
        transaction.type = type
        transaction.paymentMethod = paymentMethod
        transaction.date = date
        transaction.category = resolvedCategory
        transaction.wallet = activeWallets.first(where: { $0.id == selectedWalletID })
        transaction.destinationWallet = type == .transfer ? activeWallets.first(where: { $0.id == destWalletID }) : nil
        if let billID = transaction.linkedBillID {
            let txID = transaction.id
            let descriptor = FetchDescriptor<BillPayment>(predicate: #Predicate { $0.transactionID == txID })
            if let payments = try? modelContext.fetch(descriptor) {
                for payment in payments where payment.bill?.id == billID {
                    payment.actualAmount = amount
                    payment.paidDate = date
                }
            }
        }
        try? modelContext.save()
        dismiss()
    }
}
