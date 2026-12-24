import SwiftData
import SwiftUI

struct PayBillSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allBills: [Bill]
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]
    @Query private var settingsList: [BudgetSettings]

    let bill: Bill

    @State private var amountText: String = ""
    @State private var selectedWalletID: UUID?
    @State private var paymentMethod: PaymentMethod = .bankTransfer
    @State private var paidDate: Date = Date()
    @State private var createSplitDebt: Bool = true

    private var settings: BudgetSettings {
        settingsList.first ?? BudgetSettings()
    }

    private var activeWallets: [Wallet] {
        wallets.filter { !$0.isArchived }
    }

    private var parsedAmount: Int64? {
        VNDFormatter.parseAmount(amountText)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(bill.name)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(bill.isVariableAmount ? "Nhập số tiền thực tế kỳ này" : "Xác nhận thanh toán")
                        .font(.system(size: 13))
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer()
                GlassCircleButton(systemName: "xmark", accessibilityLabel: "Đóng", size: 38) {
                    dismiss()
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(bill.sharedTotalMembers > 1 ? "Tổng hóa đơn" : "Số tiền")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)
                TextField("650000", text: $amountText)
                    .font(.system(size: 24, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                    .padding(.horizontal, 16)
                    .frame(height: 54)
                    .background(RoundedRectangle(cornerRadius: VelaRadius.inset, style: .continuous).fill(VelaColor.secondarySurface))
            }

            if bill.sharedTotalMembers > 1, let total = parsedAmount, total > 0 {
                let userShare = total / Int64(bill.sharedTotalMembers)
                let otherShare = max(0, total - userShare)
                VelaCard(radius: 14, padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("Tự tạo khoản thu lại bên Sổ nợ", isOn: $createSplitDebt)
                            .font(.system(size: 14, weight: .medium))
                            .tint(VelaColor.accent)
                        Text(
                            createSplitDebt
                                ? "Ví trừ \(VNDFormatter.format(total)) · Tạo sổ nợ thu lại \(VNDFormatter.format(otherShare)) (\(bill.sharedTotalMembers - 1) người)"
                                : "Chỉ ghi phần của bạn: \(VNDFormatter.format(userShare))"
                        )
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                    }
                }
            }

            if !activeWallets.isEmpty {
                Picker("Thanh toán từ ví", selection: $selectedWalletID) {
                    ForEach(activeWallets) { w in
                        Text(w.name).tag(Optional(w.id))
                    }
                }
                .pickerStyle(.menu)
                .tint(VelaColor.accent)
            }

            Picker("Phương thức", selection: $paymentMethod) {
                ForEach(PaymentMethod.allCases, id: \.self) { method in
                    Text(method.displayName).tag(method)
                }
            }
            .pickerStyle(.segmented)

            DatePicker("Ngày đóng", selection: $paidDate, displayedComponents: .date)
                .font(.system(size: 15))
                .foregroundStyle(VelaColor.textPrimary)

            Spacer()

            Button {
                confirmPayment()
            } label: {
                Text("Xác nhận đã đóng")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(VelaColor.onAccent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Capsule().fill(VelaColor.accent))
            }
            .buttonStyle(.plain)
            .disabled((parsedAmount ?? 0) <= 0)
        }
        .padding(VelaSpacing.screenMargin)
        .background(VelaColor.canvas.ignoresSafeArea())
        .onAppear {
            let resolved = bill.resolvedTotalAmountVND(
                usdRate: settings.usdToVndRate,
                fxFeePercent: settings.foreignCardFeePercent
            )
            amountText = "\(resolved)"
            selectedWalletID = bill.wallet?.id ?? activeWallets.first(where: { $0.isDefault })?.id ?? activeWallets.first?.id
        }
    }

    private func confirmPayment() {
        guard let totalAmount = parsedAmount, totalAmount > 0 else { return }
        let wallet = activeWallets.first(where: { $0.id == selectedWalletID })
        let isShared = bill.sharedTotalMembers > 1
        let userShare = isShared ? totalAmount / Int64(bill.sharedTotalMembers) : totalAmount
        let otherShare = isShared ? max(0, totalAmount - userShare) : 0
        let txAmount = (isShared && !createSplitDebt) ? userShare : totalAmount

        let tx = Transaction(
            amount: txAmount,
            note: bill.name,
            date: paidDate,
            type: .expense,
            paymentMethod: paymentMethod,
            category: bill.category,
            wallet: wallet,
            linkedBillID: bill.id
        )
        modelContext.insert(tx)

        if isShared && createSplitDebt && otherShare > 0 {
            let dueDate = Calendar.current.date(byAdding: .day, value: 7, to: paidDate)
            let debt = DebtRecord(
                personName: "Nhóm \(bill.name) (\(bill.sharedTotalMembers - 1) người)",
                amount: otherShare,
                kind: .lent,
                dueDate: dueDate,
                note: "Chia gói \(bill.name)"
            )
            modelContext.insert(debt)
        }

        BillRollover.applyPayment(
            to: bill,
            actualAmount: txAmount,
            paidDate: paidDate,
            linkedTransactionID: tx.id
        )

        try? modelContext.save()
        NotificationService.rescheduleBillReminders(for: allBills)
        dismiss()
    }
}
