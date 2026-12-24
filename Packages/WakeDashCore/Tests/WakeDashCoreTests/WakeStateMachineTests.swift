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
            sound: .sunrise, toughLove: toughLove, wakeCheckMinutes: stayAwake ? 7 : nil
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
        #expect(result.session?.context.wakeCheckMinutes == 7)
        #expect(result.session?.id == first.session?.id)
    }

    @Test
    func aStayAwakeCheckDoesNotTurnAWakeUpIntoACheck() {
        let main = context()
        let first = WakeStateMachine.dismiss(main, session: nil, now: now)
        let result = WakeStateMachine.dismiss(
            context().followUp(), session: first.session, now: now.addingTimeInterval(60)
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

    /// Alarms scheduled by the first build are still in the system after an update.
    @Test
    func contextsFromTheFirstBuildStillWork() throws {
        let id = UUID()
        let json = #"{"alarmID":"\#(id)","kind":"main","label":"Gym","problemCount":3,"difficulty":"hard","sound":"pulse","toughLove":true,"stayAwakeCheck":true}"#
        let context = try #require(WakeContext(json: json))
        #expect(context.mission == .math)
        #expect(context.wakeCheckMinutes == 7)
        #expect(context.sound == .pulse)
    }

    @Test
    func aBarcodeMissionWithoutACodeFallsBackToMath() {
        #expect(WakeContext(alarm: AlarmItem(mission: .barcode)).mission == .math)
        let context = WakeContext(alarm: AlarmItem(mission: .barcode, barcode: Barcode(payload: "123"), problemCount: 5))
        #expect(context.mission == .barcode)
        #expect(context.problemCount == 1)
        #expect(context.followUp().mission == .math)
    }

    @Test
    func acceptingAnyCodeNeedsNoRegisteredOne() {
        let alarm = AlarmItem(mission: .barcode, barcode: Barcode(payload: "123"), acceptsAnyCode: true)
        let context = WakeContext(alarm: alarm)
        #expect(context.mission == .barcode)
        #expect(context.barcode == nil)
        #expect(WakeContext(json: context.json) == context)
        #expect(!context.followUp().acceptsAnyCode)
    }

    /// The JSON is compared to notice changes, so a new key would reschedule every alarm after the update.
    @Test
    func alarmsThatDoNotAcceptAnyCodeKeepTheirJSON() {
        #expect(!WakeContext(alarm: AlarmItem()).json.contains("acceptsAnyCode"))
    }

    @Test
    func anAlarmForAnyCodeDoesNotReplaceTheOneToFind() {
        let one = WakeContext(alarm: AlarmItem(mission: .barcode, barcode: Barcode(payload: "123")))
        let any = WakeContext(alarm: AlarmItem(mission: .barcode, acceptsAnyCode: true))
        for (first, second) in [(one, any), (any, one)] {
            let session = WakeStateMachine.dismiss(first, session: nil, now: now).session
            let merged = WakeStateMachine.dismiss(second, session: session, now: now.addingTimeInterval(60)).session
            #expect(merged?.context.barcode?.payload == "123")
            #expect(merged?.context.acceptsAnyCode == false)
        }
    }

    @Test
    func aDifferentMissionDoesNotReplaceTheUnfinishedOne() {
        let first = WakeStateMachine.dismiss(
            WakeContext(alarm: AlarmItem(mission: .memory, problemCount: 5)), session: nil, now: now
        )
        let result = WakeStateMachine.dismiss(context(), session: first.session, now: now.addingTimeInterval(60))
        #expect(result.session?.context.mission == .memory)
        #expect(result.session?.context.problemCount == 5)
    }

    @Test
    func theFollowUpIsASingleQuestion() {
        let variant = context(stayAwake: true).followUp()
        #expect(variant.kind == .stayAwake)
        #expect(variant.problemCount == 1)
        #expect(variant.wakeCheckMinutes == nil)
    }
}

struct AlarmItemTests {
    @Test
    func problemCountStaysBetweenOneAndTen() {
        #expect(AlarmItem(problemCount: 0).problemCount == 1)
        #expect(AlarmItem(problemCount: 3).problemCount == 3)
        #expect(AlarmItem(problemCount: 99).problemCount == 10)
    }

    @Test
    func toughLoveRaisesEasyToMedium() {
        #expect(AlarmItem(difficulty: .easy, toughLove: true).effectiveDifficulty == .medium)
        #expect(AlarmItem(difficulty: .hard, toughLove: true).effectiveDifficulty == .hard)
        #expect(AlarmItem(difficulty: .easy).effectiveDifficulty == .easy)
    }
}
