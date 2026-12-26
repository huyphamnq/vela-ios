import SwiftData
import SwiftUI

struct GoalDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let goal: SavingsGoal

    @State private var isShowingEdit = false
    @State private var isShowingDeposit = false
    @State private var isShowingWithdraw = false

    private var sortedContributions: [SavingsContribution] {
        goal.contributions.sorted(by: { $0.date > $1.date })
    }

    var body: some View {
        let saved = goal.totalSaved
        let ratio = goal.targetAmount > 0 ? min(1.0, Double(saved) / Double(goal.targetAmount)) : 0
        let pct = Int((ratio * 100.0).rounded())

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: VelaSpacing.sectionGap) {
                    VelaCard(padding: 20) {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 12) {
                                MonochromeIconWell(systemName: goal.sfSymbol, size: 42, iconSize: 18)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(goal.name)
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(VelaColor.textPrimary)
                                    if let targetDate = goal.targetDate {
                                        Text(L10n.t("Hạn: \(VelaDateFormat.fullDay(targetDate))", en: "Target: \(VelaDateFormat.fullDay(targetDate))"))
                                            .font(.system(size: 13))
                                            .foregroundStyle(VelaColor.textSecondary)
                                    }
                                }
                                Spacer()
                                Text("\(pct)%")
                                    .font(.system(size: 16, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(VelaColor.accent)
                            }

                            VNDAmountText(amount: saved, fontSize: 32, weight: .semibold)

                            Text(L10n.t("Mục tiêu: \(VNDFormatter.format(goal.targetAmount))", en: "Goal: \(VNDFormatter.format(goal.targetAmount))"))
                                .font(.system(size: 13))
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textSecondary)

                            VelaProgressTrack(progress: ratio, tint: VelaColor.accent, height: 6)

                            if goal.plannedPerPeriod > 0 {
                                Text(L10n.t("Kế hoạch mỗi kỳ: \(VNDFormatter.format(goal.plannedPerPeriod))", en: "Planned per period: \(VNDFormatter.format(goal.plannedPerPeriod))"))
                                    .font(.system(size: 12))
                                    .monospacedDigit()
                                    .foregroundStyle(VelaColor.textSecondary)
                            }
                        }
                    }

                    HStack(spacing: 12) {
                        Button {
                            isShowingDeposit = true
                        } label: {
                            Text(L10n.t("Nạp thêm", en: "Deposit"))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(VelaColor.primaryButtonText)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.primaryButtonFill))
                        }
                        .buttonStyle(VelaPressScaleStyle(scale: 0.98))

                        Button {
                            isShowingWithdraw = true
                        } label: {
                            Text(L10n.t("Rút về ví", en: "Withdraw"))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(saved > 0 ? VelaColor.textPrimary : VelaColor.textTertiary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.secondarySurface))
                        }
                        .buttonStyle(VelaPressScaleStyle(scale: 0.98))
                        .disabled(saved <= 0)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        VelaSectionHeader(title: L10n.t("Lịch sử đóng góp", en: "Contribution History"))

                        if sortedContributions.isEmpty {
                            VelaCard(padding: 20) {
                                Text(L10n.t("Chưa có giao dịch nạp hoặc rút nào", en: "No deposits or withdrawals yet"))
                                    .font(.system(size: 14))
                                    .foregroundStyle(VelaColor.textSecondary)
                                    .frame(maxWidth: .infinity)
                            }
                        } else {
                            VelaGroupedCard {
                                ForEach(Array(sortedContributions.enumerated()), id: \.element.id) { index, item in
                                    let isDeposit = item.amount >= 0
                                    HStack(spacing: 12) {
                                        MonochromeIconWell(
                                            systemName: isDeposit ? "arrow.down.left" : "arrow.up.right",
                                            size: 36,
                                            iconSize: 15,
                                            tint: isDeposit ? VelaColor.positive : VelaColor.textPrimary
                                        )
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(
                                                item.note.isEmpty
                                                    ? (isDeposit ? L10n.t("Nạp vào quỹ", en: "Deposit") : L10n.t("Rút về ví", en: "Withdrawal"))
                                                    : item.note
                                            )
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundStyle(VelaColor.textPrimary)
                                            .lineLimit(1)

                                            let walletText = item.wallet.map { L10n.walletDisplayName($0.name) } ?? L10n.t("Không rõ ví", en: "No wallet")
                                            Text("\(walletText) · \(VelaDateFormat.fullDay(item.date))")
                                                .font(.system(size: 12))
                                                .monospacedDigit()
                                                .foregroundStyle(VelaColor.textSecondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 8)
                                        Text(VNDFormatter.format(item.amount, showPlus: isDeposit))
                                            .font(.system(size: 15, weight: .semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(isDeposit ? VelaColor.positive : VelaColor.textPrimary)
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                    .contentShape(Rectangle())
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            deleteContribution(item)
                                        } label: {
                                            Label(L10n.t("Xóa", en: "Delete"), systemImage: "trash")
                                        }
                                    }

                                    if index < sortedContributions.count - 1 {
                                        Divider().overlay(VelaColor.hairline).padding(.leading, 64)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, VelaSpacing.screenMargin)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .background(VelaColor.canvas.ignoresSafeArea())
            .navigationTitle(goal.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("Đóng", en: "Close")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("Sửa", en: "Edit")) { isShowingEdit = true }
                }
            }
            .sheet(isPresented: $isShowingEdit) {
                GoalFormSheet(editingGoal: goal)
                    .presentationDetents([.medium, .large])
                    .presentationCornerRadius(VelaRadius.sheetTop)
            }
            .sheet(isPresented: $isShowingDeposit) {
                GoalDepositSheet(goal: goal)
                    .presentationDetents([.medium, .large])
                    .presentationCornerRadius(VelaRadius.sheetTop)
            }
            .sheet(isPresented: $isShowingWithdraw) {
                GoalWithdrawSheet(goal: goal)
                    .presentationDetents([.medium, .large])
                    .presentationCornerRadius(VelaRadius.sheetTop)
            }
        }
    }

    private func deleteContribution(_ item: SavingsContribution) {
        goal.contributions.removeAll(where: { $0.id == item.id })
        modelContext.delete(item)
        try? modelContext.save()
    }
}

