import Testing
import WakeDashCore
import WakeDashTestSupport
@testable import SettingsFeature

@MainActor
struct SettingsViewModelTests {
    private let env = TestEnvironment(alarms: [AlarmItem(hour: 7, weekdays: [2])])

    private var model: SettingsViewModel {
        SettingsViewModel(engine: env.engine, preferences: env.preferences, router: env.router, version: "1.0")
    }

    @Test
    func turningRemindersOnAsksForPermissionAndSchedules() async {
        env.preferences.bedtimeReminders = false
        model.bedtimeReminders = true
        await model.bedtimeRemindersChanged()
        #expect(env.reminders.prompts == 1)
        #expect(env.reminders.scheduled.count == 1)
    }

    @Test
    func deniedNotificationsAreExplained() async {
        env.reminders.current = .denied
        await env.engine.refresh()
        #expect(model.remindersAreBlocked)
    }

    @Test
    func practiceOpensAPreviewAtTheChosenLevel() {
        model.practiceDifficulty = .easy
        model.practiceMission = .memory
        model.practice()
        #expect(env.router.challenge?.mode == .practice)
        #expect(env.router.challenge?.config.mission == .memory)
        #expect(env.router.challenge?.config.difficulty == .easy)
    }
}
