import Foundation
import Observation
import WakeDashCore
import WakeDashDesignSystem

@MainActor
@Observable
public final class SettingsViewModel {
    let version: String

    @ObservationIgnored private let engine: WakeEngine
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let router: AppRouter

    public init(engine: WakeEngine, preferences: Preferences, router: AppRouter, version: String) {
        self.engine = engine
        self.preferences = preferences
        self.router = router
        self.version = version
    }

    var appearance: AppearanceMode {
        get { preferences.appearance }
        set { preferences.appearance = newValue }
    }

    var language: AppLanguage {
        get { preferences.language }
        set { preferences.language = newValue }
    }

    var place: SeaPlace {
        get { SeaPlace(rawValue: preferences.seaPlace) ?? .bay }
        set { preferences.seaPlace = newValue.rawValue }
    }

    var usesNumberKeys: Bool {
        get { preferences.usesNumberKeys }
        set { preferences.usesNumberKeys = newValue }
    }

    var sleepGoal: Double {
        get { preferences.sleepGoalHours }
        set { preferences.sleepGoalHours = newValue }
    }

    var bedtimeReminders: Bool {
        get { preferences.bedtimeReminders }
        set { preferences.bedtimeReminders = newValue }
    }

    var practiceMission: Mission {
        get { preferences.practiceMission }
        set { preferences.practiceMission = newValue }
    }

    var practiceDifficulty: Difficulty {
        get { preferences.practiceDifficulty }
        set { preferences.practiceDifficulty = newValue }
    }

    var permission: AlarmPermission { engine.permission }
    var remindersAreBlocked: Bool { bedtimeReminders && engine.notificationPermission == .denied }

    func sleepGoalChanged() async { await engine.refreshReminders() }

    func bedtimeRemindersChanged() async {
        if bedtimeReminders {
            await engine.requestNotificationAuthorization()
        } else {
            await engine.refreshReminders()
        }
    }

    /// What iOS shows for WakeDash was written in the old language: alarms, reminders and widgets.
    func languageChanged() async { await engine.refresh() }

    func requestAlarmPermission() async { await engine.requestAuthorization() }
    func practice() { router.practice(.practice(practiceMission, practiceDifficulty)) }
}
