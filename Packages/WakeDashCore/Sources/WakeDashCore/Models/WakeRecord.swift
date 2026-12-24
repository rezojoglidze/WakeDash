import Foundation

/// How a wake-up ended.
public enum WakeOutcome: String, Codable, Sendable {
    case solved
    /// Stopped with the emergency button. Kept in the history, but it isn't a wake-up.
    case emergency
}

public enum WakeCheckResult: String, Codable, Sendable {
    /// The user confirmed in time.
    case confirmed
    /// The follow-up alarm had to ring.
    case alarmNeeded
}

extension [WakeRecord] {
    /// The mornings that count: the mission was finished.
    public var wakeUps: [WakeRecord] { filter { $0.outcome == .solved } }
}

/// What actually happened one morning.
public struct WakeRecord: Identifiable, Equatable, Sendable {
    public var id: UUID
    /// When the mission was finished.
    public var date: Date
    /// When the alarm was first answered. `nil` for history from before it was recorded.
    public var rangAt: Date?
    /// Seconds from starting the mission to finishing it.
    public var solveSeconds: Double
    public var mission: Mission
    public var problemCount: Int
    public var wrongAnswers: Int
    public var difficulty: Difficulty
    /// How often the alarm had to ring again.
    public var reRings: Int
    public var outcome: WakeOutcome
    public var wakeCheck: WakeCheckResult?

    public init(
        id: UUID = UUID(),
        date: Date,
        rangAt: Date? = nil,
        solveSeconds: Double,
        mission: Mission = .math,
        problemCount: Int,
        wrongAnswers: Int,
        difficulty: Difficulty,
        reRings: Int = 0,
        outcome: WakeOutcome = .solved,
        wakeCheck: WakeCheckResult? = nil
    ) {
        self.id = id
        self.date = date
        self.rangAt = rangAt
        self.solveSeconds = solveSeconds
        self.mission = mission
        self.problemCount = problemCount
        self.wrongAnswers = wrongAnswers
        self.difficulty = difficulty
        self.reRings = reRings
        self.outcome = outcome
        self.wakeCheck = wakeCheck
    }

    /// Seconds from the first ring to being up, or `nil` if the ring wasn't recorded.
    public var secondsToGetUp: Double? {
        rangAt.map { max(date.timeIntervalSince($0), 0) }
    }
}
