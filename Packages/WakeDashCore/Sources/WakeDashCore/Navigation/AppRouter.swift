import Foundation
import Observation

/// What the challenge screen should do when it finishes.
public enum ChallengeMode: Equatable, Sendable {
    /// A real wake-up: records stats and cancels re-rings.
    case wake
    /// A practice run from the editor or settings: nothing is recorded.
    case preview
}

public struct ChallengeConfig: Hashable, Sendable {
    public var problemCount: Int
    public var difficulty: Difficulty
    public var sound: AlarmSound
    public var isStayAwakeCheck: Bool

    public init(problemCount: Int, difficulty: Difficulty, sound: AlarmSound, isStayAwakeCheck: Bool = false) {
        self.problemCount = problemCount
        self.difficulty = difficulty
        self.sound = sound
        self.isStayAwakeCheck = isStayAwakeCheck
    }

    public init(context: WakeContext) {
        self.init(
            problemCount: context.problemCount,
            difficulty: context.difficulty,
            sound: context.sound,
            isStayAwakeCheck: context.kind == .stayAwake
        )
    }

    public static func practice(_ difficulty: Difficulty) -> ChallengeConfig {
        ChallengeConfig(problemCount: 3, difficulty: difficulty, sound: .sunrise)
    }
}

public struct ChallengeRequest: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let config: ChallengeConfig
    public let mode: ChallengeMode
    /// The wake-up episode being solved; `nil` for practice runs.
    public let episode: UUID?

    public init(config: ChallengeConfig, mode: ChallengeMode, episode: UUID? = nil) {
        self.config = config
        self.mode = mode
        self.episode = episode
    }
}

/// App-wide navigation state.
@MainActor
@Observable
public final class AppRouter {
    public var challenge: ChallengeRequest?

    public init() {}

    /// Shows the challenge for an unsolved session. A real wake-up always wins over a practice run,
    /// and a new episode replaces a finished one that is still on screen.
    public func presentWake(_ session: WakeSession) {
        let config = ChallengeConfig(context: session.context)
        if let challenge, challenge.mode == .wake, challenge.episode == session.id, challenge.config == config {
            return
        }
        challenge = ChallengeRequest(config: config, mode: .wake, episode: session.id)
    }

    public func presentPreview(_ config: ChallengeConfig) {
        guard challenge == nil else { return }
        challenge = ChallengeRequest(config: config, mode: .preview)
    }

    public func close(_ id: UUID) {
        if challenge?.id == id { challenge = nil }
    }
}
