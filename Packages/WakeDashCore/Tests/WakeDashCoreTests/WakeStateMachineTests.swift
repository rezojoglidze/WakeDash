import Foundation
import Testing
import WakeDashCore

struct WakeStateMachineTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func context(
        id: UUID = UUID(),
        kind: AlarmKind = .main,
        problems: Int = 3,
        difficulty: Difficulty = .medium,
        toughLove: Bool = false,
        stayAwake: Bool = false
    ) -> WakeContext {
        WakeContext(
            alarmID: id, kind: kind, label: "Gym", problemCount: problems, difficulty: difficulty,
            sound: .sunrise, toughLove: toughLove, stayAwakeCheck: stayAwake
        )
    }

    @Test
    func firstDismissalStartsASessionAndSchedulesAReRing() {
        let ctx = context()
        let result = WakeStateMachine.dismiss(ctx, session: nil, now: now)
        #expect(result.outcome == .scheduleReRing(after: 120, cancel: []))
        #expect(result.session?.reRingCount == 1)
        #expect(result.session?.context == ctx)
    }

    @Test
    func toughLoveReRingsEveryMinute() {
        let result = WakeStateMachine.dismiss(context(toughLove: true), session: nil, now: now)
        #expect(result.outcome == .scheduleReRing(after: 60, cancel: []))
    }

    @Test
    func stopAndSecondaryIntentFiringTogetherIsOneDismissal() {
        let ctx = context()
        let first = WakeStateMachine.dismiss(ctx, session: nil, now: now)
        let second = WakeStateMachine.dismiss(ctx, session: first.session, now: now.addingTimeInterval(2))
        #expect(second.outcome == .duplicate)
        #expect(second.session?.reRingCount == 1)
    }

    @Test
    func settingTheClockBackIsNotADuplicate() {
        let id = UUID()
        let first = WakeStateMachine.dismiss(context(id: id), session: nil, now: now)
        let result = WakeStateMachine.dismiss(
            context(id: id, kind: .reRing), session: first.session, now: now.addingTimeInterval(-3600)
        )
        #expect(result.outcome == .scheduleReRing(after: 120, cancel: []))
    }

    @Test
    func dismissingAReRingSchedulesAnotherAndCancelsTheOldOne() throws {
        let id = UUID(), pending = UUID()
        var session = try #require(WakeStateMachine.dismiss(context(id: id), session: nil, now: now).session)
        session.reRingIDs = [pending]
        let result = WakeStateMachine.dismiss(
            context(id: id, kind: .reRing), session: session, now: now.addingTimeInterval(130)
        )
        #expect(result.outcome == .scheduleReRing(after: 120, cancel: [pending]))
        #expect(result.session?.reRingCount == 2)
    }

    @Test
    func reRingsStopAtTheCapButTheSessionSurvives() {
        let id = UUID()
        var time = now
        var session = WakeStateMachine.dismiss(context(id: id), session: nil, now: time).session
        for _ in 1..<10 {
            time += 130
            session = WakeStateMachine.dismiss(context(id: id, kind: .reRing), session: session, now: time).session
        }
        #expect(session?.reRingCount == 10)
        let result = WakeStateMachine.dismiss(context(id: id, kind: .reRing), session: session, now: time + 130)
        #expect(result.outcome == .exhausted(cancel: []))
        #expect(result.session != nil)
    }

    @Test
    func aReRingAfterSolvingIsStale() {
        let result = WakeStateMachine.dismiss(context(kind: .reRing), session: nil, now: now)
        #expect(result.outcome == .stale)
        #expect(result.session == nil)
    }

    @Test
    func aNewMorningStartsAFreshSession() throws {
        let id = UUID(), leftover = UUID()
        var session = try #require(WakeStateMachine.dismiss(context(id: id), session: nil, now: now).session)
        session.reRingIDs = [leftover]
        let tomorrow = now.addingTimeInterval(24 * 3600)
        let result = WakeStateMachine.dismiss(context(id: id), session: session, now: tomorrow)
        #expect(result.outcome == .scheduleReRing(after: 120, cancel: [leftover]))
        #expect(result.session?.reRingCount == 1)
        #expect(result.session?.startedAt == tomorrow)
        #expect(result.session?.id != session.id)
    }

    @Test
    func anEasyAlarmCannotReplaceAHardUnsolvedOne() {
        let hard = context(problems: 4, difficulty: .hard, toughLove: true, stayAwake: true)
        let first = WakeStateMachine.dismiss(hard, session: nil, now: now)
        let result = WakeStateMachine.dismiss(
            context(problems: 2, difficulty: .easy), session: first.session, now: now.addingTimeInterval(60)
        )
        #expect(result.session?.context.problemCount == 4)
        #expect(result.session?.context.difficulty == .hard)
        #expect(result.session?.context.toughLove == true)
        #expect(result.session?.context.stayAwakeCheck == true)
        #expect(result.session?.id == first.session?.id)
    }

    @Test
    func aStayAwakeCheckDoesNotTurnAWakeUpIntoACheck() {
        let main = context()
        let first = WakeStateMachine.dismiss(main, session: nil, now: now)
        let result = WakeStateMachine.dismiss(
            context().stayAwakeVariant(), session: first.session, now: now.addingTimeInterval(60)
        )
        #expect(result.session?.context.kind == .main)
        #expect(result.session?.context.problemCount == 3)
    }

    @Test
    func contextSurvivesAJSONRoundTrip() {
        let original = context(toughLove: true, stayAwake: true)
        #expect(WakeContext(json: original.json) == original)
        #expect(WakeContext(json: "not json") == nil)
    }

    @Test
    func stayAwakeVariantIsASingleQuestion() {
        let variant = context(stayAwake: true).stayAwakeVariant()
        #expect(variant.kind == .stayAwake)
        #expect(variant.problemCount == 1)
        #expect(!variant.stayAwakeCheck)
    }
}

struct AlarmItemTests {
    @Test
    func problemCountIsClampedToTwoThroughFour() {
        #expect(AlarmItem(problemCount: 0).problemCount == 2)
        #expect(AlarmItem(problemCount: 3).problemCount == 3)
        #expect(AlarmItem(problemCount: 9).problemCount == 4)
    }

    @Test
    func toughLoveRaisesEasyToMedium() {
        #expect(AlarmItem(difficulty: .easy, toughLove: true).effectiveDifficulty == .medium)
        #expect(AlarmItem(difficulty: .hard, toughLove: true).effectiveDifficulty == .hard)
        #expect(AlarmItem(difficulty: .easy).effectiveDifficulty == .easy)
    }
}
