import Foundation
import WakeDashCore

public struct MockError: Error {
    public init() {}
}

@MainActor
public final class MockAlarmSystem: AlarmSystem {
    public struct Scheduled: Equatable {
        public var context: WakeContext
        public var trigger: AlarmTrigger
    }

    public var permission: AlarmPermission
    public var permissionAfterPrompt: AlarmPermission = .authorized
    public var scheduled: [UUID: Scheduled] = [:]
    public var alerting: Set<UUID> = []
    public var listingFails = false
    /// How many upcoming `schedule` calls throw.
    public var schedulingFailures = 0
    public private(set) var stopped: [UUID] = []
    /// Runs while a `schedule` call is suspended, to provoke interleavings.
    public var duringSchedule: (@MainActor () async -> Void)?

    public init(permission: AlarmPermission = .authorized) {
        self.permission = permission
    }

    public func requestAuthorization() async throws -> AlarmPermission {
        permission = permissionAfterPrompt
        return permission
    }

    public func alarms() throws -> [SystemAlarm] {
        if listingFails { throw MockError() }
        return scheduled.keys.map { SystemAlarm(id: $0, isAlerting: alerting.contains($0)) }
    }

    public func schedule(id: UUID, context: WakeContext, trigger: AlarmTrigger) async throws {
        await duringSchedule?()
        await Task.yield()
        if schedulingFailures > 0 {
            schedulingFailures -= 1
            throw MockError()
        }
        guard permission == .authorized else { throw MockError() }
        scheduled[id] = Scheduled(context: context, trigger: trigger)
    }

    public func cancel(id: UUID) throws {
        alerting.remove(id)
        guard scheduled.removeValue(forKey: id) != nil else { throw MockError() }
    }

    /// Like AlarmKit: a one-shot disappears once stopped, a repeating alarm waits for its next day.
    public func stop(id: UUID) throws {
        stopped.append(id)
        alerting.remove(id)
        if case .time(_, _, let weekdays) = scheduled[id]?.trigger, !weekdays.isEmpty { return }
        scheduled[id] = nil
    }

    public func updates() -> AsyncStream<[SystemAlarm]> {
        AsyncStream { $0.finish() }
    }

    public func ids(of kind: AlarmKind) -> [UUID] {
        scheduled.filter { $0.value.context.kind == kind }.map(\.key)
    }
}

@MainActor
public final class InMemoryAlarmRepository: AlarmRepository {
    public var items: [AlarmItem]
    public var fails = false

    public init(_ items: [AlarmItem] = []) { self.items = items }

    public func alarms() throws -> [AlarmItem] {
        items.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
    }

    public func save(_ alarm: AlarmItem) throws {
        if fails { throw MockError() }
        if let index = items.firstIndex(where: { $0.id == alarm.id }) {
            items[index] = alarm
        } else {
            items.append(alarm)
        }
    }

    public func delete(id: UUID) throws {
        if fails { throw MockError() }
        items.removeAll { $0.id == id }
    }
}

@MainActor
public final class InMemoryWakeHistory: WakeHistoryRepository {
    public var items: [WakeRecord]

    public init(_ items: [WakeRecord] = []) { self.items = items }

    public func records() throws -> [WakeRecord] { items.sorted { $0.date > $1.date } }
    public func add(_ record: WakeRecord) throws { items.append(record) }
}

@MainActor
public final class InMemoryWakeState: WakeStateStoring {
    public var session: WakeSession?
    public var stayAwakeChecks: [UUID: StayAwakeCheck] = [:]
    public var oneShotFireDates: [UUID: Date] = [:]

    public init() {}
}

@MainActor
public final class MockReminders: ReminderScheduling {
    public var current: NotificationPermission = .notDetermined
    public var scheduled: [BedtimeReminder] = []
    public private(set) var prompts = 0

    public init() {}

    public func permission() async -> NotificationPermission { current }

    public func requestAuthorization() async -> NotificationPermission {
        prompts += 1
        current = .authorized
        return current
    }

    public func replace(with reminders: [BedtimeReminder]) async throws {
        await Task.yield()
        scheduled = reminders
    }
}

@MainActor
public final class MockChallengeSound: ChallengeSoundPlaying {
    public private(set) var playing: UUID?
    public private(set) var easeCount = 0

    public init() {}

    public func start(_ sound: AlarmSound) -> UUID {
        let token = UUID()
        playing = token
        return token
    }

    public func ease() { easeCount += 1 }

    public func stop(_ token: UUID) {
        if playing == token { playing = nil }
    }
}
