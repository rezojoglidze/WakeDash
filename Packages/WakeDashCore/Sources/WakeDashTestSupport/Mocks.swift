import Foundation
import QuartzCore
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
    /// The system accepts no more than this many alarms.
    public var limit = Int.max
    public var cancellationFails = false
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
        guard scheduled.count < limit else { throw AlarmLimitReached() }
        scheduled[id] = Scheduled(context: context, trigger: trigger)
    }

    public func cancel(id: UUID) throws {
        if cancellationFails { throw MockError() }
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

    public func updates() -> AsyncStream<Void> {
        AsyncStream { $0.finish() }
    }

    public func ids(of kind: AlarmKind) -> [UUID] {
        scheduled.filter { $0.value.context.kind == kind }.map(\.key)
    }

    public func triggers(of kind: AlarmKind) -> [AlarmTrigger] {
        scheduled.values.filter { $0.context.kind == kind }.map(\.trigger)
    }

    /// Rings an alarm and has the user silence it in a way iOS doesn't report.
    public func ringAndSwipeAway(_ id: UUID) {
        if case .time(_, _, let weekdays) = scheduled[id]?.trigger, !weekdays.isEmpty { return }
        scheduled[id] = nil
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
    public func save(_ record: WakeRecord) throws {
        items.removeAll { $0.id == record.id }
        items.append(record)
    }
}

@MainActor
public final class InMemoryWakeState: WakeStateStoring {
    public var session: WakeSession?
    public var wakeChecks: [UUID: WakeCheck] = [:]
    public var ledger: [UUID: AlarmLedger] = [:]
    public var timeZoneID: String?

    public init() {}
}

@MainActor
public final class MockReminders: ReminderScheduling {
    public var current: NotificationPermission = .notDetermined
    public var scheduled: [BedtimeReminder] = []
    public private(set) var prompts = 0
    public private(set) var wakeChecks: [UUID: Date] = [:]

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

    public func scheduleWakeCheck(for alarmID: UUID, at date: Date) async throws { wakeChecks[alarmID] = date }
    public func cancelWakeCheck(for alarmID: UUID) { wakeChecks[alarmID] = nil }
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

@MainActor
public final class MockBarcodeScanner: BarcodeScanning {
    public var permission: CameraPermission
    public var permissionAfterPrompt = CameraPermission.authorized
    public var fails = false
    public private(set) var isRunning = false
    public private(set) var previewLayer: CALayer?
    public private(set) var isTorchOn = false
    private var continuation: AsyncStream<String>.Continuation?

    public init(permission: CameraPermission = .authorized) {
        self.permission = permission
    }

    public var hasTorch: Bool { true }
    public func setTorch(_ isOn: Bool) { isTorchOn = isOn }

    public func requestPermission() async -> CameraPermission {
        permission = permissionAfterPrompt
        return permission
    }

    public func start() async throws -> AsyncStream<String> {
        if fails { throw MockError() }
        isRunning = true
        let (stream, continuation) = AsyncStream<String>.makeStream()
        self.continuation = continuation
        return stream
    }

    public func stop() {
        isRunning = false
        continuation?.finish()
        continuation = nil
    }

    public func see(_ code: String) { continuation?.yield(code) }
}

@MainActor
public final class MockSoundPreview: SoundPreviewing {
    public var onFinish: (@MainActor () -> Void)?
    public private(set) var playing: AlarmSound?

    public init() {}

    public func play(_ sound: AlarmSound) { playing = sound }
    public func stop() { playing = nil }
}

public final class MockGlances: GlancePublishing {
    public private(set) var board: WidgetBoard?
    public private(set) var drift: Drift?

    public init() {}

    public func publish(_ board: WidgetBoard) { self.board = board }
    public func show(_ drift: Drift, place: String) async { self.drift = drift }
    public func endDrift() async { drift = nil }
}
