import LocalAuthentication
import SwiftData
import SwiftUI

@MainActor
enum VelaModelContainer {
    struct LoadOutcome {
        let container: ModelContainer
        let loadError: String?
    }

    static let loadOutcome: LoadOutcome = {
        let schema = Schema(versionedSchema: VelaSchemaV1.self)
        let persistentConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            let container = try ModelContainer(
                for: schema,
                migrationPlan: VelaMigrationPlan.self,
                configurations: [persistentConfig]
            )
            DefaultCategories.seed(into: container.mainContext)
            DefaultCategories.seedDefaultWallets(into: container.mainContext)
            _ = DefaultCategories.ensureSettings(in: container.mainContext)
            try? container.mainContext.save()
            return LoadOutcome(container: container, loadError: nil)
        } catch {
            let message = error.localizedDescription
            let inMemoryConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            do {
                let fallback = try ModelContainer(for: schema, configurations: [inMemoryConfig])
                DefaultCategories.seed(into: fallback.mainContext)
                DefaultCategories.seedDefaultWallets(into: fallback.mainContext)
                _ = DefaultCategories.ensureSettings(in: fallback.mainContext)
                try? fallback.mainContext.save()
                return LoadOutcome(container: fallback, loadError: message)
            } catch {
                fatalError("Could not initialize even temporary Vela ModelContainer: \(error)")
            }
        }
    }()

    static var shared: ModelContainer {
        loadOutcome.container
    }

    static var loadError: String? {
        loadOutcome.loadError
    }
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
    @State private var languageStore = LanguageStore.shared
    @State private var dismissedStorageWarning = false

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
            if let dbError = VelaModelContainer.loadError, !dismissedStorageWarning {
                VStack(spacing: 16) {
                    VelaCard(padding: 20) {
                        VStack(alignment: .leading, spacing: 12) {
                            Image(systemName: "externaldrive.badge.exclamationmark")
                                .font(.system(size: 32, weight: .light))
                                .foregroundStyle(VelaColor.caution)
                            Text(L10n.t("Không thể mở cơ sở dữ liệu", en: "Could not open database"))
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(VelaColor.textPrimary)
                            Text(L10n.t("Vela đang chạy ở chế độ tạm thời để tránh mất ứng dụng. Bạn có thể vào Cài đặt → Sao lưu & Dữ liệu để khôi phục file JSON.", en: "Vela is running in temporary mode. You can open Settings → Backup & Data to restore a JSON backup."))
                                .font(.system(size: 14))
                                .foregroundStyle(VelaColor.textSecondary)
                            Text(dbError)
                                .font(.system(size: 12))
                                .foregroundStyle(VelaColor.textTertiary)
                            Button {
                                dismissedStorageWarning = true
                            } label: {
                                Text(L10n.t("Tiếp tục chế độ tạm thời", en: "Continue in temporary mode"))
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(VelaColor.primaryButtonText)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(VelaColor.primaryButtonFill))
                            }
                            .buttonStyle(VelaPressScaleStyle(scale: 0.98))
                        }
                    }
                    .padding(.horizontal, VelaSpacing.screenMargin)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(VelaColor.canvas.ignoresSafeArea())
            } else if !lockEnabled || isUnlocked {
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
                    Text(L10n.t("Vela đang khóa", en: "Vela is locked"))
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(VelaColor.textPrimary)
                    Button {
                        authenticate()
                    } label: {
                        Text(L10n.t("Mở khóa bằng Face ID", en: "Unlock with Face ID"))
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
        .environment(\.locale, languageStore.locale)
        .id(languageStore.resolvedCode)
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
                    localizedReason: L10n.t("Mở khóa dữ liệu tài chính trong Vela.", en: "Unlock your financial data in Vela.")
                )
                isUnlocked = success
            } catch {
                isUnlocked = false
            }
            isCheckingAuth = false
        }
    }
}
