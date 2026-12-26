import Foundation
import UserNotifications

enum NotificationService {
    private static let billPrefix = "vela.bill."
    private static let dailyCheckInID = "vela.daily.checkin"

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    @MainActor
    static func rescheduleBillReminders(
        for bills: [Bill],
        settings: BudgetSettings? = nil,
        requestIfNotDetermined: Bool = false,
        now: Date = Date()
    ) {
        let usdRate = settings?.usdToVndRate ?? 25_500
        let fxFee = settings?.foreignCardFeePercent ?? 3.0
        let snapshot = bills.map { bill in
            let isTrial = bill.subscriptionState == .trial
            let effectiveDue = isTrial ? (bill.trialEndDate ?? bill.nextDueDate) : bill.nextDueDate
            let resolvedAmount = bill.userShareAmountVND(usdRate: usdRate, fxFeePercent: fxFee)
            return BillReminderInfo(
                id: bill.id,
                name: bill.name,
                expectedAmount: resolvedAmount,
                effectiveDueDate: effectiveDue,
                reminderDaysBefore: bill.reminderDaysBefore,
                isActiveForBilling: bill.isActiveForBilling,
                isTrial: isTrial
            )
        }

        Task {
            let center = UNUserNotificationCenter.current()
            let notifSettings = await center.notificationSettings()
            if notifSettings.authorizationStatus == .notDetermined && requestIfNotDetermined {
                let granted = await requestAuthorization()
                guard granted else { return }
            } else {
                guard notifSettings.authorizationStatus == .authorized || notifSettings.authorizationStatus == .provisional else {
                    return
                }
            }

            let pending = await center.pendingNotificationRequests()
            let staleIDs = pending.map(\.identifier).filter { $0.hasPrefix(billPrefix) }
            if !staleIDs.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: staleIDs)
            }

            let calendar = Calendar.current
            for bill in snapshot where bill.isActiveForBilling {
                let dueDay = calendar.startOfDay(for: bill.effectiveDueDate)
                let amountText = VNDFormatter.format(bill.expectedAmount)
                let daysBefore = bill.isTrial ? max(1, bill.reminderDaysBefore) : bill.reminderDaysBefore

                // Reminder N days before due date / trial end at 09:00.
                if daysBefore > 0,
                   let advanceDate = calendar.date(byAdding: .day, value: -daysBefore, to: dueDay) {
                    var comps = calendar.dateComponents([.year, .month, .day], from: advanceDate)
                    comps.hour = 9
                    comps.minute = 0
                    if let fireDate = calendar.date(from: comps), fireDate > now {
                        let content = UNMutableNotificationContent()
                        if bill.isTrial {
                            content.title = L10n.t("Sắp hết dùng thử: \(bill.name)", en: "Trial ending soon: \(bill.name)")
                            content.body = L10n.t("Còn \(daysBefore) ngày · Hủy trước khi bị trừ \(amountText)", en: "\(daysBefore) days left · Cancel before \(amountText) charge")
                        } else {
                            content.title = L10n.t("Sắp đến hạn: \(bill.name)", en: "Due soon: \(bill.name)")
                            content.body = L10n.t("Còn \(daysBefore) ngày · \(amountText)", en: "Due in \(daysBefore) days · \(amountText)")
                        }
                        content.sound = .default
                        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                        let request = UNNotificationRequest(
                            identifier: "\(billPrefix)\(bill.id.uuidString).before",
                            content: content,
                            trigger: trigger
                        )
                        try? await center.add(request)
                    }
                }

                // Due-date reminder at 08:30.
                var dueComps = calendar.dateComponents([.year, .month, .day], from: dueDay)
                dueComps.hour = 8
                dueComps.minute = 30
                if let dueFire = calendar.date(from: dueComps), dueFire > now {
                    let content = UNMutableNotificationContent()
                    content.title = bill.isTrial
                        ? L10n.t("Hết hạn dùng thử hôm nay: \(bill.name)", en: "Trial ends today: \(bill.name)")
                        : L10n.t("Đến hạn hôm nay: \(bill.name)", en: "Due today: \(bill.name)")
                    content.body = bill.isTrial
                        ? L10n.t("Hủy trước khi bị trừ \(amountText)", en: "Cancel before \(amountText) charge")
                        : amountText
                    content.sound = .default
                    let trigger = UNCalendarNotificationTrigger(dateMatching: dueComps, repeats: false)
                    let request = UNNotificationRequest(
                        identifier: "\(billPrefix)\(bill.id.uuidString).due",
                        content: content,
                        trigger: trigger
                    )
                    try? await center.add(request)
                }
            }
        }
    }

    static func rescheduleDailyCheckIn(enabled: Bool, hour: Int, minute: Int) {
        Task {
            let center = UNUserNotificationCenter.current()
            center.removePendingNotificationRequests(withIdentifiers: [dailyCheckInID])
            guard enabled else { return }

            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                return
            }

            var comps = DateComponents()
            comps.hour = min(23, max(0, hour))
            comps.minute = min(59, max(0, minute))

            let content = UNMutableNotificationContent()
            content.title = L10n.t("Ghi chi tiêu hôm nay", en: "Log today's spending")
            content.body = L10n.t("Dành 10 giây cập nhật thu chi để luôn nắm rõ dòng tiền.", en: "Take 10 seconds to keep your cashflow up to date.")
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let request = UNNotificationRequest(
                identifier: dailyCheckInID,
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }
    }

    private struct BillReminderInfo: Sendable {
        let id: UUID
        let name: String
        let expectedAmount: Int64
        let effectiveDueDate: Date
        let reminderDaysBefore: Int
        let isActiveForBilling: Bool
        let isTrial: Bool
    }
}
