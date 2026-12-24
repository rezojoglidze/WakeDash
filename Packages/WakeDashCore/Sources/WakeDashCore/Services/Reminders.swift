import Foundation

public enum NotificationPermission: Equatable, Sendable {
    case notDetermined
    case denied
    case authorized
}

@MainActor
public protocol ReminderScheduling: AnyObject {
    func permission() async -> NotificationPermission
    func requestAuthorization() async -> NotificationPermission
    /// Removes every pending bedtime reminder and schedules these instead.
    func replace(with reminders: [BedtimeReminder]) async throws
    func scheduleWakeCheck(for alarmID: UUID, at date: Date) async throws
    /// Removes the check, whether it is still pending or already on screen.
    func cancelWakeCheck(for alarmID: UUID)
}
