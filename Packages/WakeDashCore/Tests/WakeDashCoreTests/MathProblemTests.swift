import Foundation
import Testing
import WakeDashCore

struct MathProblemTests {
    @Test(arguments: Difficulty.allCases)
    func answersAreAlwaysPositiveIntegers(difficulty: Difficulty) {
        var generator = SeededGenerator(seed: 42)
        for _ in 0..<2_000 {
            let problem = MathProblem.make(difficulty: difficulty, using: &generator)
            #expect(problem.answer > 0, "\(problem.text) = \(problem.answer)")
        }
    }

    @Test
    func answersMatchTheDisplayedExpression() {
        var generator = SeededGenerator(seed: 7)
        for difficulty in Difficulty.allCases {
            for _ in 0..<500 {
                let problem = MathProblem.make(difficulty: difficulty, using: &generator)
                #expect(evaluate(problem.text) == problem.answer, "\(problem.text) should equal \(problem.answer)")
            }
        }
    }

    @Test
    func easyUsesOnlySingleDigits() {
        var generator = SeededGenerator(seed: 3)
        for _ in 0..<1_000 {
            let problem = MathProblem.make(difficulty: .easy, using: &generator)
            let numbers = problem.text.split(separator: " ").compactMap { Int($0) }
            #expect(numbers.count == 2)
            #expect(numbers.allSatisfy { (2...9).contains($0) }, "\(problem.text)")
        }
    }

    @Test
    func neverRepeatsThePreviousProblem() {
        var generator = SeededGenerator(seed: 99)
        var previous: MathProblem?
        for _ in 0..<1_000 {
            let next = MathProblem.make(difficulty: .easy, avoiding: previous, using: &generator)
            #expect(next != previous)
            previous = next
        }
    }

    @Test
    func sameSeedGivesSameProblems() {
        var a = SeededGenerator(seed: 1)
        var b = SeededGenerator(seed: 1)
        for _ in 0..<50 {
            #expect(MathProblem.make(difficulty: .hard, using: &a) == MathProblem.make(difficulty: .hard, using: &b))
        }
    }

    @Test
    func spokenTextIsReadable() {
        let problem = MathProblem(text: "(13 × 7) − 46", answer: 45)
        #expect(problem.spokenText == "13 times 7 minus 46")
    }

    /// Tiny evaluator for the expression shapes we generate (left-to-right, × before +/−, optional parentheses).
    private func evaluate(_ text: String) -> Int {
        let cleaned = text.replacingOccurrences(of: "(", with: "").replacingOccurrences(of: ")", with: "")
        let tokens = cleaned.split(separator: " ").map(String.init)
        // First collapse multiplication.
        var values: [Int] = []
        var operators: [String] = []
        var index = 0
        var current = Int(tokens[0])!
        while index + 1 < tokens.count {
            let op = tokens[index + 1]
            let rhs = Int(tokens[index + 2])!
            if op == "×" {
                current *= rhs
            } else {
                values.append(current)
                operators.append(op)
                current = rhs
            }
            index += 2
        }
        values.append(current)
        var result = values[0]
        for (i, op) in operators.enumerated() {
            result = op == "+" ? result + values[i + 1] : result - values[i + 1]
        }
        return result
    }
}
