import Foundation
import Observation
import WakeDashCore

/// One sum at a time, stacked from stones or typed on keys.
@MainActor
@Observable
final class MathMission {
    static let maxDigits = 5
    static let stones = [50, 10, 1]
    /// Enough for every answer the generator can produce, and still a pile that fits on the screen.
    static let maxStones = 20

    private(set) var problem: MathProblem
    private(set) var input = ""
    /// The pile, heaviest first.
    private(set) var pile: [Int] = []

    @ObservationIgnored private let difficulty: Difficulty
    @ObservationIgnored private var generator: any RandomNumberGenerator

    init(difficulty: Difficulty, generator: any RandomNumberGenerator) {
        self.difficulty = difficulty
        var generator = generator
        problem = MathProblem.make(difficulty: difficulty, using: &generator)
        self.generator = generator
    }

    var canSubmit: Bool { answer != nil }

    /// What the user has put together so far, either way.
    var answer: Int? { pile.isEmpty ? Int(input) : pile.reduce(0, +) }

    func add(stone: Int) {
        guard pile.count < Self.maxStones, Self.stones.contains(stone) else { return }
        input = ""
        pile.append(stone)
        pile.sort(by: >)
    }

    func takeStone() {
        if !pile.isEmpty { pile.removeLast() }
    }

    func clear() {
        input = ""
        pile = []
    }

    func tap(digit: Int) {
        guard input.count < Self.maxDigits, (0...9).contains(digit) else { return }
        pile = []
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
        guard let answer else { return nil }
        let isCorrect = answer == problem.answer
        next()
        return isCorrect
    }

    func next() {
        clear()
        problem = MathProblem.make(difficulty: difficulty, avoiding: problem, using: &generator)
    }
}
