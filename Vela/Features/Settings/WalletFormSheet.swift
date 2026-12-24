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
                Section("Thông tin ví") {
                    TextField("Tên ví (ví dụ: Techcombank)", text: $name)
                    Picker("Loại ví", selection: $kind) {
                        ForEach(WalletKind.allCases, id: \.self) { item in
                            Label(item.displayName, systemImage: item.defaultSymbol).tag(item)
                        }
                    }
                    TextField("Số dư ban đầu (VND)", text: $initialBalanceText)
                    Toggle("Đặt làm ví mặc định", isOn: $isDefault)
                }

                if let editingWallet {
                    Section {
                        Button(role: .destructive) {
                            editingWallet.isArchived = true
                            try? modelContext.save()
                            dismiss()
                        } label: {
                            Text("Lưu trữ ví")
                        }
                    }
                }
            }
            .navigationTitle(editingWallet == nil ? "Thêm ví" : "Sửa ví")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") { save() }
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
        let balance = VNDFormatter.parseAmount(initialBalanceText) ?? 0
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
