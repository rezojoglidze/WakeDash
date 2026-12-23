import Foundation
import Testing
import WakeDashCore
import WakeDashTestSupport
@testable import ChallengeFeature

@MainActor
struct ChallengeViewModelTests {
    private let env = TestEnvironment()
    private let sound = MockChallengeSound()

    private func makeModel(_ request: ChallengeRequest? = nil, count: Int = 3) -> ChallengeViewModel {
        ChallengeViewModel(
            request: request ?? ChallengeRequest(
                config: ChallengeConfig(problemCount: count, difficulty: .easy, sound: .sunrise), mode: .preview
            ),
            engine: env.engine,
            sound: sound,
            generator: SeededGenerator(seed: 5),
            now: { [env] in env.now }
        )
    }

    private func enter(_ value: Int, in model: ChallengeViewModel) async {
        for digit in String(value).compactMap(\.wholeNumberValue) { model.tap(digit: digit) }
        await model.submit()
    }

    private func wake(_ context: WakeContext) async throws -> ChallengeViewModel {
        await env.engine.handleDismissal(context)
        let request: ChallengeRequest = try #require(env.router.challenge)
        return makeModel(request)
    }

    @Test
    func solvingAllProblemsFinishesTheChallenge() async {
        let model = makeModel(count: 3)
        for _ in 0..<3 {
            #expect(!model.isFinished)
            await enter(model.problem.answer, in: model)
        }
        #expect(model.isFinished)
        #expect(model.solved == 3)
        #expect(model.wrongAnswers == 0)
        #expect(model.sunrise == 1)
    }

    @Test
    func wrongAnswerDoesNotAdvanceAndCountsAgainstYou() async {
        let model = makeModel(count: 2)
        await enter(model.problem.answer + 1, in: model)
        #expect(model.solved == 0)
        #expect(model.wrongAnswers == 1)
        #expect(model.wrongTick == 1)
        #expect(model.input.isEmpty)
        #expect(!model.isFinished)
    }

    @Test
    func skippingNeverCountsAsProgress() {
        let model = makeModel(count: 2)
        for _ in 0..<20 { model.skipProblem() }
        #expect(model.solved == 0)
        #expect(!model.isFinished)
    }

    @Test
    func inputIsLimitedAndHasNoLeadingZeros() {
        let model = makeModel()
        for _ in 0..<10 { model.tap(digit: 7) }
        #expect(model.input.count == ChallengeViewModel.maxDigits)
        model.deleteLast()
        #expect(model.input.count == ChallengeViewModel.maxDigits - 1)

        let zero = makeModel()
        zero.tap(digit: 0)
        zero.tap(digit: 5)
        #expect(zero.input == "5")
    }

    @Test
    func emptyInputCannotBeSubmitted() async {
        let model = makeModel()
        await model.submit()
        #expect(model.wrongAnswers == 0)
        #expect(!model.canSubmit)
    }

    @Test
    func practiceIsSilentAndRecordsNothing() async {
        let model = makeModel(count: 2)
        model.appear()
        #expect(sound.playing == nil)
        for _ in 0..<2 { await enter(model.problem.answer, in: model) }
        #expect(env.engine.records.isEmpty)
    }

    @Test
    func aRealWakeUpRingsUntilSolvedThenIsRecorded() async throws {
        let model = try await wake(WakeContext(alarm: AlarmItem(problemCount: 2, stayAwakeCheck: false)))
        model.appear()
        #expect(sound.playing != nil)
        #expect(model.keepsScreenOn)
        env.advance(by: 30)
        await enter(model.problem.answer, in: model)
        #expect(sound.playing != nil)
        #expect(sound.easeCount == 1)
        env.advance(by: 12)
        await enter(model.problem.answer, in: model)
        #expect(sound.playing == nil)
        #expect(!model.keepsScreenOn)
        #expect(env.engine.records.map(\.solveSeconds) == [42])
        #expect(model.streak == 1)
        #expect(env.system.scheduled.isEmpty)
    }

    /// Checks used to be saved as wake-ups, doubling the total and flattering the average.
    @Test
    func aStayAwakeCheckIsNotAnotherWakeUp() async throws {
        let model = try await wake(WakeContext(alarm: AlarmItem()).stayAwakeVariant())
        await enter(model.problem.answer, in: model)
        #expect(model.isFinished)
        #expect(env.engine.records.isEmpty)
        #expect(env.store.session == nil)
    }

    @Test
    func aScreenThatGoesAwayDoesNotSilenceItsReplacement() async throws {
        let old = try await wake(WakeContext(alarm: AlarmItem()))
        let new = makeModel(old.request)
        old.appear()
        new.appear()
        old.disappear()
        #expect(sound.playing != nil)
        new.disappear()
        #expect(sound.playing == nil)
    }
}
