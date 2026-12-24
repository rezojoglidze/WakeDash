import Foundation
import Observation
import WakeDashCore

struct NextAlarm: Equatable {
    var alarm: AlarmItem
    var date: Date
    /// "9 hr, 4 min"
    var remaining: String
}

/// What the sea shows, from the most to the least urgent.
enum SeaState: Equatable {
    /// "Still up?" is waiting for an answer.
    case checking(WakeCheck)
    /// Alarms are set but iOS won't ring them.
    case frozen(Reason)
    case empty
    /// The next ring is one the user skipped.
    case dayOff(AlarmItem, Date)
    case next(NextAlarm)
    /// Every alarm is switched off.
    case calm

    enum Reason: Equatable {
        case notAsked
        case denied
        /// Allowed, but the system refused every alarm.
        case refused
    }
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
    @ObservationIgnored private let calendar: () -> Calendar

    public init(
        engine: WakeEngine, preferences: Preferences, router: AppRouter,
        sounds: any SoundPreviewing, scanner: any BarcodeScanning,
        calendar: @escaping () -> Calendar = { .autoupdatingCurrent }
    ) {
        self.engine = engine
        self.preferences = preferences
        self.router = router
        self.sounds = sounds
        self.scanner = scanner
        self.calendar = calendar
    }

    var alarms: [AlarmItem] { engine.alarms }
    var sleepGoal: String { preferences.sleepGoalHours.formatted(.number.locale(.app)) }

    /// Reminders are on by default but can't be delivered until notifications are allowed.
    var offersBedtimeReminders: Bool {
        preferences.bedtimeReminders
            && engine.notificationPermission == .notDetermined
            && engine.permission == .authorized
            && alarms.contains(where: \.isEnabled)
    }

    /// A check that has been announced but doesn't ask yet.
    func upcomingCheck(at now: Date) -> WakeCheck? { engine.wakeChecks.first { $0.asksAt > now } }

    /// When a wake-up check starts asking.
    var nextChange: Date? { engine.wakeChecks.map(\.asksAt).min() }

    func willNotRing(_ alarm: AlarmItem) -> Bool {
        alarm.isEnabled && engine.unscheduled.contains(alarm.id)
    }

    // MARK: - What the sea shows

    /// A skipped ring further away than this isn't what the user wants to know tonight.
    static let dayOffHorizon: TimeInterval = 36 * 3600

    func state(at now: Date) -> SeaState {
        if let check = engine.wakeChecks.first(where: { $0.asksAt <= now }) { return .checking(check) }
        if alarms.isEmpty { return .empty }
        guard alarms.contains(where: \.isEnabled) else { return .calm }
        switch engine.permission {
        case .denied: return .frozen(.denied)
        case .notDetermined: return .frozen(.notAsked)
        case .authorized: break
        }
        let next = nextAlarm(after: now)
        if let (alarm, date) = skipped(after: now), date.timeIntervalSince(now) < Self.dayOffHorizon,
           next.map({ date < $0.date }) ?? true {
            return .dayOff(alarm, date)
        }
        if let next { return .next(next) }
        // "Nothing will ring" would be reassuring and wrong.
        return .frozen(.refused)
    }

    /// The alarms below the surface: everything but the one the sky is about. Those that are on float above
    /// those that are off.
    func rows(for state: SeaState) -> (on: [AlarmItem], off: [AlarmItem]) {
        let shown: UUID? = switch state {
        case .next(let next): next.alarm.id
        case .dayOff(let alarm, _): alarm.id
        default: nil
        }
        let others = alarms.filter { $0.id != shown }
        return (others.filter(\.isEnabled), others.filter { !$0.isEnabled })
    }

    private func skipped(after now: Date) -> (alarm: AlarmItem, date: Date)? {
        alarms.filter(\.isEnabled)
            .compactMap { alarm in alarm.skippedFireDate(after: now, calendar: calendar()).map { (alarm, $0) } }
            .min { $0.1 < $1.1 }
    }

    /// The next alarm that will really ring: one the system refused doesn't count.
    func nextAlarm(after now: Date) -> NextAlarm? {
        let upcoming = alarms
            .filter { $0.isEnabled && !engine.unscheduled.contains($0.id) }
            .compactMap { alarm in alarm.nextFireDate(after: now, calendar: calendar()).map { (alarm: alarm, date: $0) } }
            .min { $0.date < $1.date }
        return upcoming.map {
            NextAlarm(alarm: $0.alarm, date: $0.date, remaining: Self.remaining($0.date.timeIntervalSince(now)))
        }
    }

    static func remaining(_ seconds: TimeInterval) -> String {
        guard seconds >= 60 else { return String(app: "less than a minute") }
        // Whole minutes, rounded up like a clock: 7:59:30 away reads "8 hr".
        let minutes = (seconds / 60).rounded(.up)
        return Duration.seconds(minutes * 60).formatted(
            .units(allowed: [.days, .hours, .minutes], width: .abbreviated, maximumUnitCount: 2).locale(.app)
        )
    }

    /// Whether at least the next ring of an alarm is left out.
    func isSkipping(_ alarm: AlarmItem, at now: Date) -> Bool {
        alarm.isEnabled && alarm.skippedFireDate(after: now, calendar: calendar()) != nil
    }

    /// When a paused alarm rings again, as a weekday or a date.
    func returnDay(of alarm: AlarmItem, after now: Date) -> String? {
        guard let date = alarm.nextFireDate(after: now, calendar: calendar()) else { return nil }
        let isSoon = date.timeIntervalSince(now) < 6 * 86_400
        let style = isSoon ? Date.FormatStyle.dateTime.weekday(.wide) : .dateTime.month(.wide).day()
        return date.formatted(style.locale(.app))
    }

    // MARK: - Actions

    public func addAlarm() { edit(nil) }

    /// A new alarm at a time picked right from the empty sea.
    func addAlarm(hour: Int, minute: Int) { edit(AlarmItem(hour: hour, minute: minute), isNew: true) }

    func edit(_ alarm: AlarmItem?, isNew: Bool = false) {
        editor = AlarmEditorViewModel(
            alarm: alarm, isNew: isNew || alarm == nil, engine: engine, preferences: preferences, router: router,
            sounds: sounds, scanner: scanner
        )
    }

    func closeEditor() {
        editor?.stopSound()
        editor = nil
    }

    func setEnabled(_ enabled: Bool, _ alarm: AlarmItem) async { await engine.setEnabled(enabled, id: alarm.id) }
    func delete(_ alarm: AlarmItem) async { await engine.delete(id: alarm.id) }
    func skipNext(_ alarm: AlarmItem) async { await engine.skipNext(id: alarm.id) }
    func resume(_ alarm: AlarmItem) async { await engine.pause(id: alarm.id, until: nil) }
    func rehearse(_ alarm: AlarmItem) { router.rehearse(alarm) }

    func confirmAwake(_ check: WakeCheck) async { await engine.confirmAwake(alarmID: check.context.alarmID) }

    func requestAlarmPermission() async { await engine.requestAuthorization() }
    func allowBedtimeReminders() async { await engine.requestNotificationAuthorization() }
    func declineBedtimeReminders() { preferences.bedtimeReminders = false }

    func openRaft() { router.place = .raft }
    func openSettings() { router.place = .settings }
}
