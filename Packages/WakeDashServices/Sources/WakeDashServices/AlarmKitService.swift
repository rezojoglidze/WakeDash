import ActivityKit
import AlarmKit
import AppIntents
import Foundation
import OSLog
import SwiftUI
import UIKit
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
    private let soundFile: (AlarmSound) -> String
    private let authorization: AlarmAuthorization
    private let logger = Logger.wakedash("AlarmKit")

    /// `tint` must be a fixed color: the alert is drawn outside the app.
    public init(
        tint: Color, soundFile: @escaping (AlarmSound) -> String = \.fileName,
        stopIntent: @escaping IntentFactory, solveIntent: @escaping IntentFactory
    ) {
        self.tint = tint
        self.soundFile = soundFile
        self.stopIntent = stopIntent
        self.solveIntent = solveIntent
        authorization = AlarmAuthorization(
            initial: Self.permission(from: AlarmManager.shared.authorizationState),
            ask: { Self.permission(from: try await AlarmManager.shared.requestAuthorization()) }
        )
    }

    public var permission: AlarmPermission { authorization.permission }

    public func requestAuthorization() async throws -> AlarmPermission { try await authorization.request() }

    public func alarms() throws -> [SystemAlarm] {
        try AlarmManager.shared.alarms.map(Self.systemAlarm)
    }

    public func cancel(id: UUID) throws { try AlarmManager.shared.cancel(id: id) }

    public func stop(id: UUID) throws { try AlarmManager.shared.stop(id: id) }

    public func updates() -> AsyncStream<Void> {
        AsyncStream { continuation in
            let tasks = [
                Task { @MainActor in
                    for await _ in AlarmManager.shared.alarmUpdates { continuation.yield() }
                },
                Task { @MainActor [authorization] in
                    for await state in AlarmManager.shared.authorizationUpdates {
                        authorization.update(to: Self.permission(from: state))
                        continuation.yield()
                    }
                },
                Task { @MainActor [authorization, logger] in
                    let activations = NotificationCenter.default.notifications(
                        named: UIApplication.didBecomeActiveNotification
                    ).map { _ in () }
                    for await _ in activations {
                        do {
                            if try await authorization.recheck() { continuation.yield() }
                        } catch {
                            logger.error("Could not recheck the permission: \(error.localizedDescription)")
                        }
                    }
                },
            ] + [
                Notification.Name.NSSystemTimeZoneDidChange,
                .NSSystemClockDidChange,
                UIApplication.significantTimeChangeNotification,
            ].map { name in
                Task { @MainActor in
                    for await _ in NotificationCenter.default.notifications(named: name).map({ _ in () }) {
                        continuation.yield()
                    }
                }
            }
            continuation.onTermination = { _ in tasks.forEach { $0.cancel() } }
        }
    }

    public func schedule(id: UUID, context: WakeContext, trigger: AlarmTrigger) async throws {
        let alert = AlarmPresentation.Alert(
            title: Self.title(for: context),
            secondaryButton: AlarmButton(
                text: Self.solveTitle(for: context),
                // The tint is a light amber.
                textColor: Color(red: 0.06, green: 0.16, blue: 0.21),
                systemImageName: context.mission.systemImage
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
            sound: .named(soundFile(context.sound))
        )
        do {
            _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
        } catch AlarmManager.AlarmError.maximumLimitReached {
            throw AlarmLimitReached()
        }
    }

    static func title(for context: WakeContext, locale: Locale = .app) -> LocalizedStringResource {
        var title: LocalizedStringResource = switch context.kind {
        case .main, .backup: context.label.isEmpty ? "Time to wake up" : "\(context.label)"
        case .reRing: "Pebble is drifting off"
        case .stayAwake: "Quick check: are you awake?"
        }
        title.locale = locale
        return title
    }

    static func solveTitle(for context: WakeContext, locale: Locale = .app) -> LocalizedStringResource {
        var title: LocalizedStringResource = context.mission == .barcode ? "Dive for it" : "Pull it back"
        title.locale = locale
        return title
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
