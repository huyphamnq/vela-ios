import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var bills: [Bill]

    @State private var selectedTab: VelaTab = .home
    @State private var selectedMonth: Date = Date()
    @State private var selectedWalletFilterID: UUID? = nil
    @State private var isShowingQuickCapture = false
    @State private var quickCaptureMode: TransactionType = .expense
    @State private var isShowingSettings = false
    @State private var selectedBillForPayment: Bill?

    var body: some View {
        ZStack(alignment: .bottom) {
            VelaColor.canvas
                .ignoresSafeArea()

            Group {
                switch selectedTab {
                case .home:
                    HomeView(
                        selectedMonth: $selectedMonth,
                        onOpenSettings: { isShowingSettings = true },
                        onOpenQuickAdd: { mode in
                            quickCaptureMode = mode
                            isShowingQuickCapture = true
                        },
                        onSwitchTab: { tab in selectedTab = tab },
                        onSelectBill: { bill in selectedBillForPayment = bill },
                        onSelectWallet: { wallet in
                            selectedWalletFilterID = wallet.id
                            selectedTab = .activity
                        }
                    )
                case .activity:
                    ActivityView(
                        selectedMonth: $selectedMonth,
                        selectedWalletFilterID: $selectedWalletFilterID
                    )
                case .bills:
                    BillsView()
                case .insights:
                    InsightsView(selectedMonth: $selectedMonth)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(reduceMotion ? nil : VelaMotion.snappy, value: selectedTab)

            VelaFloatingTabBar(
                selectedTab: $selectedTab,
                onQuickCapture: {
                    quickCaptureMode = .expense
                    isShowingQuickCapture = true
                }
            )
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .sheet(isPresented: $isShowingQuickCapture) {
            QuickCaptureSheet(initialType: quickCaptureMode)
                .presentationDetents([.large])
                .presentationCornerRadius(VelaRadius.sheetTop)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView()
        }
        .sheet(item: $selectedBillForPayment) { bill in
            PayBillSheet(bill: bill)
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(VelaRadius.sheetTop)
        }
        .onAppear {
            DefaultCategories.seed(into: modelContext)
            DefaultCategories.seedDefaultWallets(into: modelContext)
            let currentSettings = DefaultCategories.ensureSettings(in: modelContext)
            try? modelContext.save()
            let reminderEnabled = currentSettings.dailyReminderEnabled
            let reminderHour = currentSettings.dailyReminderHour
            let reminderMinute = currentSettings.dailyReminderMinute
            let hasBills = !bills.isEmpty
            if reminderEnabled || hasBills {
                Task {
                    await MainActor.run {
                        if hasBills {
                            NotificationService.rescheduleBillReminders(for: bills, settings: currentSettings)
                        }
                    }
                    if reminderEnabled {
                        NotificationService.rescheduleDailyCheckIn(
                            enabled: true,
                            hour: reminderHour,
                            minute: reminderMinute
                        )
                    }
                }
            }
        }
    }
}
