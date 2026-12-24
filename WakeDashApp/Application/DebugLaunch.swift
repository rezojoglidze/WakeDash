#if DEBUG
import AlarmsFeature
import Foundation
import OnboardingFeature
import QuartzCore
import WakeDashCore

/// Debug-only launch arguments for screenshots and manual testing. Compiled out of Release builds.
///
///     -seedDemoData            insert sample alarms and wake-up history (once)
///     -demoAlarms              pretend alarms are allowed and scheduled; nothing rings
///     -startTab alarms|insights|settings
///     -demoCamera [code]       a camera that sees nothing, or this code after two seconds
///     -screen editor|math|memory|barcode|goodmorning|preview|wake|check
///     -onboardingStep solved|alarm
///     -ringSoon                set a real one-time alarm with tough love for the next minute
enum DebugLaunch {
    private static let arguments = ProcessInfo.processInfo.arguments

    static var usesDemoAlarms: Bool { arguments.contains("-demoAlarms") }

    private static func value(after flag: String) -> String? {
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1),
              !arguments[index + 1].hasPrefix("-") else { return nil }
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
                    hour: time.hour, minute: time.minute, label: "Test", problemCount: 2, difficulty: .easy,
                    toughLove: true
                ))
            }
        }
        let demo = AlarmItem(hour: 6, minute: 45, label: "Gym", difficulty: .easy)
        let code = Barcode(payload: "4006381333931", name: "Toothpaste")
        func practice(_ mission: Mission) {
            environment.router.practice(ChallengeConfig(
                mission: mission, barcode: code, problemCount: 3, difficulty: environment.preferences.practiceDifficulty
            ))
        }
        switch value(after: "-screen") {
        case "editor": environment.alarms.addAlarm()
        case "math": practice(.math)
        case "memory": practice(.memory)
        case "barcode": practice(.barcode)
        case "goodmorning": environment.router.practice(ChallengeConfig(problemCount: 0, difficulty: .easy))
        case "preview": environment.router.rehearse(demo)
        case "wake":
            let alarm = environment.engine.alarms.first ?? demo
            Task { await environment.engine.handleDismissal(WakeContext(alarm: alarm)) }
        default: break
        }
    }

    static var demoCamera: (any BarcodeScanning)? {
        arguments.contains("-demoCamera") ? DemoCamera(code: value(after: "-demoCamera")) : nil
    }

    static func seedIfNeeded(alarms: any AlarmRepository, history: any WakeHistoryRepository) {
        guard arguments.contains("-seedDemoData") else { return }
        do {
            guard try alarms.alarms().isEmpty else { return }
            try alarms.save(AlarmItem(hour: 6, minute: 45, label: "Gym", weekdays: [2, 3, 4, 5, 6], toughLove: true))
            try alarms.save(AlarmItem(hour: 8, minute: 30, weekdays: [1, 7], mission: .barcode, barcode: Barcode(payload: "1", name: "Toothpaste")))
            try alarms.save(AlarmItem(hour: 7, label: "Flight to Berlin", isEnabled: false, mission: .memory, problemCount: 4))

            let morning = Calendar.current.startOfDay(for: .now).addingTimeInterval(6.8 * 3600)
            let secondsToGetUp: [Double] = [62, 71, 55, 80, 66, 0, 74, 140, 118, 155, 96, 171, 133]
            for (offset, seconds) in secondsToGetUp.enumerated() where seconds > 0 {
                let ring = Calendar.current.date(byAdding: .day, value: -offset, to: morning) ?? morning
                let rang = min(ring.addingTimeInterval(Double(offset * 7 % 5) * 300), Date.now.addingTimeInterval(-300))
                try history.save(WakeRecord(
                    date: rang.addingTimeInterval(seconds), rangAt: rang, solveSeconds: seconds * 0.6,
                    mission: offset % 4 == 1 ? .barcode : offset % 4 == 3 ? .memory : .math,
                    problemCount: 3, wrongAnswers: offset % 3, difficulty: .medium,
                    reRings: seconds > 130 ? 1 : 0, wakeCheck: offset == 9 ? .alarmNeeded : .confirmed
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
    func updates() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

/// Stands in for the camera, which simulators don't have.
final class DemoCamera: BarcodeScanning {
    private let code: String?
    private var continuation: AsyncStream<String>.Continuation?

    init(code: String?) { self.code = code }

    var permission: CameraPermission { .authorized }
    func requestPermission() async -> CameraPermission { .authorized }
    var previewLayer: CALayer? { nil }
    var hasTorch: Bool { true }
    func setTorch(_ isOn: Bool) {}

    func start() async throws -> AsyncStream<String> {
        let (stream, continuation) = AsyncStream<String>.makeStream()
        self.continuation = continuation
        if let code {
            Task {
                try? await Task.sleep(for: .seconds(2))
                continuation.yield(code)
            }
        }
        return stream
    }

    func stop() { continuation?.finish() }
}
#endif
