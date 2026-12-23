import ActivityKit
import AlarmKit
import AppIntents
import Foundation
import SwiftUI
import WakeDashCore

/// Metadata attached to every AlarmKit alarm we schedule.
struct WakeAlarmMetadata: AlarmMetadata {
    var alarmID: UUID
    var kind: AlarmKind
}

/// The only code that touches `AlarmManager`.
///
/// `AlarmManager` isn't `Sendable`, so it is looked up for each call instead of being stored.
///
/// The buttons' intents are supplied by the app: App Intents have to live in the app target to be found.
@MainActor
public final class AlarmKitService: AlarmSystem {
    public typealias IntentFactory = @MainActor (WakeContext) -> any LiveActivityIntent

    private let tint: Color
    private let stopIntent: IntentFactory
    private let solveIntent: IntentFactory

    /// `tint` must be a fixed color: the alert is drawn outside the app.
    public init(tint: Color, stopIntent: @escaping IntentFactory, solveIntent: @escaping IntentFactory) {
        self.tint = tint
        self.stopIntent = stopIntent
        self.solveIntent = solveIntent
    }

    public var permission: AlarmPermission { Self.permission(from: AlarmManager.shared.authorizationState) }

    public func requestAuthorization() async throws -> AlarmPermission {
        Self.permission(from: try await AlarmManager.shared.requestAuthorization())
    }

    public func alarms() throws -> [SystemAlarm] {
        try AlarmManager.shared.alarms.map(Self.systemAlarm)
    }

    public func cancel(id: UUID) throws { try AlarmManager.shared.cancel(id: id) }

    public func stop(id: UUID) throws { try AlarmManager.shared.stop(id: id) }

    public func updates() -> AsyncStream<[SystemAlarm]> {
        return AsyncStream { continuation in
            let task = Task { @MainActor in
                for await alarms in AlarmManager.shared.alarmUpdates {
                    continuation.yield(alarms.map(Self.systemAlarm))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    public func schedule(id: UUID, context: WakeContext, trigger: AlarmTrigger) async throws {
        let alert = AlarmPresentation.Alert(
            title: Self.title(for: context),
            secondaryButton: AlarmButton(
                text: "Solve to wake up",
                textColor: .white,
                systemImageName: "brain.head.profile"
            ),
            secondaryButtonBehavior: .custom
        )
        let attributes = AlarmAttributes(
            presentation: AlarmPresentation(alert: alert),
            metadata: WakeAlarmMetadata(alarmID: context.alarmID, kind: context.kind),
            tintColor: tint
        )
        let configuration = AlarmManager.AlarmConfiguration<WakeAlarmMetadata>.alarm(
            schedule: Self.schedule(for: trigger),
            attributes: attributes,
            stopIntent: stopIntent(context),
            secondaryIntent: solveIntent(context),
            sound: .named(context.sound.fileName)
        )
        _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
    }

    static func title(for context: WakeContext) -> LocalizedStringResource {
        switch context.kind {
        case .main: context.label.isEmpty ? "Time to wake up" : "\(context.label)"
        case .reRing: "Still sleepy? Solve it to stop"
        case .stayAwake: "Quick check: are you awake?"
        }
    }

    static func schedule(for trigger: AlarmTrigger) -> Alarm.Schedule {
        switch trigger {
        case .fixed(let date):
            return .fixed(date)
        case .time(let hour, let minute, let weekdays):
            let days = weekdays.compactMap(localeWeekday(from:))
            return .relative(.init(
                time: .init(hour: hour, minute: minute),
                repeats: days.isEmpty ? .never : .weekly(days)
            ))
        }
    }

    /// Calendar weekday (1 = Sunday) → `Locale.Weekday`.
    static func localeWeekday(from calendarWeekday: Int) -> Locale.Weekday? {
        switch calendarWeekday {
        case 1: .sunday
        case 2: .monday
        case 3: .tuesday
        case 4: .wednesday
        case 5: .thursday
        case 6: .friday
        case 7: .saturday
        default: nil
        }
    }

    private static func permission(from state: AlarmManager.AuthorizationState) -> AlarmPermission {
        switch state {
        case .authorized: .authorized
        case .denied: .denied
        case .notDetermined: .notDetermined
        @unknown default: .denied
        }
    }

    private static func systemAlarm(_ alarm: Alarm) -> SystemAlarm {
        SystemAlarm(id: alarm.id, isAlerting: alarm.state == .alerting)
    }
}
