import Foundation
import Testing
import WakeDashCore
import WakeDashTestSupport
@testable import AlarmsFeature

@MainActor
struct AlarmsFeatureTests {
    private func makeModel(_ env: TestEnvironment) -> AlarmsViewModel {
        AlarmsViewModel(engine: env.engine, preferences: env.preferences, router: env.router)
    }

    @Test
    func draftRoundTripsAnAlarm() {
        let alarm = AlarmItem(
            hour: 6, minute: 45, label: "Run", weekdays: [2, 4], problemCount: 4, difficulty: .hard, sound: .pulse
        )
        #expect(AlarmDraft(alarm: alarm).alarm == alarm)
    }

    @Test
    func savingADraftSwitchesTheAlarmOnAndTrimsTheLabel() {
        var draft = AlarmDraft(alarm: AlarmItem(isEnabled: false))
        draft.label = "  Gym \n"
        #expect(draft.alarm.isEnabled)
        #expect(draft.alarm.label == "Gym")
        #expect(draft.alarm.id == draft.original.id)
    }

    @Test
    func theNextAlarmIsNeverOneThatCannotRing() async {
        let early = AlarmItem(hour: 7, weekdays: Array(1...7)), late = AlarmItem(hour: 9, weekdays: Array(1...7))
        let env = TestEnvironment(alarms: [early, late])
        env.system.schedulingFailures = 1
        await env.engine.refresh()
        let model = makeModel(env)
        #expect(model.willNotRing(early))
        #expect(model.nextAlarm(after: env.now)?.alarm.id == late.id)
    }

    @Test
    func neverClaimsAlarmsAreOffWhenTheyAreOnlyBlocked() async {
        let env = TestEnvironment(alarms: [AlarmItem(hour: 7, weekdays: [2])], permission: .denied)
        await env.engine.refresh()
        #expect(!makeModel(env).showsNextAlarm)
        #expect(makeModel(TestEnvironment()).showsNextAlarm)
    }

    @Test
    func countdownRoundsUpToWholeMinutes() {
        #expect(AlarmsViewModel.countdown(30) == "in less than a minute")
        #expect(AlarmsViewModel.countdown(7 * 3600 - 20) == "in 7 hr")
        #expect(AlarmsViewModel.countdown(7 * 3600 + 12 * 60) == "in 7 hr, 12 min")
    }

    @Test
    func theBedtimeOfferAppearsOnlyWhileItCanHelp() async {
        let env = TestEnvironment(alarms: [AlarmItem(hour: 7, weekdays: [2])])
        await env.engine.refresh()
        let model = makeModel(env)
        #expect(model.offersBedtimeReminders)
        await model.allowBedtimeReminders()
        #expect(!model.offersBedtimeReminders)
        #expect(env.reminders.scheduled.count == 1)
    }

    @Test
    func decliningTheOfferTurnsRemindersOff() async {
        let env = TestEnvironment(alarms: [AlarmItem(hour: 7, weekdays: [2])])
        await env.engine.refresh()
        let model = makeModel(env)
        model.declineBedtimeReminders()
        #expect(!model.offersBedtimeReminders)
        #expect(!env.preferences.bedtimeReminders)
        #expect(env.reminders.prompts == 0)
    }

    @Test
    func editorPreviewsWhatToughLoveWillAsk() {
        let env = TestEnvironment()
        let model = makeModel(env)
        model.addAlarm()
        let editor = model.editor
        editor?.draft.difficulty = .easy
        editor?.draft.toughLove = true
        #expect(editor?.example == Difficulty.medium.example)
        editor?.tryChallenge()
        #expect(env.router.challenge?.config.difficulty == .medium)
        #expect(env.router.challenge?.mode == .preview)
    }
}
