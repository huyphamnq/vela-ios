import LocalAuthentication
import SwiftData
import SwiftUI

@MainActor
enum VelaModelContainer {
    static let shared: ModelContainer = {
        let schema = Schema([
            Wallet.self,
            Category.self,
            CategoryBudget.self,
            DebtRecord.self,
            Transaction.self,
            Bill.self,
            BillPayment.self,
            SavingsGoal.self,
            SavingsContribution.self,
            BudgetSettings.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            let container = try ModelContainer(for: schema, configurations: [configuration])
            DefaultCategories.seed(into: container.mainContext)
            DefaultCategories.seedDefaultWallets(into: container.mainContext)
            _ = DefaultCategories.ensureSettings(in: container.mainContext)
            try? container.mainContext.save()
            return container
        } catch {
            fatalError("Could not create Vela ModelContainer: \(error)")
        }
    }()
}

@main
struct VelaApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var isUnlocked = true
    @State private var hasEvaluatedLaunchLock = false
    @State private var isCheckingAuth = false

    private var container: ModelContainer {
        VelaModelContainer.shared
    }

    var body: some Scene {
        WindowGroup {
            RootAppShell(
                isUnlocked: $isUnlocked,
                hasEvaluatedLaunchLock: $hasEvaluatedLaunchLock,
                isCheckingAuth: $isCheckingAuth
            )
            .modelContainer(container)
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .background {
                    let settings = DefaultCategories.ensureSettings(in: container.mainContext)
                    if settings.appLockEnabled {
                        isUnlocked = false
                    }
                }
            }
        }
    }
}

private struct RootAppShell: View {
    @Environment(\.scenePhase) private var scenePhase
    @Query private var settingsList: [BudgetSettings]
    @Query private var transactions: [Transaction]
    @Query private var bills: [Bill]
    @Binding var isUnlocked: Bool
    @Binding var hasEvaluatedLaunchLock: Bool
    @Binding var isCheckingAuth: Bool

    private var settings: BudgetSettings? {
        settingsList.first
    }

    private var lockEnabled: Bool {
        settings?.appLockEnabled ?? false
    }

    private var shouldShowOnboarding: Bool {
        (settings?.hasCompletedOnboarding == false) && transactions.isEmpty && bills.isEmpty
    }

    private var preferredScheme: ColorScheme? {
        switch settings?.appearance ?? .system {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }

    var body: some View {
        ZStack {
            if !lockEnabled || isUnlocked {
                if shouldShowOnboarding {
                    OnboardingView()
                } else {
                    ContentView()
                }

                if lockEnabled && scenePhase != .active {
                    ZStack {
                        Rectangle()
                            .fill(.ultraThinMaterial)
                            .ignoresSafeArea()
                        VStack(spacing: 12) {
                            Image(systemName: "lock.shield")
                                .font(.system(size: 36, weight: .light))
                                .foregroundStyle(VelaColor.accent)
                            Text("Vela")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(VelaColor.textPrimary)
                        }
                    }
                    .transition(.opacity)
                }
            } else {
                VStack(spacing: 20) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 40, weight: .light))
                        .foregroundStyle(VelaColor.accent)
                    Text("Vela đang khóa")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(VelaColor.textPrimary)
                    Button {
                        authenticate()
                    } label: {
                        Text("Mở khóa bằng Face ID")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(VelaColor.primaryButtonText)
                            .padding(.horizontal, 24)
                            .frame(height: 50)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VelaColor.primaryButtonFill))
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(VelaColor.canvas.ignoresSafeArea())
                .onAppear {
                    authenticate()
                }
            }
        }
        .preferredColorScheme(preferredScheme)
        .onAppear {
            guard !hasEvaluatedLaunchLock else { return }
            hasEvaluatedLaunchLock = true
            if lockEnabled {
                isUnlocked = false
            }
        }
    }

    private func authenticate() {
        guard !isCheckingAuth else { return }
        isCheckingAuth = true
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            isUnlocked = true
            isCheckingAuth = false
            return
        }

        Task { @MainActor in
            do {
                let success = try await context.evaluatePolicy(
                    .deviceOwnerAuthentication,
                    localizedReason: "Mở khóa dữ liệu tài chính trong Vela."
                )
                isUnlocked = success
            } catch {
                isUnlocked = false
            }
            isCheckingAuth = false
        }
    }
}
