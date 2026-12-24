import Foundation
import Observation
import WakeDashCore

/// One math question at a time, typed on the number pad.
@MainActor
@Observable
final class MathMission {
    static let maxDigits = 5

    private(set) var problem: MathProblem
    private(set) var input = ""

    @ObservationIgnored private let difficulty: Difficulty
    @ObservationIgnored private var generator: any RandomNumberGenerator

    init(difficulty: Difficulty, generator: any RandomNumberGenerator) {
        self.difficulty = difficulty
        var generator = generator
        problem = MathProblem.make(difficulty: difficulty, using: &generator)
        self.generator = generator
    }

    var canSubmit: Bool { !input.isEmpty }

    func tap(digit: Int) {
        guard input.count < Self.maxDigits, (0...9).contains(digit) else { return }
        // Avoid leading zeros like "007".
        if input == "0" { input = "" }
        input.append(String(digit))
    }

    func deleteLast() {
        if !input.isEmpty { input.removeLast() }
    }

    /// Whether the answer is right, or `nil` if there is none. Either way the next question is a new one, so
    /// trying numbers doesn't help.
    func submit() -> Bool? {
        guard let value = Int(input) else { return nil }
        let isCorrect = value == problem.answer
        next()
        return isCorrect
    }

    func next() {
        input = ""
        problem = MathProblem.make(difficulty: difficulty, avoiding: problem, using: &generator)
    }
}
