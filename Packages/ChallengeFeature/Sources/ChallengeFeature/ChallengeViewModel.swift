import Foundation
import Observation
import WakeDashCore

/// Drives the challenge: current problem, typed answer, progress, and what solving does to the alarm.
@MainActor
@Observable
public final class ChallengeViewModel {
    static let maxDigits = 5

    let request: ChallengeRequest
    private(set) var problem: MathProblem
    private(set) var input = ""
    private(set) var solved = 0
    private(set) var wrongAnswers = 0
    /// Incremented on every wrong answer; views use it to trigger the shake and haptic.
    private(set) var wrongTick = 0
    private(set) var isFinished: Bool
    private(set) var solveSeconds: Double = 0

    @ObservationIgnored private let engine: WakeEngine
    @ObservationIgnored private let sound: any ChallengeSoundPlaying
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let startedAt: Date
    @ObservationIgnored private var generator: any RandomNumberGenerator
    @ObservationIgnored private var soundToken: UUID?

    public init(
        request: ChallengeRequest,
        engine: WakeEngine,
        sound: any ChallengeSoundPlaying,
        generator: any RandomNumberGenerator = SystemRandomNumberGenerator(),
        now: @escaping () -> Date = { .now }
    ) {
        self.request = request
        self.engine = engine
        self.sound = sound
        self.now = now
        startedAt = now()
        var generator = generator
        problem = MathProblem.make(difficulty: request.config.difficulty, using: &generator)
        self.generator = generator
        // Nothing to solve means nothing to wait for.
        isFinished = request.config.problemCount <= 0
    }

    var isWake: Bool { request.mode == .wake }
    /// Only until it's solved: "Good morning" left on screen all day must not drain the battery.
    var keepsScreenOn: Bool { isWake && !isFinished }
    var isStayAwakeCheck: Bool { request.config.isStayAwakeCheck }
    var total: Int { request.config.problemCount }
    var remaining: Int { max(total - solved, 0) }
    var canSubmit: Bool { !input.isEmpty && !isFinished }

    /// How far the sun has risen. The last step is saved for the finish.
    var sunrise: Double {
        if isFinished { return 1 }
        return total > 0 ? 0.12 + 0.5 * Double(solved) / Double(total) : 0.12
    }

    /// How far the dash has run along the horizon.
    var progress: Double {
        if isFinished { return 1 }
        return total > 0 ? Double(solved) / Double(total) : 0
    }

    var streak: Int {
        StreakCalculator.current(dates: engine.records.map(\.date), today: now())
    }

    // MARK: - Lifecycle

    func appear() {
        guard isWake, !isFinished, soundToken == nil else { return }
        soundToken = sound.start(request.config.sound)
    }

    func disappear() {
        stopSound()
    }

    private func stopSound() {
        guard let soundToken else { return }
        sound.stop(soundToken)
        self.soundToken = nil
    }

    // MARK: - Input

    func tap(digit: Int) {
        guard !isFinished, input.count < Self.maxDigits, (0...9).contains(digit) else { return }
        // Avoid leading zeros like "007".
        if input == "0" { input = "" }
        input.append(String(digit))
    }

    func deleteLast() {
        guard !isFinished, !input.isEmpty else { return }
        input.removeLast()
    }

    func submit() async {
        guard canSubmit, let value = Int(input) else { return }
        input = ""
        guard value == problem.answer else {
            wrongAnswers += 1
            wrongTick += 1
            // A wrong answer costs you a fresh problem, so guessing patterns doesn't help.
            nextProblem()
            return
        }
        solved += 1
        if solved >= total {
            await finish()
        } else {
            nextProblem()
            guard isWake else { return }
            sound.ease()
            // Progress buys time before the next re-ring.
            await engine.extendReRing()
        }
    }

    /// Swaps the current problem without penalty or progress.
    func skipProblem() {
        guard !isFinished else { return }
        input = ""
        nextProblem()
    }

    private func nextProblem() {
        problem = MathProblem.make(difficulty: request.config.difficulty, avoiding: problem, using: &generator)
    }

    private func finish() async {
        let finishedAt = now()
        solveSeconds = finishedAt.timeIntervalSince(startedAt)
        isFinished = true
        guard isWake else { return }
        stopSound()
        // A stay-awake check belongs to a wake-up that was already counted.
        if !isStayAwakeCheck {
            engine.record(WakeRecord(
                date: finishedAt,
                solveSeconds: solveSeconds,
                problemCount: total,
                wrongAnswers: wrongAnswers,
                difficulty: request.config.difficulty
            ))
        }
        await engine.completeChallenge(episode: request.episode, solved: request.config)
    }
}
