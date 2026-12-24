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
                GlassCircleButton(systemName: "xmark", accessibilityLabel: "Đóng", size: 38) {
                    dismiss()
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Số tiền nạp")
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
                Picker("Trích từ ví", selection: $selectedWalletID) {
                    ForEach(activeWallets) { wallet in
                        Text(wallet.name).tag(Optional(wallet.id))
                    }
                }
                .pickerStyle(.menu)
                .tint(VelaColor.accent)
            }

            TextField("Ghi chú (không bắt buộc)", text: $note)
                .font(.system(size: 15))
                .foregroundStyle(VelaColor.textPrimary)
                .padding(.horizontal, 16)
                .frame(height: 46)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VelaColor.secondarySurface))

            Spacer()

            Button {
                deposit()
            } label: {
                Text("Nạp vào quỹ")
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
