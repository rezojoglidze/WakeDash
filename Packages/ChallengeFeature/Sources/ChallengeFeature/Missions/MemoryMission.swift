import Foundation
import Observation
import WakeDashCore

/// Tiles light up, go dark, and have to be tapped from memory.
@MainActor
@Observable
final class MemoryMission {
    enum Phase: Equatable {
        case showing
        case answering
        /// The last tap decided the round; the tiles stay visible for a moment.
        case judged
    }

    private(set) var round: MemoryRound
    private(set) var phase = Phase.showing
    /// Tiles lit during the showing phase.
    private(set) var lit: Set<Int> = []
    private(set) var found: [Int] = []
    private(set) var wrongTile: Int?

    /// With VoiceOver the tiles are read out, which takes as long as it takes: the user says when to go on.
    @ObservationIgnored var waitsForUser = false

    @ObservationIgnored private let difficulty: Difficulty
    @ObservationIgnored private var generator: any RandomNumberGenerator
    @ObservationIgnored private let sleep: @MainActor (Duration) async throws -> Void
    @ObservationIgnored private var playback: Task<Void, Never>?

    init(
        difficulty: Difficulty,
        generator: any RandomNumberGenerator,
        sleep: @escaping @MainActor (Duration) async throws -> Void
    ) {
        self.difficulty = difficulty
        self.sleep = sleep
        var generator = generator
        round = MemoryRound.make(difficulty: difficulty, using: &generator)
        self.generator = generator
    }

    // MARK: - Showing

    /// Shows the current round, from the start.
    func show() {
        playback?.cancel()
        playback = Task { await play() }
    }

    func stop() {
        playback?.cancel()
        playback = nil
    }

    func play() async {
        phase = .showing
        found = []
        wrongTile = nil
        lit = []
        do {
            try await sleep(.milliseconds(450))
            if waitsForUser {
                lit = Set(round.tiles)
                return
            }
            if round.inOrder {
                for tile in round.tiles {
                    lit = [tile]
                    try await sleep(.milliseconds(620))
                    lit = []
                    try await sleep(.milliseconds(160))
                }
            } else {
                lit = Set(round.tiles)
                try await sleep(.milliseconds(900 + 350 * round.tiles.count))
            }
        } catch { return }
        startAnswering()
    }

    func startAnswering() {
        lit = []
        phase = .answering
    }

    // MARK: - Answering

    /// Whether the round was finished correctly, failed, or goes on (`nil`).
    func tap(_ tile: Int) -> Bool? {
        guard phase == .answering else { return nil }
        switch round.judge(tile, found: found) {
        case .ignored:
            return nil
        case .correct:
            found.append(tile)
            return nil
        case .completed:
            found.append(tile)
            phase = .judged
            return true
        case .wrong:
            wrongTile = tile
            phase = .judged
            return false
        }
    }

    /// Leaves the result visible for a moment, then shows a new pattern.
    func next() {
        playback?.cancel()
        playback = Task {
            do { try await sleep(.milliseconds(750)) } catch { return }
            round = MemoryRound.make(difficulty: difficulty, avoiding: round, using: &generator)
            await play()
        }
    }

    /// "Row 1, column 2" for each tile, in order.
    var spokenTiles: String {
        round.tiles.map(position).joined(separator: "; ")
    }

    func position(_ tile: Int) -> String {
        String(localized: "Row \(tile / round.side + 1), column \(tile % round.side + 1)")
    }
}