struct GoalWithdrawSheet: View {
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

    private var canWithdraw: Bool {
        guard let amount = parsedAmount else { return false }
        return amount > 0 && amount <= goal.totalSaved
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t("Rút từ \(goal.name)", en: "Withdraw from \(goal.name)"))
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(L10n.t("Khả dụng: \(VNDFormatter.format(goal.totalSaved))", en: "Available: \(VNDFormatter.format(goal.totalSaved))"))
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
                Text(L10n.t("Số tiền rút", en: "Amount to withdraw"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(VelaColor.textSecondary)
                TextField("500k", text: $amountText)
                    .font(.system(size: 26, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                    .padding(.horizontal, 16)
                    .frame(height: 54)
                    .background(RoundedRectangle(cornerRadius: VelaRadius.inset, style: .continuous).fill(VelaColor.secondarySurface))

                if let amount = parsedAmount, amount > goal.totalSaved {
                    Text(L10n.t("Số tiền vượt quá số dư hiện có trong quỹ.", en: "Amount exceeds the available goal balance."))
                        .font(.system(size: 12))
                        .foregroundStyle(VelaColor.overdue)
                }
            }

            if !activeWallets.isEmpty {
                Picker(L10n.t("Nhận về ví", en: "Return to wallet"), selection: $selectedWalletID) {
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
                withdraw()
            } label: {
                Text(L10n.t("Xác nhận rút", en: "Confirm Withdraw"))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(VelaColor.primaryButtonText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VelaColor.primaryButtonFill))
                    .opacity(canWithdraw ? 1.0 : 0.40)
            }
            .buttonStyle(VelaPressScaleStyle(scale: 0.98))
            .disabled(!canWithdraw)
        }
        .padding(VelaSpacing.screenMargin)
        .background(VelaColor.canvas.ignoresSafeArea())
        .onAppear {
            selectedWalletID = activeWallets.first(where: { $0.isDefault })?.id ?? activeWallets.first?.id
        }
    }

    private func withdraw() {
        guard canWithdraw, let amount = parsedAmount else { return }
        let wallet = activeWallets.first(where: { $0.id == selectedWalletID })
        let contribution = SavingsContribution(
            goal: goal,
            wallet: wallet,
            amount: -amount,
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
