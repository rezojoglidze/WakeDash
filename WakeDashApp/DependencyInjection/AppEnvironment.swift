import AlarmsFeature
import AppIntents
import ChallengeFeature
import Foundation
import InsightsFeature
import OnboardingFeature
import OSLog
import SettingsFeature
import WakeDashCore
import WakeDashDesignSystem
import WakeDashServices

/// The composition root: creates every service once and wires them into the engine and view models.
/// Nothing else constructs live services.
final class AppEnvironment {
    let preferences: Preferences
    let router: AppRouter
    let engine: WakeEngine
    let alarms: AlarmsViewModel
    let insights: InsightsViewModel
    let settings: SettingsViewModel
    let onboarding: OnboardingViewModel
    let challengeWindow: ChallengeWindow

    init() {
        let preferences = Preferences()
        let router = AppRouter()
        let (store, isTemporary) = Self.makeStore()
        #if DEBUG
        DebugLaunch.seedIfNeeded(alarms: store, history: store)
        #endif
        let notifications = NotificationService()
        let scanner = Self.makeScanner()
        let engine = WakeEngine(
            system: Self.makeAlarmSystem(),
            repository: store,
            history: store,
            store: UserDefaultsWakeStateStore(),
            reminders: notifications,
            preferences: preferences,
            router: router,
            storageIsTemporary: isTemporary
        )
        if isTemporary { engine.issue = .loading }
        notifications.onAwake = { alarmID in await engine.confirmAwake(alarmID: alarmID) }
        // Intents can run before any window exists, right after the app is launched in the background.
        AppDependencyManager.shared.add(dependency: engine)

        self.preferences = preferences
        self.router = router
        self.engine = engine
        alarms = AlarmsViewModel(
            engine: engine, preferences: preferences, router: router, sounds: SoundPreviewPlayer(), scanner: scanner
        )
        insights = InsightsViewModel(engine: engine)
        settings = SettingsViewModel(
            engine: engine,
            preferences: preferences,
            router: router,
            version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        )
        #if DEBUG
        onboarding = OnboardingViewModel(engine: engine, preferences: preferences, step: DebugLaunch.onboardingStep)
        #else
        onboarding = OnboardingViewModel(engine: engine, preferences: preferences)
        #endif
        let sound = ChallengeSoundPlayer()
        challengeWindow = ChallengeWindow { request in
            ChallengeView(model: ChallengeViewModel(request: request, engine: engine, sound: sound, scanner: scanner)) {
                router.close(request.id)
            }
        }
    }

    /// Falls back to memory if the database can't be opened, so alarms still work until the next launch.
    private static func makeStore() -> (SwiftDataStore, isTemporary: Bool) {
        do {
            return (try SwiftDataStore(), false)
        } catch {
            Logger.wakedash("App").fault("Could not open the database: \(error.localizedDescription)")
        }
        do {
            return (try SwiftDataStore(inMemory: true), true)
        } catch {
            fatalError("SwiftData can't create even an in-memory store: \(error)")
        }
    }

    private static func makeScanner() -> any BarcodeScanning {
        #if DEBUG
        if let camera = DebugLaunch.demoCamera { return camera }
        #endif
        return CameraBarcodeScanner()
    }

    private static func makeAlarmSystem() -> any AlarmSystem {
        #if DEBUG
        if DebugLaunch.usesDemoAlarms { return DemoAlarmSystem() }
        #endif
        return AlarmKitService(
            tint: Palette.alarmAlert,
            stopIntent: { StopGuardIntent(context: $0) },
            solveIntent: { OpenChallengeIntent(context: $0) }
        )
    }
}
