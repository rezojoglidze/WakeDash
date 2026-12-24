import AppIntents
import WakeDashCore

/// **Skip once** in the widget.
///
/// Both targets need the type, but as a `LiveActivityIntent` it always runs in the app, where the engine is.
struct SkipOnceIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Skip the next ring"
    static let isDiscoverable = false

    @Parameter(title: "Alarm")
    var alarmID: String

    @Dependency
    private var engine: WakeEngine

    init() { alarmID = "" }

    init(alarmID: UUID) { self.alarmID = alarmID.uuidString }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) { await engine.skipNext(id: id) }
        return .result()
    }
}
