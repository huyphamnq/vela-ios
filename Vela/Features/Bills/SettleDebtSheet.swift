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
                    Text(isLent ? "Xác nhận thu nợ" : "Xác nhận trả nợ")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(debt.personName)
                        .font(.system(size: 14))
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer()
                GlassCircleButton(systemName: "xmark", accessibilityLabel: "Đóng", size: 38) {
                    dismiss()
                }
            }

            VelaCard(padding: 18) {
                HStack {
                    Text(isLent ? "Số tiền thu lại" : "Số tiền cần trả")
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
                        Toggle("Cập nhật số dư ví", isOn: $syncWallet)
                            .font(.system(size: 15, weight: .medium))
                            .tint(VelaColor.accent)

                        if syncWallet {
                            Divider().overlay(VelaColor.hairline)
                            Picker(isLent ? "Ví nhận tiền" : "Ví thanh toán", selection: $selectedWalletID) {
                                ForEach(activeWallets) { wallet in
                                    Text(wallet.name).tag(Optional(wallet.id))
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
                Text(isLent ? "Xác nhận đã thu" : "Xác nhận đã trả")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(VelaColor.onAccent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Capsule().fill(VelaColor.accent))
            }
            .buttonStyle(.plain)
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
