import Foundation

/// One memory exercise: tiles light up on a square grid and have to be tapped from memory.
public struct MemoryRound: Equatable, Sendable {
    /// Tiles per side.
    public let side: Int
    /// The tiles that lit up, in the order they did.
    public let tiles: [Int]
    /// Whether they have to be repeated in that order.
    public let inOrder: Bool

    public init(side: Int, tiles: [Int], inOrder: Bool) {
        self.side = side
        self.tiles = tiles
        self.inOrder = inOrder
    }

    public enum Tap: Equatable, Sendable {
        case correct
        case completed
        case wrong
        /// Already tapped. Not a mistake.
        case ignored
    }

    /// Judges a tap, given the tiles found so far.
    public func judge(_ tile: Int, found: [Int]) -> Tap {
        if inOrder {
            guard found.count < tiles.count, tiles[found.count] == tile else { return .wrong }
        } else {
            if found.contains(tile) { return .ignored }
            guard tiles.contains(tile) else { return .wrong }
        }
        return found.count + 1 == tiles.count ? .completed : .correct
    }

    public static func make(
        difficulty: Difficulty,
        avoiding previous: MemoryRound? = nil,
        using generator: inout some RandomNumberGenerator
    ) -> MemoryRound {
        let (side, count, inOrder) = switch difficulty {
        case .easy: (3, 3, false)
        case .medium: (4, 5, false)
        case .hard: (4, 5, true)
        }
        var round = previous
        // A pattern the user has just seen would be no exercise.
        repeat {
            let tiles = Array((0..<side * side).shuffled(using: &generator).prefix(count))
            round = MemoryRound(side: side, tiles: inOrder ? tiles : tiles.sorted(), inOrder: inOrder)
        } while round == previous
        return round ?? MemoryRound(side: side, tiles: Array(0..<count), inOrder: inOrder)
    }
}
