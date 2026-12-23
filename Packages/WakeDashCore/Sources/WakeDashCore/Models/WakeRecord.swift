import Foundation

/// One successful wake-up: the user solved the challenge.
public struct WakeRecord: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var date: Date
    /// Seconds from starting the challenge to solving the last problem.
    public var solveSeconds: Double
    public var problemCount: Int
    public var wrongAnswers: Int
    public var difficulty: Difficulty

    public init(
        id: UUID = UUID(),
        date: Date,
        solveSeconds: Double,
        problemCount: Int,
        wrongAnswers: Int,
        difficulty: Difficulty
    ) {
        self.id = id
        self.date = date
        self.solveSeconds = solveSeconds
        self.problemCount = problemCount
        self.wrongAnswers = wrongAnswers
        self.difficulty = difficulty
    }
}
