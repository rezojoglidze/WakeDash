import Foundation
import UserNotifications
import WakeDashCore

/// Local notifications: "time to wind down", and "are you still up?" after a mission.
@MainActor
public final class NotificationService: NSObject, ReminderScheduling {
    nonisolated static let wakeCheckCategory = "wakedash.wakecheck"
    static let confirmAction = "wakedash.confirm"
    nonisolated static let alarmIDKey = "alarmID"

    /// Called when the user answers a wake-up check. The app may have been launched in the background for it.
    public var onAwake: (@MainActor (UUID) async -> Void)?

    private let center = UNUserNotificationCenter.current()

    /// Create it before the app finishes launching, or an answer that launched the app is lost.
    public override init() {
        super.init()
        center.delegate = self
        registerCategories()
    }

    /// iOS keeps the title of the button as it was, so it is registered again when the language may have changed.
    private func registerCategories() {
        center.setNotificationCategories([UNNotificationCategory(
            identifier: Self.wakeCheckCategory,
            actions: [UNNotificationAction(identifier: Self.confirmAction, title: String(app: "I'm awake"))],
            intentIdentifiers: []
        )])
    }

    public func scheduleWakeCheck(for alarmID: UUID, at date: Date) async throws {
        try await center.add(Self.wakeCheckRequest(for: alarmID, at: date))
    }

    public func cancelWakeCheck(for alarmID: UUID) {
        let ids = [Self.wakeCheckIdentifier(alarmID)]
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    static func wakeCheckIdentifier(_ alarmID: UUID) -> String { "wakedash.wakecheck.\(alarmID)" }

    static func wakeCheckRequest(for alarmID: UUID, at date: Date) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = String(app: "Still up?")
        content.body = String(app: "Tap to confirm, or your alarm rings in 2 minutes.")
        content.sound = .default
        content.categoryIdentifier = wakeCheckCategory
        content.userInfo = [alarmIDKey: alarmID.uuidString]
        return UNNotificationRequest(
            identifier: wakeCheckIdentifier(alarmID),
            content: content,
            // An interval, not a calendar date: it must not move with the clock.
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(date.timeIntervalSinceNow, 1), repeats: false)
        )
    }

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
        registerCategories()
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
        content.title = String(app: "Time to wind down")
        content.body = String(
            app: "Head to bed by \(bedtime) to get \(reminder.sleepGoalHours.formatted(.number.locale(.app))) hours of sleep before your alarm."
        )
        content.sound = .default
        return UNNotificationRequest(
            identifier: reminder.identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: reminder.fireComponents, repeats: reminder.repeats)
        )
    }
}

extension NotificationService: UNUserNotificationCenterDelegate {
    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        let content = response.notification.request.content
        guard content.categoryIdentifier == NotificationService.wakeCheckCategory,
              response.actionIdentifier != UNNotificationDismissActionIdentifier,
              let id = (content.userInfo[NotificationService.alarmIDKey] as? String).flatMap(UUID.init(uuidString:))
        else { return }
        await onAwake?(id)
    }
}
