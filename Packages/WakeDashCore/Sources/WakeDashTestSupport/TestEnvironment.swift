import Foundation
import WakeDashCore

/// A complete engine with every system service mocked and time under the test's control.
@MainActor
public final class TestEnvironment {
    public let system: MockAlarmSystem
    public let repository: InMemoryAlarmRepository
    public let history = InMemoryWakeHistory()
    public let store = InMemoryWakeState()
    public let reminders = MockReminders()
    public let glances = MockGlances()
    public let preferences: Preferences
    public let router = AppRouter()
    /// Wednesday 2026-12-02 06:00 UTC.
    public var now = Date(timeIntervalSince1970: 1_796_191_200)
    /// Change it to simulate travelling.
    public var calendar = TestEnvironment.calendar
    public private(set) var engine: WakeEngine!

    public nonisolated static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        calendar.firstWeekday = 2
        return calendar
    }()

    public init(alarms: [AlarmItem] = [], permission: AlarmPermission = .authorized) {
        system = MockAlarmSystem(permission: permission)
        repository = InMemoryAlarmRepository(alarms)
        preferences = Preferences(defaults: Self.makeDefaults())
        engine = WakeEngine(
            system: system,
            repository: repository,
            history: history,
            store: store,
            reminders: reminders,
            glances: glances,
            preferences: preferences,
            router: router,
            now: { [unowned self] in now },
            calendar: { [unowned self] in calendar }
        )
    }

    public static func makeDefaults() -> UserDefaults {
        let suite = "wakedash.tests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else { return .standard }
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    public func advance(by seconds: TimeInterval) {
        now += seconds
    }
}
