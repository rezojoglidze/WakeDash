import Foundation
import Testing
import WakeDashCore
import WakeDashTestSupport
@testable import ChallengeFeature

@MainActor
struct ChallengeViewModelTests {
    private let env = TestEnvironment()
    private let sound = MockChallengeSound()
    private let scanner = MockBarcodeScanner()

    private func makeModel(_ request: ChallengeRequest) -> ChallengeViewModel {
        ChallengeViewModel(
            request: request, engine: env.engine, preferences: env.preferences, sound: sound, scanner: scanner,
            makeGenerator: { SeededGenerator(seed: 5) },
            sleep: { _ in
                await Task.yield()
                try Task.checkCancellation()
            },
            now: { [env] in env.now }
        )
    }

    private func practice(_ mission: Mission = .math, count: Int = 3) -> ChallengeViewModel {
        makeModel(ChallengeRequest(
            config: ChallengeConfig(
                mission: mission, barcode: Barcode(payload: "123", name: "Tea"), problemCount: count, difficulty: .easy
            ),
            mode: .practice
        ))
    }

    private func wake(_ alarm: AlarmItem) async throws -> ChallengeViewModel {
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        let request: ChallengeRequest = try #require(env.router.challenge)
        return makeModel(request)
    }

    private func math(_ model: ChallengeViewModel) throws -> MathMission {
        guard case .math(let math) = model.mission else { throw MockError() }
        return math
    }

    private func memory(_ model: ChallengeViewModel) throws -> MemoryMission {
        guard case .memory(let memory) = model.mission else { throw MockError() }
        return memory
    }

    private func answer(_ value: Int, in model: ChallengeViewModel) async throws {
        let math = try math(model)
        for digit in String(value).compactMap(\.wholeNumberValue) { math.tap(digit: digit) }
        await model.submitAnswer()
    }

