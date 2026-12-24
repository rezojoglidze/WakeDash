import Foundation
import Observation
import WakeDashCore

/// Runs a mission from start to finish: its rounds, the sound, the way out, and what finishing does to the alarm.
@MainActor
@Observable
public final class ChallengeViewModel {
    enum Stage: Equatable {
        /// Only in a rehearsal: the real ringing screen belongs to iOS.
        case ringing
        case mission
        case finished
        /// Ended with the emergency button.
        case stopped
    }

    enum ActiveMission {
        case math(MathMission)
        case memory(MemoryMission)
        case barcode(BarcodeMission)
    }

    /// Questions asked instead of a barcode.
    static let alternativeProblems = 3
    static let emergencyDelay = 10

    let request: ChallengeRequest
    private(set) var stage: Stage
    private(set) var mission: ActiveMission
    private(set) var solved: Int
    private(set) var mistakes: Int
    private(set) var usesAlternative: Bool
    /// Incremented on every mistake; views use it to trigger the shake and haptic.
    private(set) var mistakeTick = 0
    private(set) var stopHint = false
    /// Seconds until the emergency stop, while it is counting down.
    private(set) var emergencyCountdown: Int?
    private(set) var solveSeconds: Double = 0
    /// From the first ring to the end of the mission.
    private(set) var secondsToGetUp: Double?

    @ObservationIgnored private let engine: WakeEngine
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let sound: any ChallengeSoundPlaying
    @ObservationIgnored private let scanner: any BarcodeScanning
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let sleep: @MainActor (Duration) async throws -> Void
    @ObservationIgnored private let makeGenerator: () -> any RandomNumberGenerator
    @ObservationIgnored private var startedAt: Date
    @ObservationIgnored private var soundToken: UUID?
    @ObservationIgnored private var emergencyTask: Task<Void, Never>?

