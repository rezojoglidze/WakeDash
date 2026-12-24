import Foundation
import Observation
import WakeDashCore

/// First launch: feel the idea in one tap, then leave with an alarm set.
///
/// Permission is requested only when the user asks for an alarm, because that is when it makes sense and
/// iOS shows the prompt once.
@MainActor
@Observable
public final class OnboardingViewModel {
    public enum Step: Equatable, Sendable {
        case tryIt
        case solved
        case firstAlarm
    }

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

    let demo = MathProblem(text: "7 + 5", answer: 12)
    let choices = [10, 12, 14]

    private(set) var step: Step
    private(set) var wrongTick = 0
    private(set) var isSaving = false
    var time = ClockTime.date(hour: 7, minute: 0)
    var rhythm = Rhythm.weekdays

    @ObservationIgnored private let engine: WakeEngine
    @ObservationIgnored private let preferences: Preferences

    public init(engine: WakeEngine, preferences: Preferences, step: Step = .tryIt) {
        self.engine = engine
        self.preferences = preferences
        self.step = step
    }

    /// The three steps, as the dash along the horizon.
    var progress: Double {
        switch step {
        case .tryIt: 0.12
        case .solved: 0.6
        case .firstAlarm: 1
        }
    }

    /// The first right answer turns night into day, which is what the app is about.
    public var isMorning: Bool { step != .tryIt }

    /// Highest right after the first answer, then lower to leave room for choosing a time.
    var sunrise: Double {
        switch step {
        case .tryIt: 0.1
        case .solved: 0.85
        case .firstAlarm: 0.35
        }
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

    func answer(_ value: Int) {
        guard step == .tryIt else { return }
        if value == demo.answer { step = .solved } else { wrongTick += 1 }
    }

    func chooseTime() { step = .firstAlarm }

    func skip() { preferences.hasOnboarded = true }

    /// Finishes whatever the user answers to the prompt; the alarm list explains a refusal.
    func setAlarm() async {
        guard !isSaving else { return }
        isSaving = true
        let parts = ClockTime.components(of: time)
        await engine.save(AlarmItem(hour: parts.hour, minute: parts.minute, weekdays: rhythm.days))
        isSaving = false
        preferences.hasOnboarded = true
    }
}
