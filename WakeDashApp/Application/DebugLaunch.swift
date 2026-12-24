#if DEBUG
import AlarmsFeature
import Foundation
import OnboardingFeature
import WakeDashCore

/// Debug-only launch arguments for screenshots and manual testing. Compiled out of Release builds.
///
///     -seedDemoData            insert sample alarms and wake-up history (once)
///     -demoAlarms              pretend alarms are allowed and scheduled; nothing rings
///     -startTab alarms|insights|settings
///     -screen editor|challenge|goodmorning|wake
///     -onboardingStep solved|alarm
///     -ringSoon                set a real one-time alarm for the next minute
enum DebugLaunch {
    private static let arguments = ProcessInfo.processInfo.arguments

    static var usesDemoAlarms: Bool { arguments.contains("-demoAlarms") }

    private static func value(after flag: String) -> String? {
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    static var startTab: AppTab? {
        switch value(after: "-startTab") {
        case "insights": .insights
        case "settings": .settings
        default: nil
        }
    }

    static var onboardingStep: OnboardingViewModel.Step {
        switch value(after: "-onboardingStep") {
        case "solved": .solved
        case "alarm": .firstAlarm
        default: .tryIt
        }
    }

    static func openScreen(in environment: AppEnvironment) {
        if arguments.contains("-ringSoon") {
            // At least 15 seconds away, so there is time to answer the permission prompt.
            let time = ClockTime.components(of: .now.addingTimeInterval(75))
            Task {
                await environment.engine.save(AlarmItem(
                    hour: time.hour, minute: time.minute, label: "Test", problemCount: 2, difficulty: .easy
                ))
            }
        }
        switch value(after: "-screen") {
        case "editor": environment.alarms.addAlarm()
        case "challenge": environment.router.presentPreview(.practice(environment.preferences.practiceDifficulty))
        case "goodmorning":
            environment.router.presentPreview(ChallengeConfig(problemCount: 0, difficulty: .easy, sound: .sunrise))
        case "wake":
            let alarm = environment.engine.alarms.first ?? AlarmItem()
            Task { await environment.engine.handleDismissal(WakeContext(alarm: alarm)) }
        default: break
        }
    }

    static func seedIfNeeded(alarms: any AlarmRepository, history: any WakeHistoryRepository) {
        guard arguments.contains("-seedDemoData") else { return }
        do {
            guard try alarms.alarms().isEmpty else { return }
            try alarms.save(AlarmItem(hour: 6, minute: 45, label: "Gym", weekdays: [2, 3, 4, 5, 6], toughLove: true))
            try alarms.save(AlarmItem(hour: 8, minute: 30, weekdays: [1, 7], problemCount: 2, difficulty: .easy))
            try alarms.save(AlarmItem(hour: 7, label: "Flight to Berlin", isEnabled: false, problemCount: 4, difficulty: .hard))

            let seconds: [Double] = [48, 41, 55, 39, 62, 44, 37, 51, 35, 33, 46, 31]
            for (offset, value) in seconds.enumerated() where offset != 5 {
                let day = Calendar.current.date(byAdding: .day, value: -offset, to: .now) ?? .now
                try history.add(WakeRecord(
                    date: day, solveSeconds: value, problemCount: 3, wrongAnswers: offset % 3, difficulty: .medium
                ))
            }
        } catch {
            assertionFailure("Could not seed demo data: \(error)")
        }
    }
}

/// Accepts everything and never rings, for screenshots without a permission prompt.
final class DemoAlarmSystem: AlarmSystem {
    private var ids: Set<UUID> = []

    var permission: AlarmPermission { .authorized }
    func requestAuthorization() async throws -> AlarmPermission { .authorized }
    func alarms() throws -> [SystemAlarm] { ids.map { SystemAlarm(id: $0) } }
    func schedule(id: UUID, context: WakeContext, trigger: AlarmTrigger) async throws { ids.insert(id) }
    func cancel(id: UUID) throws { ids.remove(id) }
    func stop(id: UUID) throws { ids.remove(id) }
    func updates() -> AsyncStream<[SystemAlarm]> { AsyncStream { $0.finish() } }
}
#endif
