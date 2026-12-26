import SwiftData
import SwiftUI

struct WalletFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allWallets: [Wallet]

    var editingWallet: Wallet?

    @State private var name: String = ""
    @State private var kind: WalletKind = .bank
    @State private var initialBalanceText: String = "0"
    @State private var isDefault: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.t("Thông tin ví", en: "Wallet details")) {
                    TextField(L10n.t("Tên ví (ví dụ: Techcombank)", en: "Wallet name (e.g. Checking)"), text: $name)
                    Picker(L10n.t("Loại ví", en: "Wallet type"), selection: $kind) {
                        ForEach(WalletKind.allCases, id: \.self) { item in
                            Label(item.displayName, systemImage: item.defaultSymbol).tag(item)
                        }
                    }
                    TextField(L10n.t("Số dư ban đầu (VD: 5tr hoặc -2tr)", en: "Starting balance (e.g. 5tr or -2tr)"), text: $initialBalanceText)
                    Toggle(L10n.t("Đặt làm ví mặc định", en: "Set as default wallet"), isOn: $isDefault)
                }

                if let editingWallet {
                    Section {
                        Button(role: .destructive) {
                            editingWallet.isArchived = true
                            try? modelContext.save()
                            dismiss()
                        } label: {
                            Text(L10n.t("Lưu trữ ví", en: "Archive wallet"))
                        }
                    }
                }
            }
            .navigationTitle(editingWallet == nil ? L10n.t("Thêm ví", en: "Add wallet") : L10n.t("Sửa ví", en: "Edit wallet"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("Hủy", en: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("Lưu", en: "Save")) { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let w = editingWallet {
                    name = w.name
                    kind = w.kind
                    initialBalanceText = "\(w.initialBalance)"
                    isDefault = w.isDefault
                } else {
                    isDefault = allWallets.filter { !$0.isArchived }.isEmpty
                }
            }
        }
    }

    private func save() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let balance = VNDFormatter.parseSignedAmount(initialBalanceText) ?? 0
        if isDefault {
            for w in allWallets { w.isDefault = false }
        }

        if let editingWallet {
            editingWallet.name = cleanName
            editingWallet.kind = kind
            editingWallet.sfSymbol = kind.defaultSymbol
            editingWallet.initialBalance = balance
            editingWallet.isDefault = isDefault
        } else {
            modelContext.insert(Wallet(
                name: cleanName,
                sfSymbol: kind.defaultSymbol,
                kind: kind,
                initialBalance: balance,
                isDefault: isDefault,
                sortOrder: allWallets.count
            ))
        }
        try? modelContext.save()
        dismiss()
    }
}
