import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct QuickCaptureSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]
    @Query(sort: \Bill.nextDueDate) private var bills: [Bill]
    @Query(sort: \Transaction.date, order: .reverse) private var recentTransactions: [Transaction]
    @Query private var settingsList: [BudgetSettings]

    var initialType: TransactionType = .expense

    @State private var viewModel = QuickCaptureViewModel()
    @State private var isShowingNLBar = false
    @State private var isShowingSplitPanel = false
    @State private var selectedReceiptPhoto: PhotosPickerItem? = nil

    private var settings: BudgetSettings {
        settingsList.first ?? BudgetSettings()
    }

    private var activeWallets: [Wallet] {
        wallets.filter { !$0.isArchived }
    }

    private var availableCategories: [Category] {
        categories.filter { !$0.isHidden && $0.kind == viewModel.mode }
    }

    private var selectedWallet: Wallet? {
        activeWallets.first(where: { $0.id == viewModel.selectedWalletID })
    }

    private var destWallet: Wallet? {
        activeWallets.first(where: { $0.id == viewModel.destinationWalletID })
    }

    var body: some View {
        VStack(spacing: 12) {
            // Top bar + mode switcher
            HStack(spacing: 8) {
                VelaSegmentedPill(
                    items: TransactionType.allCases,
                    selection: $viewModel.mode,
                    title: \.displayName,
                    height: 34,
                    padding: 3
                )
                .onChange(of: viewModel.mode) { _, newType in
                    if newType != .transfer, let first = categories.first(where: { !$0.isHidden && $0.kind == newType }) {
                        viewModel.selectedCategoryID = first.id
                    }
                }

                PhotosPicker(selection: $selectedReceiptPhoto, matching: .images) {
                    Image(systemName: "doc.viewfinder")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(VelaColor.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(colorScheme == .dark ? VelaColor.secondarySurface : VelaColor.card))
                        .overlay(Circle().strokeBorder(colorScheme == .dark ? VelaColor.hairline : Color.clear, lineWidth: 0.5))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Circle())
                }
                .accessibilityLabel(L10n.t("Quét ảnh hóa đơn", en: "Scan receipt image"))

                GlassCircleButton(systemName: "text.cursor", accessibilityLabel: L10n.t("Gõ nhanh", en: "Quick text input"), size: 40) {
                    UISelectionFeedbackGenerator().selectionChanged()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        isShowingNLBar.toggle()
                    }
                }
                .tint(isShowingNLBar ? VelaColor.accent : VelaColor.textPrimary)

                GlassCircleButton(systemName: "xmark", accessibilityLabel: L10n.t("Đóng", en: "Close"), size: 40) {
                    dismiss()
                }
            }
            .padding(.top, 8)

            if isShowingNLBar {
                HStack(spacing: 8) {
                    TextField(L10n.t("Ví dụ: cà phê sáng 45k", en: "e.g. morning coffee 45k"), text: $viewModel.naturalInputText)
                        .font(.system(size: 14))
                        .foregroundStyle(VelaColor.textPrimary)
                        .submitLabel(.go)
                        .onSubmit {
                            Task {
                                await viewModel.applyNaturalLanguage(
                                    categories: categories,
                                    bills: bills,
                                    settings: settings
                                )
                            }
                        }
                    Button {
                        Task {
                            await viewModel.applyNaturalLanguage(
                                categories: categories,
                                bills: bills,
                                settings: settings
                            )
                        }
                    } label: {
                        if viewModel.isParsing {
                            ProgressView().controlSize(.small)
                        } else {
                            Text(L10n.t("Phân tích", en: "Parse"))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(VelaColor.accent)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .frame(height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(VelaColor.secondarySurface)
                )
            }

            // Big live amount display
            VStack(spacing: 4) {
                if viewModel.hasOperator {
                    Text(viewModel.expression)
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }
                VNDAmountText(
                    amount: viewModel.computedAmount,
                    fontSize: 40,
                    weight: .semibold,
                    color: amountColor,
                    showPlus: viewModel.mode == .income
                )
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)

            // 1-Tap category grid OR Transfer wallet selector
            if viewModel.mode == .transfer {
                transferWalletPicker
            } else {
                categoryGrid
                if !recentNoteSuggestions.isEmpty {
                    recentNotesRow
                }
            }

            if viewModel.isParsing && !isShowingNLBar {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(L10n.t("Đang đọc hóa đơn...", en: "Reading receipt..."))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }

            // Conditional bill match pill
            if let match = viewModel.matchedBill, viewModel.mode == .expense {
                Button {
                    viewModel.linkMatchedBill.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: viewModel.linkMatchedBill ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 13))
                        Text(L10n.t("Khớp hóa đơn: \(match.billName)", en: "Matches bill: \(match.billName)"))
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(viewModel.linkMatchedBill ? VelaColor.accent : VelaColor.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(viewModel.linkMatchedBill ? VelaColor.accent.opacity(0.14) : VelaColor.secondarySurface))
                }
                .buttonStyle(.plain)
            }

            // Clean 2-row metadata bar: Controls on row 1, full-width note input on row 2
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    if viewModel.mode != .transfer {
                        Menu {
                            ForEach(activeWallets) { wallet in
                                Button {
                                    viewModel.selectedWalletID = wallet.id
                                    viewModel.syncPaymentMethod(for: wallet)
                                } label: {
                                    Label(L10n.walletDisplayName(wallet.name), systemImage: wallet.sfSymbol)
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: selectedWallet?.sfSymbol ?? "wallet.pass")
                                    .font(.system(size: 13))
                                Text(selectedWallet.map { L10n.walletDisplayName($0.name) } ?? L10n.t("Ví", en: "Wallet"))
                                    .font(.system(size: 13, weight: .medium))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(VelaColor.textPrimary)
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(RoundedRectangle(cornerRadius: VelaRadius.control, style: .continuous).fill(VelaColor.card))
                        }
                    }

                    DatePicker("", selection: $viewModel.date, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .frame(height: 36)

                    Spacer(minLength: 4)

                    if viewModel.mode == .expense {
                        Button {
                            UISelectionFeedbackGenerator().selectionChanged()
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                isShowingSplitPanel.toggle()
                            }
                        } label: {
                            Text(viewModel.splitMembersCount > 1 ? "÷\(viewModel.splitMembersCount)" : L10n.t("Chia", en: "Split"))
                                .font(.system(size: 13, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle((isShowingSplitPanel || viewModel.splitMembersCount > 1) ? VelaColor.accent : VelaColor.textPrimary)
                                .padding(.horizontal, 12)
                                .frame(height: 36)
                                .background(
                                    RoundedRectangle(cornerRadius: VelaRadius.control, style: .continuous)
                                        .fill((isShowingSplitPanel || viewModel.splitMembersCount > 1) ? VelaColor.accent.opacity(0.14) : VelaColor.card)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                TextField(L10n.t("Ghi chú...", en: "Note..."), text: $viewModel.noteText)
                    .font(.system(size: 14))
                    .foregroundStyle(VelaColor.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: VelaRadius.control, style: .continuous)
                            .fill(VelaColor.card)
                    )
            }

            if isShowingSplitPanel && viewModel.mode == .expense {
                VelaCard(radius: 14, padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Stepper(
                            L10n.t("Chia nhóm: \(viewModel.splitMembersCount) người", en: "Split: \(viewModel.splitMembersCount) people"),
                            value: $viewModel.splitMembersCount,
                            in: 1...12
                        )
                        .font(.system(size: 13, weight: .medium))

                        if viewModel.splitMembersCount > 1 {
                            Toggle(L10n.t("Tạo khoản thu lại bên Sổ nợ", en: "Create receivable in Debts"), isOn: $viewModel.splitCreateDebt)
                                .font(.system(size: 13))
                                .tint(VelaColor.accent)

                            if viewModel.computedAmount > 0 {
                                Text(L10n.t(
                                    "Phần bạn: \(VNDFormatter.format(viewModel.splitUserShare)) · Thu lại: \(VNDFormatter.format(viewModel.splitOtherShare))",
                                    en: "Your share: \(VNDFormatter.format(viewModel.splitUserShare)) · To collect: \(VNDFormatter.format(viewModel.splitOtherShare))"
                                ))
                                    .font(.system(size: 12))
                                    .monospacedDigit()
                                    .foregroundStyle(VelaColor.textSecondary)
                            }
                        }
                    }
                }
            }

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(VelaColor.overdue)
            }

            // Integrated custom calculator keypad
            calculatorKeypad

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                if viewModel.save(context: modelContext, categories: categories, wallets: activeWallets, bills: bills, settings: settings) {
                    dismiss()
                }
            } label: {
                Text(viewModel.hasOperator ? L10n.t("Tính & Lưu", en: "Calculate & Save") : L10n.t("Lưu", en: "Save"))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(VelaColor.primaryButtonText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VelaColor.primaryButtonFill))
                    .opacity(viewModel.canSave ? 1.0 : 0.40)
            }
            .buttonStyle(VelaPressScaleStyle(scale: 0.97))
            .disabled(!viewModel.canSave)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(VelaColor.canvas.ignoresSafeArea())
        .onAppear {
            viewModel.mode = initialType
            if let defWallet = activeWallets.first(where: { $0.isDefault }) ?? activeWallets.first {
                viewModel.selectedWalletID = defWallet.id
                viewModel.syncPaymentMethod(for: defWallet)
            }
            if let second = activeWallets.dropFirst().first {
                viewModel.destinationWalletID = second.id
            }
            if initialType != .transfer, let firstCat = categories.first(where: { !$0.isHidden && $0.kind == initialType }) {
                viewModel.selectedCategoryID = firstCat.id
            }
        }
        .onChange(of: selectedReceiptPhoto) { _, newItem in
            guard let newItem else { return }
            Task {
                defer { selectedReceiptPhoto = nil }
                do {
                    if let data = try await newItem.loadTransferable(type: Data.self) {
                        await viewModel.applyReceiptImageData(
                            data,
                            categories: categories,
                            bills: bills,
                            settings: settings
                        )
                    } else {
                        viewModel.errorMessage = ReceiptOCRError.invalidImage.localizedDescription
                    }
                } catch {
                    viewModel.errorMessage = error.localizedDescription
                }
            }
        }
    }

    private var amountColor: Color {
        switch viewModel.mode {
        case .income: return VelaColor.positive
        case .expense: return VelaColor.textPrimary
        case .transfer: return VelaColor.accent
        }
    }

    private var recentNoteSuggestions: [(note: String, categoryID: UUID?)] {
        var seen: Set<String> = []
        var items: [(String, UUID?)] = []
        for tx in recentTransactions where tx.type == viewModel.mode {
            let trimmed = tx.note.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !seen.contains(trimmed.lowercased()) else { continue }
            seen.insert(trimmed.lowercased())
            items.append((trimmed, tx.category?.id))
            if items.count >= 5 { break }
        }
        return items
    }

    private var recentNotesRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(recentNoteSuggestions, id: \.note) { suggestion in
                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        viewModel.noteText = suggestion.note
                        if let catID = suggestion.categoryID {
                            viewModel.selectedCategoryID = catID
                        }
                    } label: {
                        Text(suggestion.note)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(VelaColor.textSecondary)
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(Capsule().fill(VelaColor.secondarySurface))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var categoryGrid: some View {
        ScrollView(showsIndicators: false) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 10) {
                ForEach(availableCategories) { category in
                    let isSelected = viewModel.selectedCategoryID == category.id
                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        viewModel.selectedCategoryID = category.id
                    } label: {
                        VStack(spacing: 5) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(isSelected ? VelaColor.accent.opacity(0.14) : VelaColor.card)
                                    .frame(width: 44, height: 44)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(isSelected ? VelaColor.accent : Color.clear, lineWidth: 1.5)
                                    )
                                Image(systemName: category.sfSymbol)
                                    .font(.system(size: 17))
                                    .foregroundStyle(isSelected ? VelaColor.accent : VelaColor.textPrimary)
                            }
                            Text(shortCatName(category.name))
                                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? VelaColor.textPrimary : VelaColor.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
        .frame(maxHeight: (isShowingNLBar || isShowingSplitPanel) ? 98 : 146)
    }

    private var transferWalletPicker: some View {
        VelaCard(radius: 16, padding: 14) {
            HStack(spacing: 10) {
                Menu {
                    ForEach(activeWallets) { w in
                        Button(L10n.walletDisplayName(w.name)) { viewModel.selectedWalletID = w.id }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t("Từ ví", en: "From wallet"))
                            .font(.system(size: 11))
                            .foregroundStyle(VelaColor.textSecondary)
                        HStack(spacing: 6) {
                            Image(systemName: selectedWallet?.sfSymbol ?? "wallet.pass")
                                .font(.system(size: 14))
                            Text(selectedWallet.map { L10n.walletDisplayName($0.name) } ?? L10n.t("Chọn ví", en: "Select wallet"))
                                .font(.system(size: 14, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(VelaColor.textPrimary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.secondarySurface))
                }

                Image(systemName: "arrow.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(VelaColor.accent)

                Menu {
                    ForEach(activeWallets) { w in
                        Button(L10n.walletDisplayName(w.name)) { viewModel.destinationWalletID = w.id }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t("Đến ví", en: "To wallet"))
                            .font(.system(size: 11))
                            .foregroundStyle(VelaColor.textSecondary)
                        HStack(spacing: 6) {
                            Image(systemName: destWallet?.sfSymbol ?? "wallet.pass")
                                .font(.system(size: 14))
                            Text(destWallet.map { L10n.walletDisplayName($0.name) } ?? L10n.t("Chọn ví", en: "Select wallet"))
                                .font(.system(size: 14, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(VelaColor.textPrimary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.secondarySurface))
                }
            }
        }
    }

    private var calculatorKeypad: some View {
        let rows: [[String]] = [
            ["7", "8", "9", "÷"],
            ["4", "5", "6", "×"],
            ["1", "2", "3", "-"],
            ["000", "0", "⌫", "+"]
        ]
        return VStack(spacing: 8) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { key in
                        let isOp = "+-×÷".contains(key)
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            viewModel.appendKey(key)
                        } label: {
                            Group {
                                if key == "⌫" {
                                    Image(systemName: "delete.left")
                                        .font(.system(size: 18, weight: .medium))
                                } else {
                                    Text(key)
                                        .font(.system(size: isOp ? 22 : (key == "000" ? 16 : 21), weight: isOp ? .medium : .semibold))
                                        .monospacedDigit()
                                }
                            }
                            .foregroundStyle(isOp ? VelaColor.accent : VelaColor.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(isOp ? VelaColor.accent.opacity(0.12) : VelaColor.card)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(colorScheme == .dark && !isOp ? VelaColor.hairline : Color.clear, lineWidth: 0.5)
                            )
                        }
                        .buttonStyle(VelaPressScaleStyle(scale: 0.94))
                        .simultaneousGesture(
                            LongPressGesture(minimumDuration: 0.45)
                                .onEnded { _ in
                                    if key == "⌫" {
                                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                        viewModel.clearExpression()
                                    }
                                }
                        )
                    }
                }
            }
        }
    }

    private func shortCatName(_ name: String) -> String {
        let localized = L10n.categoryName(name)
        if name == "Hóa đơn & Nhà cửa" { return L10n.t("Hóa đơn", en: "Bills") }
        if L10n.isEnglish && name == "Ăn uống" { return "Food" }
        return localized
    }
}
