import Foundation
import Testing
import WakeDashCore
import WakeDashTestSupport

@MainActor
struct GlanceTests {
    @Test
    func widgetsGetTheNextRingsInOrder() async throws {
        let daily = AlarmItem(hour: 7, label: "Gym", weekdays: Array(1...7)), once = AlarmItem(hour: 9)
        let env = TestEnvironment(alarms: [daily, AlarmItem(hour: 8, isEnabled: false)])
        await env.engine.save(once)
        await env.engine.refresh()
        let board = try #require(env.glances.board)
        #expect(board.rings.count == 12)
        #expect(board.rings.map(\.date) == board.rings.map(\.date).sorted())
        #expect(board.rings.count { $0.alarmID == once.id } == 1, "A one-time alarm rings once")
        let first = try #require(board.next(after: env.now))
        #expect(first.alarmID == daily.id)
        #expect(first.isRepeating)
        #expect(first.date.timeIntervalSince(board.bedtime(for: first)) == 8 * 3600)
        #expect(board.next(after: first.date)?.alarmID == once.id)
        #expect(try JSONDecoder().decode(WidgetBoard.self, from: JSONEncoder().encode(board)) == board)
    }

    @Test
    func widgetsNeverPromiseAnAlarmThatCannotRing() async {
        let env = TestEnvironment(alarms: [AlarmItem(hour: 7, weekdays: Array(1...7))], permission: .denied)
        await env.engine.refresh()
        #expect(env.glances.board?.rings.isEmpty == true)
    }

    @Test
    func skippingFromTheWidgetMovesItOn() async throws {
        let alarm = AlarmItem(hour: 7, weekdays: Array(1...7))
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.refresh()
        let before = try #require(env.glances.board?.next(after: env.now))
        await env.engine.skipNext(id: alarm.id)
        let after = try #require(env.glances.board?.next(after: env.now))
        #expect(after.date == before.date.addingTimeInterval(86_400))
    }

    @Test
    func theDriftIsShownFromStopUntilTheMissionIsDone() async throws {
        let alarm = AlarmItem(hour: 6, label: "Gym", weekdays: Array(1...7))
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.refresh()
        #expect(env.glances.drift == nil)
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        #expect(env.glances.drift == Drift(ringsAt: env.now.addingTimeInterval(120), label: "Gym", stops: 1))
        env.advance(by: 120)
        await env.engine.handleDismissal(WakeContext(alarm: alarm, kind: .reRing))
        #expect(env.glances.drift?.stops == 2)

        let request = try #require(env.router.challenge)
        await env.engine.completeChallenge(
            episode: try #require(request.session).id, solved: request.config,
            record: WakeRecord(date: env.now, solveSeconds: 20, problemCount: 3, wrongAnswers: 0, difficulty: .medium)
        )
        #expect(env.glances.drift == nil)
    }

    @Test
    func aLeftoverDriftIsTakenAwayOnTheNextLaunch() async {
        let env = TestEnvironment()
        await env.glances.show(Drift(ringsAt: env.now, label: "", stops: 1), place: "")
        await env.engine.refresh()
        #expect(env.glances.drift == nil)
    }
}
