import Foundation
import Observation
import WakeDashCore

/// First launch: meet Pebble, and leave with an alarm set.
///
/// Permission is requested only when the user asks for an alarm, because that is when it makes sense and
/// iOS shows the prompt once.
@MainActor
@Observable
public final class OnboardingViewModel {
    enum Rhythm: CaseIterable, Identifiable {
        case weekdays
        case everyDay
        case once

        var id: Self { self }

        var title: LocalizedStringResource {
            switch self {
            case .weekdays: "Weekdays"
            case .everyDay: "Every day"
            case .once: "Once"
            }
        }

        var days: [Int] {
            switch self {
            case .weekdays: [2, 3, 4, 5, 6]
            case .everyDay: Array(1...7)
            case .once: []
            }
        }
    }

    private(set) var isSaving = false
    var time = ClockTime.date(hour: 7, minute: 0)
    var rhythm = Rhythm.weekdays

    @ObservationIgnored private let engine: WakeEngine
    @ObservationIgnored private let preferences: Preferences

    public init(engine: WakeEngine, preferences: Preferences) {
        self.engine = engine
        self.preferences = preferences
    }

    var bedtime: String {
        let parts = ClockTime.components(of: time)
        let bedtime = BedtimePlanner.bedtime(
            alarmHour: parts.hour, alarmMinute: parts.minute, sleepHours: preferences.sleepGoalHours
        )
        return ClockTime.formatted(hour: bedtime.hour, minute: bedtime.minute)
    }

    var formattedTime: String { time.formatted(date: .omitted, time: .shortened) }
    var sleepGoal: String { preferences.sleepGoalHours.formatted() }

    func skip() { preferences.hasOnboarded = true }

    /// Finishes whatever the user answers to the prompt; the sea explains a refusal by freezing.
    func setAlarm() async {
        guard !isSaving else { return }
        isSaving = true
        let parts = ClockTime.components(of: time)
        await engine.save(AlarmItem(hour: parts.hour, minute: parts.minute, weekdays: rhythm.days))
        isSaving = false
        preferences.hasOnboarded = true
    }
}
