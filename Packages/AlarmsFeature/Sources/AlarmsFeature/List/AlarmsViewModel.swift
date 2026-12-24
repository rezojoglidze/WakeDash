import Foundation
import Observation
import WakeDashCore

struct NextAlarm: Equatable {
    var alarm: AlarmItem
    var date: Date
    var countdown: String
    var bedtime: String
    /// How close the ring is, for the sky: 0 is half a day or more away.
    var nearness: Double
}

@MainActor
@Observable
public final class AlarmsViewModel {
    var editor: AlarmEditorViewModel?

    @ObservationIgnored private let engine: WakeEngine
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let router: AppRouter

    @ObservationIgnored private let sounds: any SoundPreviewing
    @ObservationIgnored private let scanner: any BarcodeScanning

    public init(
        engine: WakeEngine, preferences: Preferences, router: AppRouter,
        sounds: any SoundPreviewing, scanner: any BarcodeScanning
    ) {
        self.engine = engine
        self.preferences = preferences
        self.router = router
        self.sounds = sounds
        self.scanner = scanner
    }

    var alarms: [AlarmItem] { engine.alarms }
    var permission: AlarmPermission { engine.permission }
    var sleepGoal: String { preferences.sleepGoalHours.formatted() }

    var wakeCheck: WakeCheck? { engine.wakeChecks.first }

    /// Reminders are on by default but can't be delivered until notifications are allowed.
    var offersBedtimeReminders: Bool {
        preferences.bedtimeReminders
            && engine.notificationPermission == .notDetermined
            && engine.permission == .authorized
            && alarms.contains(where: \.isEnabled)
    }

    /// Hidden when alarms are on but none can ring: "All alarms are off" would be reassuring and wrong.
    var showsNextAlarm: Bool {
        !alarms.contains(where: willNotRing) || alarms.contains { $0.isEnabled && !willNotRing($0) }
    }

    func willNotRing(_ alarm: AlarmItem) -> Bool {
        alarm.isEnabled && engine.unscheduled.contains(alarm.id)
    }

    /// The next alarm that will really ring: one the system refused doesn't count.
    func nextAlarm(after now: Date) -> NextAlarm? {
        let upcoming = alarms
            .filter { $0.isEnabled && !engine.unscheduled.contains($0.id) }
            .compactMap { alarm in alarm.nextFireDate(after: now).map { (alarm: alarm, date: $0) } }
            .min { $0.date < $1.date }
        guard let upcoming else { return nil }
        let bedtime = BedtimePlanner.bedtime(
            alarmHour: upcoming.alarm.hour,
            alarmMinute: upcoming.alarm.minute,
            sleepHours: preferences.sleepGoalHours
        )
        let remaining = upcoming.date.timeIntervalSince(now)
        return NextAlarm(
            alarm: upcoming.alarm,
            date: upcoming.date,
            countdown: Self.countdown(remaining),
            bedtime: ClockTime.formatted(hour: bedtime.hour, minute: bedtime.minute),
            nearness: 1 - min(max(remaining / (12 * 3600), 0), 1)
        )
    }

    static func countdown(_ seconds: TimeInterval) -> String {
        guard seconds >= 60 else { return String(localized: "in less than a minute") }
        // Whole minutes, rounded up like a clock: 7:59:30 away reads "8 hr".
        let minutes = (seconds / 60).rounded(.up)
        let text = Duration.seconds(minutes * 60).formatted(
            .units(allowed: [.days, .hours, .minutes], width: .abbreviated, maximumUnitCount: 2)
        )
        return String(localized: "in \(text)")
    }

    // MARK: - Actions

    public func addAlarm() { edit(nil) }

    func edit(_ alarm: AlarmItem?) {
        editor = AlarmEditorViewModel(
            alarm: alarm, engine: engine, preferences: preferences, router: router, sounds: sounds, scanner: scanner
        )
    }

    func setEnabled(_ enabled: Bool, _ alarm: AlarmItem) async { await engine.setEnabled(enabled, id: alarm.id) }
    func delete(_ alarm: AlarmItem) async { await engine.delete(id: alarm.id) }

    func preview(_ alarm: AlarmItem) { router.rehearse(alarm) }

    func confirmAwake(_ check: WakeCheck) async { await engine.confirmAwake(alarmID: check.context.alarmID) }

    func requestAlarmPermission() async { await engine.requestAuthorization() }
    func allowBedtimeReminders() async { await engine.requestNotificationAuthorization() }
    func declineBedtimeReminders() { preferences.bedtimeReminders = false }
}
