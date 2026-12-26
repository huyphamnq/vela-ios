import SwiftData
import SwiftUI

struct SettleDebtSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]

    let debt: DebtRecord

    @State private var syncWallet: Bool = true
    @State private var selectedWalletID: UUID?

    private var activeWallets: [Wallet] {
        wallets.filter { !$0.isArchived }
    }

    var body: some View {
        let isLent = debt.kind == .lent
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(isLent ? L10n.t("Xác nhận thu nợ", en: "Confirm collection") : L10n.t("Xác nhận trả nợ", en: "Confirm repayment"))
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(debt.personName)
                        .font(.system(size: 14))
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer()
                GlassCircleButton(systemName: "xmark", accessibilityLabel: L10n.t("Đóng", en: "Close"), size: 38) {
                    dismiss()
                }
            }

            VelaCard(padding: 18) {
                HStack {
                    Text(isLent ? L10n.t("Số tiền thu lại", en: "Amount to collect") : L10n.t("Số tiền cần trả", en: "Amount to pay"))
                        .font(.system(size: 13))
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer()
                    Text(VNDFormatter.format(debt.amount))
                        .font(.system(size: 22, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(isLent ? VelaColor.positive : VelaColor.overdue)
                }
            }

            if !activeWallets.isEmpty {
                VelaCard(radius: 16, padding: 14) {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(L10n.t("Cập nhật số dư ví", en: "Update wallet balance"), isOn: $syncWallet)
                            .font(.system(size: 15, weight: .medium))
                            .tint(VelaColor.accent)

                        if syncWallet {
                            Divider().overlay(VelaColor.hairline)
                            Picker(isLent ? L10n.t("Ví nhận tiền", en: "Receiving wallet") : L10n.t("Ví thanh toán", en: "Paying wallet"), selection: $selectedWalletID) {
                                ForEach(activeWallets) { wallet in
                                    Text(L10n.walletDisplayName(wallet.name)).tag(Optional(wallet.id))
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(VelaColor.accent)
                        }
                    }
                }
            }

            Spacer()

            Button {
                confirm()
            } label: {
                Text(isLent ? L10n.t("Xác nhận đã thu", en: "Mark collected") : L10n.t("Xác nhận đã trả", en: "Mark paid"))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(VelaColor.primaryButtonText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VelaColor.primaryButtonFill))
            }
            .buttonStyle(VelaPressScaleStyle(scale: 0.98))
        }
        .padding(VelaSpacing.screenMargin)
        .background(VelaColor.canvas.ignoresSafeArea())
        .onAppear {
            selectedWalletID = activeWallets.first(where: { $0.isDefault })?.id ?? activeWallets.first?.id
        }
    }

    private func confirm() {
        debt.isSettled = true
        debt.settledDate = Date()

        if syncWallet, let wallet = activeWallets.first(where: { $0.id == selectedWalletID }) {
            let isLent = debt.kind == .lent
            let method: PaymentMethod = {
                switch wallet.kind {
                case .cash: return .cash
                case .creditCard: return .card
                case .bank, .eWallet: return .bankTransfer
                }
            }()
            let tx = Transaction(
                amount: debt.amount,
                note: isLent ? "Thu nợ: \(debt.personName)" : "Trả nợ: \(debt.personName)",
                date: Date(),
                type: isLent ? .income : .expense,
                paymentMethod: method,
                wallet: wallet
            )
            modelContext.insert(tx)
            debt.settledTransactionID = tx.id
        }

        try? modelContext.save()
        dismiss()
    }
}
