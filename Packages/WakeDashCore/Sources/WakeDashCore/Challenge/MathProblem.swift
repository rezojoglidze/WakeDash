import Foundation

/// A single arithmetic question with an integer answer.
public struct MathProblem: Equatable, Sendable {
    public let text: String
    public let answer: Int

    public init(text: String, answer: Int) {
        self.text = text
        self.answer = answer
    }

    /// A VoiceOver-friendly reading of the expression.
    public var spokenText: String {
        text
            .replacingOccurrences(of: "×", with: " times ")
            .replacingOccurrences(of: "−", with: " minus ")
            .replacingOccurrences(of: "+", with: " plus ")
            .replacingOccurrences(of: "(", with: "")
            .replacingOccurrences(of: ")", with: "")
            .split(separator: " ")
            .joined(separator: " ")
    }

    /// Builds a random problem. Answers are always positive integers.
    /// Pass a seeded generator in tests for deterministic output.
    public static func make(
        difficulty: Difficulty,
        avoiding previous: MathProblem? = nil,
        using generator: inout some RandomNumberGenerator
    ) -> MathProblem {
        // Re-roll a few times so the same question never appears twice in a row.
        var candidate = makeOnce(difficulty: difficulty, using: &generator)
        var attempts = 0
        while candidate == previous, attempts < 8 {
            candidate = makeOnce(difficulty: difficulty, using: &generator)
            attempts += 1
        }
        return candidate
    }

    private static func makeOnce(difficulty: Difficulty, using g: inout some RandomNumberGenerator) -> MathProblem {
        switch difficulty {
        case .easy:
            // Two-digit addition, or subtraction with a positive result.
            let a = Int.random(in: 12...59, using: &g)
            let b = Int.random(in: 11...39, using: &g)
            if Bool.random(using: &g) {
                return MathProblem(text: "\(a) + \(b)", answer: a + b)
            }
            // If both numbers match, bump the larger one so the answer is never 0.
            let small = min(a, b)
            let big = max(a, b) + (a == b ? 1 : 0)
            return MathProblem(text: "\(big) − \(small)", answer: big - small)

        case .medium:
            // Times-table style multiplication, or a three-term sum/difference.
            if Bool.random(using: &g) {
                let a = Int.random(in: 6...13, using: &g)
                let b = Int.random(in: 6...15, using: &g)
                return MathProblem(text: "\(a) × \(b)", answer: a * b)
            }
            let a = Int.random(in: 40...99, using: &g)
            let b = Int.random(in: 12...49, using: &g)
            let c = Int.random(in: 11...39, using: &g)
            return MathProblem(text: "\(a) + \(b) − \(c)", answer: a + b - c)

        case .hard:
            // Multi-step: multiply then add or subtract.
            let a = Int.random(in: 11...19, using: &g)
            let b = Int.random(in: 4...9, using: &g)
            let product = a * b
            if Bool.random(using: &g) {
                let c = Int.random(in: 12...79, using: &g)
                return MathProblem(text: "(\(a) × \(b)) + \(c)", answer: product + c)
            }
            // Keep the subtrahend below the product so the answer stays positive.
            let c = Int.random(in: 12...min(79, product - 5), using: &g)
            return MathProblem(text: "(\(a) × \(b)) − \(c)", answer: product - c)
        }
    }
}

/// Small, fast, seedable generator for reproducible tests.
public struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
