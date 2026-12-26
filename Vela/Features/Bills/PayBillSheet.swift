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
                    Text(bill.isVariableAmount ? L10n.t("Nhập số tiền thực tế kỳ này", en: "Enter actual amount for this period") : L10n.t("Xác nhận thanh toán", en: "Confirm payment"))
                        .font(.system(size: 13))
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer()
                GlassCircleButton(systemName: "xmark", accessibilityLabel: L10n.t("Đóng", en: "Close"), size: 38) {
                    dismiss()
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(bill.sharedTotalMembers > 1 ? L10n.t("Tổng hóa đơn", en: "Total bill") : L10n.t("Số tiền", en: "Amount"))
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
                        Toggle(L10n.t("Tự tạo khoản thu lại bên Sổ nợ", en: "Create receivable in Debts"), isOn: $createSplitDebt)
                            .font(.system(size: 14, weight: .medium))
                            .tint(VelaColor.accent)
                        Text(
                            createSplitDebt
                                ? L10n.t(
                                    "Ví trừ \(VNDFormatter.format(total)) · Tạo sổ nợ thu lại \(VNDFormatter.format(otherShare)) (\(bill.sharedTotalMembers - 1) người)",
                                    en: "Wallet deducts \(VNDFormatter.format(total)) · Receivable \(VNDFormatter.format(otherShare)) (\(bill.sharedTotalMembers - 1) people)"
                                )
                                : L10n.t("Chỉ ghi phần của bạn: \(VNDFormatter.format(userShare))", en: "Record your share only: \(VNDFormatter.format(userShare))")
                        )
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                    }
                }
            }

            if !activeWallets.isEmpty {
                Picker(L10n.t("Thanh toán từ ví", en: "Pay from wallet"), selection: $selectedWalletID) {
                    ForEach(activeWallets) { w in
                        Text(L10n.walletDisplayName(w.name)).tag(Optional(w.id))
                    }
                }
                .pickerStyle(.menu)
                .tint(VelaColor.accent)
            }

            Picker(L10n.t("Phương thức", en: "Method"), selection: $paymentMethod) {
                ForEach(PaymentMethod.allCases, id: \.self) { method in
                    Text(method.displayName).tag(method)
                }
            }
            .pickerStyle(.segmented)

            DatePicker(L10n.t("Ngày đóng", en: "Payment date"), selection: $paidDate, displayedComponents: .date)
                .font(.system(size: 15))
                .foregroundStyle(VelaColor.textPrimary)

            Spacer()

            Button {
                confirmPayment()
            } label: {
                Text(L10n.t("Xác nhận đã đóng", en: "Confirm payment"))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(VelaColor.primaryButtonText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VelaColor.primaryButtonFill))
                    .opacity((parsedAmount ?? 0) > 0 ? 1.0 : 0.40)
            }
            .buttonStyle(VelaPressScaleStyle(scale: 0.98))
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
        NotificationService.rescheduleBillReminders(for: allBills, settings: settings)
        dismiss()
    }
}
