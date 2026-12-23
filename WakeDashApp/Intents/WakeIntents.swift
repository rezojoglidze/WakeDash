import AppIntents
import OSLog
import WakeDashCore

// Alarms that are already scheduled refer to these intents by type name and parameter name.
// Renaming either one breaks the buttons on those alarms.

/// Runs when the user taps the system **Stop** button on an alarm.
/// The alarm goes quiet, but unless the challenge is solved it rings again.
struct StopGuardIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop alarm"
    static let isDiscoverable = false

    @Parameter(title: "Context")
    var contextJSON: String

    @Dependency
    private var engine: WakeEngine

    init() {
        contextJSON = ""
    }

    init(context: WakeContext) {
        contextJSON = context.json
    }

    func perform() async throws -> some IntentResult {
        await engine.handleDismissal(json: contextJSON)
        return .result()
    }
}

/// Runs when the user taps **Solve to wake up** on the alarm. Opens the app straight to the challenge.
/// If they never finish it, the alarm comes back.
struct OpenChallengeIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Solve to wake up"
    static let isDiscoverable = false
    static let openAppWhenRun = true

    @Parameter(title: "Context")
    var contextJSON: String

    @Dependency
    private var engine: WakeEngine

    init() {
        contextJSON = ""
    }

    init(context: WakeContext) {
        contextJSON = context.json
    }

    func perform() async throws -> some IntentResult {
        await engine.handleDismissal(json: contextJSON)
        return .result()
    }
}

private extension WakeEngine {
    func handleDismissal(json: String) async {
        guard let context = WakeContext(json: json) else {
            Logger.wakedash("Intents").fault("Unreadable alarm context")
            return
        }
        await handleDismissal(context)
    }
}
