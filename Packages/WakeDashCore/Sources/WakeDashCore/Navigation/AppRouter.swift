import Foundation
import Observation

/// What the ringing screen of a rehearsal shows.
public struct RingPreview: Equatable, Sendable {
    public var hour: Int
    public var minute: Int
    public var label: String
    /// When it would ring again after being stopped.
    public var reRingMinutes: Int

    public init(hour: Int, minute: Int, label: String, reRingMinutes: Int) {
        self.hour = hour
        self.minute = minute
        self.label = label
        self.reRingMinutes = reRingMinutes
    }
}

public enum ChallengeMode: Equatable, Sendable {
    /// A real wake-up: recorded, and it cancels the re-rings.
    case wake
    /// The mission alone, silent. Nothing is recorded.
    case practice
    /// An alarm from ring to finish, with its sound. Nothing is scheduled or recorded.
    case rehearsal(RingPreview)
}

public struct ChallengeConfig: Hashable, Sendable {
    public var mission: Mission
    public var barcode: Barcode?
    public var acceptsAnyCode: Bool
    public var problemCount: Int
    public var difficulty: Difficulty
    public var sound: AlarmSound
    public var isWakeCheck: Bool

    public init(
        mission: Mission = .math,
        barcode: Barcode? = nil,
        acceptsAnyCode: Bool = false,
        problemCount: Int,
        difficulty: Difficulty,
        sound: AlarmSound = .sunrise,
        isWakeCheck: Bool = false
    ) {
        self.mission = mission
        self.barcode = barcode
        self.acceptsAnyCode = acceptsAnyCode
        self.problemCount = problemCount
        self.difficulty = difficulty
        self.sound = sound
        self.isWakeCheck = isWakeCheck
    }

    public init(context: WakeContext) {
        self.init(
            mission: context.mission,
            barcode: context.barcode,
            acceptsAnyCode: context.acceptsAnyCode,
            problemCount: context.problemCount,
            difficulty: context.difficulty,
            sound: context.sound,
            isWakeCheck: context.kind == .stayAwake
        )
    }

    public static func practice(_ mission: Mission = .math, _ difficulty: Difficulty) -> ChallengeConfig {
        ChallengeConfig(mission: mission, problemCount: 3, difficulty: difficulty)
    }
}

public struct ChallengeRequest: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let config: ChallengeConfig
    public let mode: ChallengeMode
    /// The wake-up being solved; `nil` unless it is a real one.
    public let session: WakeSession?

    public init(config: ChallengeConfig, mode: ChallengeMode, session: WakeSession? = nil) {
        self.config = config
        self.mode = mode
        self.session = session
    }
}

/// A screen that opens from the sea.
public enum AppPlace: String, Identifiable, Sendable {
    case raft
    case settings

    public var id: String { rawValue }
}

/// App-wide navigation state.
@MainActor
@Observable
public final class AppRouter {
    public var challenge: ChallengeRequest?
    /// Features can't show each other, so they ask here.
    public var place: AppPlace?

    public init() {}

    /// Shows the mission of an unsolved session. A real wake-up always wins over a practice run,
    /// and a new episode replaces a finished one that is still on screen.
    public func presentWake(_ session: WakeSession) {
        let config = ChallengeConfig(context: session.context)
        if let challenge, challenge.mode == .wake, challenge.session?.id == session.id, challenge.config == config {
            return
        }
        challenge = ChallengeRequest(config: config, mode: .wake, session: session)
    }

    public func practice(_ config: ChallengeConfig) {
        guard challenge == nil else { return }
        challenge = ChallengeRequest(config: config, mode: .practice)
    }

    /// Lets the user live through an alarm as it is set up right now.
    public func rehearse(_ alarm: AlarmItem) {
        guard challenge == nil else { return }
        let context = WakeContext(alarm: alarm)
        challenge = ChallengeRequest(
            config: ChallengeConfig(context: context),
            mode: .rehearsal(RingPreview(
                hour: alarm.hour, minute: alarm.minute, label: alarm.label,
                reRingMinutes: Int(context.reRingInterval / 60)
            ))
        )
    }

    public func close(_ id: UUID) {
        if challenge?.id == id { challenge = nil }
    }
}
