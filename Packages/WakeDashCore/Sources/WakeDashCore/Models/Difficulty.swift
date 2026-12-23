import Foundation

/// How hard the wake-up math problems are. Cases are declared from easiest to hardest.
public enum Difficulty: String, Codable, CaseIterable, Identifiable, Comparable, Sendable {
    case easy
    case medium
    case hard

    public var id: String { rawValue }

    public var title: LocalizedStringResource {
        switch self {
        case .easy: "Easy"
        case .medium: "Medium"
        case .hard: "Hard"
        }
    }

    public var example: String {
        switch self {
        case .easy: "27 + 38"
        case .medium: "8 × 14"
        case .hard: "(13 × 7) + 46"
        }
    }

    private var rank: Int {
        switch self {
        case .easy: 0
        case .medium: 1
        case .hard: 2
        }
    }

    public static func < (lhs: Difficulty, rhs: Difficulty) -> Bool { lhs.rank < rhs.rank }
}
