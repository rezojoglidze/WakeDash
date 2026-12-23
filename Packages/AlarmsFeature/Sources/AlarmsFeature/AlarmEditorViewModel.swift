import Foundation
import Observation
import WakeDashCore

@MainActor
@Observable
final class AlarmEditorViewModel: Identifiable {
    let isNew: Bool
    var draft: AlarmDraft

    @ObservationIgnored private let engine: WakeEngine
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let router: AppRouter

    init(alarm: AlarmItem?, engine: WakeEngine, preferences: Preferences, router: AppRouter) {
        isNew = alarm == nil
        draft = AlarmDraft(alarm: alarm ?? AlarmItem())
        self.engine = engine
        self.preferences = preferences
        self.router = router
    }

    var bedtime: String {
        let alarm = draft.alarm
        let bedtime = BedtimePlanner.bedtime(
            alarmHour: alarm.hour, alarmMinute: alarm.minute, sleepHours: preferences.sleepGoalHours
        )
        return ClockTime.formatted(hour: bedtime.hour, minute: bedtime.minute)
    }

    var sleepGoal: String { preferences.sleepGoalHours.formatted() }

    /// What the alarm will really ask, after tough love raises it.
    var example: String { draft.alarm.effectiveDifficulty.example }

    func tryChallenge() {
        router.presentPreview(ChallengeConfig(context: WakeContext(alarm: draft.alarm)))
    }

    func save() async { await engine.save(draft.alarm) }
    func delete() async { await engine.delete(id: draft.original.id) }
}
