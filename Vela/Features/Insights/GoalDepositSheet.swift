import SwiftData
import SwiftUI

struct GoalDepositSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]

    let goal: SavingsGoal

    @State private var amountText: String = ""
    @State private var selectedWalletID: UUID?
    @State private var note: String = ""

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
                    Text(goal.name)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(VelaColor.textPrimary)
                    Text("\(VNDFormatter.formatCompact(goal.totalSaved)) / \(VNDFormatter.formatCompact(goal.targetAmount))")
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer()
                GlassCircleButton(systemName: "xmark", accessibilityLabel: L10n.t("Đóng", en: "Close"), size: 38) {
                    dismiss()
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.t("Số tiền nạp", en: "Deposit amount"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)
                TextField("500k", text: $amountText)
                    .font(.system(size: 26, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                    .padding(.horizontal, 16)
                    .frame(height: 54)
                    .background(RoundedRectangle(cornerRadius: VelaRadius.inset, style: .continuous).fill(VelaColor.secondarySurface))
            }

            if !activeWallets.isEmpty {
                Picker(L10n.t("Trích từ ví", en: "From wallet"), selection: $selectedWalletID) {
                    ForEach(activeWallets) { wallet in
                        Text(L10n.walletDisplayName(wallet.name)).tag(Optional(wallet.id))
                    }
                }
                .pickerStyle(.menu)
                .tint(VelaColor.accent)
            }

            TextField(L10n.t("Ghi chú (không bắt buộc)", en: "Note (optional)"), text: $note)
                .font(.system(size: 15))
                .foregroundStyle(VelaColor.textPrimary)
                .padding(.horizontal, 16)
                .frame(height: 46)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VelaColor.secondarySurface))

            Spacer()

            Button {
                deposit()
            } label: {
                Text(L10n.t("Nạp vào quỹ", en: "Deposit"))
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
            selectedWalletID = activeWallets.first(where: { $0.isDefault })?.id ?? activeWallets.first?.id
        }
    }

    private func deposit() {
        guard let amount = parsedAmount, amount > 0 else { return }
        let wallet = activeWallets.first(where: { $0.id == selectedWalletID })
        let contribution = SavingsContribution(
            goal: goal,
            wallet: wallet,
            amount: amount,
            date: Date(),
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        modelContext.insert(contribution)
        if !goal.contributions.contains(where: { $0.id == contribution.id }) {
            goal.contributions.append(contribution)
        }
        try? modelContext.save()
        dismiss()
    }
}
