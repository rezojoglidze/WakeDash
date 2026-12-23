import Foundation
import UserNotifications
import WakeDashCore

/// Schedules the "time to wind down" local notifications.
@MainActor
public final class BedtimeNotificationService: ReminderScheduling {
    private let center = UNUserNotificationCenter.current()

    public init() {}

    public func permission() async -> NotificationPermission {
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: .authorized
        case .notDetermined: .notDetermined
        case .denied: .denied
        @unknown default: .denied
        }
    }

    public func requestAuthorization() async -> NotificationPermission {
        // A refusal is reported by `permission()`, so an error here adds nothing.
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        return await permission()
    }

    public func replace(with reminders: [BedtimeReminder]) async throws {
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(
            withIdentifiers: pending.filter { $0.hasPrefix(ReminderPlanner.identifierPrefix) }
        )
        guard !reminders.isEmpty, await permission() == .authorized else { return }
        for reminder in reminders {
            try await center.add(Self.request(for: reminder))
        }
    }

    static func request(for reminder: BedtimeReminder) -> UNNotificationRequest {
        let bedtime = ClockTime.formatted(hour: reminder.bedtimeHour, minute: reminder.bedtimeMinute)
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Time to wind down")
        content.body = String(
            localized: "Head to bed by \(bedtime) to get \(reminder.sleepGoalHours.formatted()) hours of sleep before your alarm."
        )
        content.sound = .default
        return UNNotificationRequest(
            identifier: reminder.identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: reminder.fireComponents, repeats: reminder.repeats)
        )
    }
}