    private func answerCorrectly(_ model: ChallengeViewModel) async throws {
        try await answer(try math(model).problem.answer, in: model)
    }

    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<2_000 where !condition() { await Task.yield() }
        #expect(condition())
    }

    // MARK: - Math

    @Test
    func solvingAllProblemsFinishesTheMission() async throws {
        let model = practice(count: 3)
        for _ in 0..<3 {
            #expect(model.stage == .mission)
            try await answerCorrectly(model)
        }
        #expect(model.stage == .finished)
        #expect(model.mistakes == 0)
        #expect(model.progress == 1)
    }

    @Test
    func aWrongAnswerChangesTheQuestionAndCountsAgainstYou() async throws {
        let model = practice(count: 2)
        let before = try math(model).problem
        try await answer(before.answer + 1, in: model)
        #expect(model.solved == 0)
        #expect(model.mistakes == 1)
        #expect(try math(model).problem != before)
        #expect(try math(model).input.isEmpty)
    }

    @Test
    func skippingNeverCountsAsProgress() {
        let model = practice(count: 2)
        for _ in 0..<20 { model.skipQuestion() }
        #expect(model.solved == 0)
        #expect(model.stage == .mission)
    }

    @Test
    func inputIsLimitedAndHasNoLeadingZeros() throws {
        let long = try math(practice())
        for _ in 0..<10 { long.tap(digit: 7) }
        #expect(long.input.count == MathMission.maxDigits)
        long.deleteLast()
        #expect(long.input.count == MathMission.maxDigits - 1)
        let zero = try math(practice())
        zero.tap(digit: 0)
        zero.tap(digit: 5)
        #expect(zero.input == "5")
    }

    @Test
    func emptyInputCannotBeSubmitted() async throws {
        let model = practice()
        await model.submitAnswer()
        #expect(model.mistakes == 0)
        #expect(try !math(model).canSubmit)
    }

    // MARK: - Stones

    @Test
    func stonesAddUpToTheAnswer() async throws {
        let model = practice(count: 2)
        let math = try math(model)
        var rest = math.problem.answer
        for stone in MathMission.stones {
            while rest >= stone {
                math.add(stone: stone)
                rest -= stone
            }
        }
        #expect(math.answer == math.problem.answer)
        #expect(math.pile == math.pile.sorted(by: >), "The heaviest stones lie at the bottom")
        await model.submitAnswer()
        #expect(model.solved == 1)
        #expect(math.pile.isEmpty)
    }

    /// Whatever the generator asks, the pile must be able to say it.
    @Test(arguments: Difficulty.allCases)
    func everyAnswerFitsOnThePile(difficulty: Difficulty) {
        var generator = SeededGenerator(seed: 11)
        for _ in 0..<3_000 {
            var rest = MathProblem.make(difficulty: difficulty, using: &generator).answer, count = 0
            for stone in MathMission.stones {
                count += rest / stone
                rest %= stone
            }
            #expect(rest == 0)
            #expect(count <= MathMission.maxStones)
        }
    }

    @Test
    func aStoneCanBeTakenBackAndKeysStartOver() throws {
        let math = try math(practice())
        math.add(stone: 10)
        math.add(stone: 50)
        math.add(stone: 1)
        math.takeStone()
        #expect(math.answer == 60)
        math.add(stone: 7)
        #expect(math.answer == 60, "There is no such stone")
        math.tap(digit: 4)
        #expect(math.answer == 4)
        #expect(math.pile.isEmpty)
    }

    @Test
    func theChoiceOfKeysIsRemembered() throws {
        let model = practice()
        try math(model).add(stone: 10)
        model.switchEntry()
        #expect(model.usesNumberKeys)
        #expect(try math(model).answer == nil)
        #expect(practice().usesNumberKeys, "Whoever needs keys needs them every morning")
    }

    // MARK: - Memory

    @Test
    func rememberingEveryRoundFinishesTheMission() async throws {
        let model = practice(.memory, count: 2)
        let memory = try memory(model)
        for round in 1...2 {
            if round == 1 { memory.show() }
            await waitUntil { memory.phase == .answering }
            for tile in memory.round.tiles { await model.tapTile(tile) }
            #expect(model.solved == round)
        }
        #expect(model.stage == .finished)
    }

    @Test
    func aWrongTileStartsANewPattern() async throws {
        let model = practice(.memory)
        let memory = try memory(model)
        await memory.play()
        let before = memory.round
        let wrong = try #require((0..<9).first { !before.tiles.contains($0) })
        await model.tapTile(wrong)
        #expect(model.mistakes == 1)
        #expect(memory.wrongTile == wrong)
        await waitUntil { memory.phase == .answering && memory.round != before }
        #expect(model.solved == 0)
    }

    @Test
    func tilesCannotBeTappedWhileTheyAreShown() async throws {
        let model = practice(.memory)
        let memory = try memory(model)
        for tile in 0..<9 { await model.tapTile(tile) }
        #expect(memory.found.isEmpty)
        #expect(model.mistakes == 0)
    }

    @Test
    func voiceOverUsersDecideWhenToAnswer() async throws {
        let memory = try memory(practice(.memory))
        memory.waitsForUser = true
        await memory.play()
        #expect(memory.phase == .showing)
        #expect(memory.lit == Set(memory.round.tiles))
        memory.startAnswering()
        #expect(memory.phase == .answering)
        #expect(memory.lit.isEmpty)
    }

    // MARK: - Barcode

    @Test
    func onlyTheRegisteredCodeEndsTheMission() async throws {
        let model = practice(.barcode)
        guard case .barcode(let barcode) = model.mission else { throw MockError() }
        let scan = Task { await model.scan() }
        await waitUntil { barcode.status == .scanning }
        scanner.see("999")
        scanner.see("999")
        await waitUntil { barcode.wrongTick == 1 }
        #expect(model.stage == .mission)
        scanner.see("123")
        await scan.value
        #expect(model.stage == .finished)
        #expect(!scanner.isRunning)
    }

    @Test
    func anyCodeEndsTheMissionWhenTheAlarmAcceptsIt() async throws {
        let model = try await wake(AlarmItem(mission: .barcode, acceptsAnyCode: true, wakeCheckMinutes: nil))
        guard case .barcode(let barcode) = model.mission else { throw MockError() }
        #expect(barcode.target == nil)
        let scan = Task { await model.scan() }
        await waitUntil { barcode.status == .scanning }
        scanner.see("https://example.com")
        await scan.value
        #expect(model.stage == .finished)
        #expect(env.store.session == nil)
        #expect(env.engine.records.first?.mission == .barcode)
    }

    @Test
    func aDeniedCameraLeadsToMath() async throws {
        scanner.permission = .notDetermined
        scanner.permissionAfterPrompt = .denied
        let model = try await wake(AlarmItem(
            mission: .barcode, barcode: Barcode(payload: "123"), difficulty: .easy, wakeCheckMinutes: nil
        ))
        await model.scan()
        guard case .barcode(let barcode) = model.mission else { throw MockError() }
        #expect(barcode.status == .denied)
        await model.useAlternative()
        #expect(model.total == 3)
        for _ in 0..<3 { try await answerCorrectly(model) }
        #expect(model.stage == .finished)
        #expect(env.store.session == nil)
        #expect(env.engine.records.first?.mission == .math)
    }

    @Test
    func aBrokenCameraIsNoDeadEnd() async throws {
        scanner.fails = true
        let model = practice(.barcode)
        await model.scan()
        guard case .barcode(let barcode) = model.mission else { throw MockError() }
        #expect(barcode.status == .unavailable)
        #expect(model.offersAlternative)
    }

    // MARK: - Modes

    @Test
    func practiceIsSilentAndRecordsNothing() async throws {
        let model = practice(count: 2)
        model.appear()
        #expect(sound.playing == nil)
        for _ in 0..<2 { try await answerCorrectly(model) }
        #expect(env.engine.records.isEmpty)
    }

    @Test
    func aRehearsalRingsLikeTheAlarmButChangesNothing() async throws {
        env.router.rehearse(AlarmItem(hour: 6, label: "Gym", problemCount: 1, difficulty: .easy))
        let request: ChallengeRequest = try #require(env.router.challenge)
        let model = makeModel(request)
        model.appear()
        #expect(model.stage == .ringing)
        #expect(sound.playing != nil)
        model.pressStop()
        #expect(model.stopHint)
        #expect(model.stage == .ringing)
        model.startMission()
        try await answerCorrectly(model)
        #expect(model.stage == .finished)
        #expect(sound.playing == nil)
        #expect(env.engine.records.isEmpty)
        #expect(env.system.scheduled.isEmpty)
        #expect(env.store.session == nil)
    }

    @Test
    func aRealWakeUpRingsUntilSolvedThenIsRecorded() async throws {
        let model = try await wake(AlarmItem(problemCount: 2, difficulty: .easy, wakeCheckMinutes: nil))
        model.appear()
        #expect(sound.playing != nil)
        #expect(model.keepsScreenOn)
        env.advance(by: 30)
        try await answerCorrectly(model)
        #expect(sound.easeCount == 1)
        #expect(env.store.session?.progress?.solved == 1)
        env.advance(by: 12)
        try await answerCorrectly(model)
        #expect(sound.playing == nil)
        #expect(!model.keepsScreenOn)
        #expect(env.engine.records.map(\.solveSeconds) == [42])
        #expect(model.secondsToGetUp == 42)
        #expect(model.raftSize == 2)
        #expect(env.system.scheduled.isEmpty)
    }

    @Test
    func aRestoredMissionStartsWhereItWasLeft() async throws {
        let model = try await wake(AlarmItem(problemCount: 3, difficulty: .easy))
        try await answerCorrectly(model)
        try await answerCorrectly(model)
        env.router.challenge = nil
        env.engine.presentPendingChallenge()
        let request: ChallengeRequest = try #require(env.router.challenge)
        let restored = makeModel(request)
        #expect(restored.solved == 2)
        #expect(restored.remaining == 1)
        try await answerCorrectly(restored)
        #expect(restored.stage == .finished)
        #expect(env.store.session == nil)
    }

    @Test
    func theFinishAnnouncesTheWakeUpCheck() async throws {
        let model = try await wake(AlarmItem(problemCount: 1, difficulty: .easy, wakeCheckMinutes: 5))
        #expect(model.nextCheck == nil)
        try await answerCorrectly(model)
        #expect(model.nextCheck == env.now.addingTimeInterval(300))
    }

    // MARK: - Emergency

    @Test
    func theEmergencyStopEndsTheAlarmAfterACountdown() async throws {
        let model = try await wake(AlarmItem())
        model.appear()
        model.startEmergency()
        #expect(model.emergencyCountdown == 10)
        await waitUntil { model.stage == .stopped && !env.engine.records.isEmpty }
        #expect(sound.playing == nil)
        #expect(env.store.session == nil)
        #expect(env.system.ids(of: .reRing).isEmpty)
        #expect(env.engine.records.first?.outcome == .emergency)
        #expect(model.raftSize == 1)
    }

    @Test
    func theEmergencyStopCanBeCancelled() async throws {
        let model = try await wake(AlarmItem())
        model.startEmergency()
        model.cancelEmergency()
        for _ in 0..<100 { await Task.yield() }
        #expect(model.stage == .mission)
        #expect(model.emergencyCountdown == nil)
        #expect(env.store.session != nil)
    }

    // MARK: - Sound

    @Test
    func aScreenThatGoesAwayDoesNotSilenceItsReplacement() async throws {
        let old = try await wake(AlarmItem())
        let new = makeModel(old.request)
        old.appear()
        new.appear()
        old.disappear()
        #expect(sound.playing != nil)
        new.disappear()
        #expect(sound.playing == nil)
    }
}