    public init(
        request: ChallengeRequest,
        engine: WakeEngine,
        preferences: Preferences,
        sound: any ChallengeSoundPlaying,
        scanner: any BarcodeScanning,
        makeGenerator: @escaping () -> any RandomNumberGenerator = { SystemRandomNumberGenerator() },
        sleep: @escaping @MainActor (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        now: @escaping () -> Date = { .now }
    ) {
        self.request = request
        self.engine = engine
        self.preferences = preferences
        self.sound = sound
        self.scanner = scanner
        self.makeGenerator = makeGenerator
        self.sleep = sleep
        self.now = now
        startedAt = now()
        let progress = request.session?.progress ?? MissionProgress()
        solved = progress.solved
        mistakes = progress.mistakes
        usesAlternative = progress.usesAlternative
        mission = Self.makeMission(
            request.config, usesAlternative: progress.usesAlternative, scanner: scanner,
            generator: makeGenerator(), sleep: sleep
        )
        if case .rehearsal = request.mode {
            stage = .ringing
        } else {
            // Nothing left to solve means nothing to wait for.
            stage = request.config.problemCount <= 0 ? .finished : .mission
        }
    }

    private static func makeMission(
        _ config: ChallengeConfig, usesAlternative: Bool, scanner: any BarcodeScanning,
        generator: any RandomNumberGenerator, sleep: @escaping @MainActor (Duration) async throws -> Void
    ) -> ActiveMission {
        switch config.mission {
        case .memory where !usesAlternative:
            return .memory(MemoryMission(difficulty: config.difficulty, generator: generator, sleep: sleep))
        case .barcode where !usesAlternative:
            if config.acceptsAnyCode { return .barcode(BarcodeMission(target: nil, scanner: scanner)) }
            if let barcode = config.barcode { return .barcode(BarcodeMission(target: barcode, scanner: scanner)) }
        default:
            break
        }
        return .math(MathMission(difficulty: config.difficulty, generator: generator))
    }

    // MARK: - State for the views

    var isWake: Bool { request.mode == .wake }
    var isWakeCheck: Bool { request.config.isWakeCheck }
    /// Only until it's over: "Good morning" left on screen all day must not drain the battery.
    var keepsScreenOn: Bool { isWake && stage == .mission }

    var total: Int {
        guard request.config.mission == .barcode else { return request.config.problemCount }
        return usesAlternative ? Self.alternativeProblems : 1
    }

    var remaining: Int { max(total - solved, 0) }

    /// How close Pebble has been pulled.
    var progress: Double {
        if stage == .finished { return 1 }
        return total > 0 ? min(Double(solved) / Double(total), 1) : 0
    }

    /// Math can always be done where the user is; walking, seeing colors or a camera can't be taken for granted.
    var offersAlternative: Bool { request.config.mission != .math && !usesAlternative }

    /// The otters holding on, including the one that has just joined.
    var raftSize: Int { Raft.size(records: engine.records) }

    /// Whether sums are typed instead of stacked.
    var usesNumberKeys: Bool { preferences.usesNumberKeys }

    func switchEntry() {
        preferences.usesNumberKeys.toggle()
        if case .math(let math) = mission { math.clear() }
    }

    var nextCheck: Date? {
        guard isWake, let alarmID = request.session?.context.alarmID else { return nil }
        return engine.wakeChecks.first { $0.context.alarmID == alarmID }?.asksAt
    }

    // MARK: - Lifecycle

    func appear() {
        if stage == .ringing || (isWake && stage == .mission) { startSound() }
    }

    func disappear() {
        stopSound()
        cancelEmergency()
        stopMission()
    }

    private func stopMission() {
        switch mission {
        case .memory(let memory): memory.stop()
        case .barcode(let barcode): barcode.stop()
        case .math: break
        }
    }

    private func startSound() {
        guard soundToken == nil else { return }
        soundToken = sound.start(request.config.sound)
    }

    private func stopSound() {
        guard let soundToken else { return }
        sound.stop(soundToken)
        self.soundToken = nil
    }

    /// Leaves the ringing screen of a rehearsal.
    func startMission() {
        guard stage == .ringing else { return }
        startedAt = now()
        stage = .mission
    }

    /// In a rehearsal, Stop explains what it would do.
    func pressStop() { stopHint = true }

    // MARK: - Math

    func submitAnswer() async {
        guard stage == .mission, case .math(let math) = mission, let isCorrect = math.submit() else { return }
        if isCorrect { await advance() } else { await makeMistake() }
    }

    func skipQuestion() {
        guard stage == .mission, case .math(let math) = mission else { return }
        math.next()
    }

    // MARK: - Memory

    func tapTile(_ tile: Int) async {
        guard stage == .mission, case .memory(let memory) = mission else { return }
        switch memory.tap(tile) {
        case true?:
            if solved + 1 < total { memory.next() }
            await advance()
        case false?:
            memory.next()
            await makeMistake()
        case nil:
            await noteActivity()
        }
    }

    // MARK: - Barcode

    func scan() async {
        guard stage == .mission, case .barcode(let barcode) = mission else { return }
        if await barcode.run(), stage == .mission { await advance() }
    }

    // MARK: - Progress

    func noteActivity() async {
        guard isWake, let session = request.session else { return }
        await engine.noteActivity(episode: session.id)
    }

    private func makeMistake() async {
        mistakes += 1
        mistakeTick += 1
        await noteActivity()
    }

    private func advance() async {
        solved += 1
        if solved >= total { return await finish() }
        guard isWake else { return }
        sound.ease()
        await saveProgress()
    }

    private func saveProgress() async {
        guard isWake, let session = request.session else { return }
        await engine.recordProgress(
            MissionProgress(solved: solved, mistakes: mistakes, usesAlternative: usesAlternative), episode: session.id
        )
    }

    /// Continues with math when the chosen mission can't be done.
    func useAlternative() async {
        guard stage == .mission, offersAlternative else { return }
        stopMission()
        usesAlternative = true
        mission = Self.makeMission(
            request.config, usesAlternative: true, scanner: scanner, generator: makeGenerator(), sleep: sleep
        )
        await saveProgress()
    }

    private func makeRecord() -> WakeRecord {
        WakeRecord(
            date: now(),
            solveSeconds: now().timeIntervalSince(startedAt),
            mission: usesAlternative ? .math : request.config.mission,
            problemCount: total,
            wrongAnswers: mistakes,
            difficulty: request.config.difficulty
        )
    }

    private func finish() async {
        let record = makeRecord()
        solveSeconds = record.solveSeconds
        secondsToGetUp = request.session.map { max(now().timeIntervalSince($0.startedAt), 0) }
        stage = .finished
        stopSound()
        cancelEmergency()
        guard isWake, let session = request.session else { return }
        await engine.completeChallenge(episode: session.id, solved: request.config, record: record)
    }

    // MARK: - Emergency

    /// A countdown instead of a long press: it works with VoiceOver, Switch Control and shaky hands, and is still
    /// too slow to be a snooze button.
    func startEmergency() {
        guard isWake, stage == .mission, emergencyTask == nil else { return }
        sound.ease()
        emergencyCountdown = Self.emergencyDelay
        emergencyTask = Task {
            for second in stride(from: Self.emergencyDelay - 1, through: 0, by: -1) {
                do { try await sleep(.seconds(1)) } catch { return }
                emergencyCountdown = second
            }
            await stopInEmergency()
        }
    }

    func cancelEmergency() {
        emergencyTask?.cancel()
        emergencyTask = nil
        emergencyCountdown = nil
    }

    private func stopInEmergency() async {
        guard stage == .mission, let session = request.session else { return }
        stage = .stopped
        emergencyTask = nil
        emergencyCountdown = nil
        stopSound()
        stopMission()
        await engine.stopInEmergency(episode: session.id, record: makeRecord())
    }
}
