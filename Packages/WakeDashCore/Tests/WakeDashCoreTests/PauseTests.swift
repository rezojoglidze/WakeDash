import Foundation
import Testing
@testable import WakeDashCore
import WakeDashTestSupport

private let weekdays = [2, 3, 4, 5, 6]

/// Skipping rings must never cost the user one they wanted.
@MainActor
struct PauseTests {
    /// Wednesday 06:00, an alarm at 7 on weekdays.
    private func environment(_ days: [Int] = weekdays) async -> (TestEnvironment, AlarmItem) {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7, weekdays: days)
        await env.engine.save(alarm)
        return (env, alarm)
    }

    private func date(_ day: Int, _ hour: Int = 7, _ minute: Int = 0, month: Int = 12) throws -> Date {
        let year = month == 12 ? 2026 : 2027
        return try #require(TestEnvironment.calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        ))
    }

    /// Whether anything the system has would ring at this moment.
    private func rings(_ env: TestEnvironment, at date: Date) -> Bool {
        let parts = TestEnvironment.calendar.dateComponents([.hour, .minute, .weekday], from: date)
        return env.system.scheduled.values.contains { scheduled in
            switch scheduled.trigger {
            case .fixed(let fixed): fixed == date
            case .time(let hour, let minute, let days): hour == parts.hour && minute == parts.minute && days.contains(parts.weekday ?? 0)
            }
        }
    }

    @Test
    func skippingLeavesOutExactlyOneMorning() async throws {
        let (env, alarm) = await environment()
        await env.engine.skipNext(id: alarm.id)
        #expect(!rings(env, at: try date(2)), "Today is skipped")
        for minute in 1...15 { #expect(!rings(env, at: try date(2, 7, minute)), "And so are its backups") }
        for day in [3, 4, 7, 8, 9, 10, 11, 14, 15, 16] { #expect(rings(env, at: try date(day)), "December \(day)") }
        #expect(try #require(env.engine.alarm(id: alarm.id)).nextFireDate(after: env.now, calendar: env.calendar) == date(3))
        #expect(try #require(env.engine.alarm(id: alarm.id)).skippedFireDate(after: env.now, calendar: env.calendar) == date(2))
    }

    /// The case that matters most: nobody opens the app again.
    @Test
    func theSkippedWeekdayComesBackWithoutTheApp() async throws {
        let (env, alarm) = await environment([4])
        await env.engine.skipNext(id: alarm.id)
        #expect(!rings(env, at: try date(2)))
        #expect(rings(env, at: try date(9)))
        #expect(rings(env, at: try date(9, 7, 2)), "The first ring after a pause has backups too")
        #expect(rings(env, at: try date(16)))
        #expect(rings(env, at: try date(23)))
    }

    @Test
    func theWeeklyAlarmReturnsAsSoonAsThePauseIsOver() async throws {
        let (env, alarm) = await environment()
        await env.engine.skipNext(id: alarm.id)
        #expect(env.system.ids(of: .main).count > 1)
        env.now = try date(2, 7, 5)
        await env.engine.refresh()
        #expect(try #require(env.engine.alarm(id: alarm.id)).pausedUntil == nil)
        #expect(env.system.scheduled[alarm.id]?.trigger == .time(hour: 7, minute: 0, weekdays: weekdays))
        #expect(env.system.ids(of: .main) == [alarm.id], "Nothing of the pause is left")
        #expect(env.router.challenge == nil, "A skipped ring wasn't missed")
    }

    @Test
    func aRingIgnoredAfterThePauseStillCounts() async throws {
        let (env, alarm) = await environment()
        await env.engine.skipNext(id: alarm.id)
        env.now = try date(3, 7, 10)
        await env.engine.refresh()
        #expect(env.router.challenge?.mode == .wake)
        #expect(env.store.session?.context.alarmID == alarm.id)
    }

    @Test
    func answeringAStandInPutsTheWeekBack() async throws {
        let (env, alarm) = await environment([4])
        await env.engine.skipNext(id: alarm.id)
        env.now = try date(9, 7, 0)
        let standIn = try #require(env.system.scheduled.first { $0.value.trigger == .fixed(env.now) }?.key)
        env.system.alerting = [standIn]
        await env.engine.refresh()
        #expect(env.store.session?.context.alarmID == alarm.id, "It is as real as the weekly one")
        #expect(env.system.scheduled[standIn] != nil, "And isn't silenced by looking at it")
        try env.system.stop(id: standIn)
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        await env.engine.refresh()
        #expect(env.system.scheduled[alarm.id]?.trigger == .time(hour: 7, minute: 0, weekdays: [4]))
        #expect(env.system.ids(of: .main) == [alarm.id])
    }

    @Test
    func aLongerStretchIsSilentUntilItsLastDay() async throws {
        let (env, alarm) = await environment()
        await env.engine.pause(id: alarm.id, until: try date(16, 0))
        for day in [2, 3, 4, 7, 8, 9, 10, 11, 14, 15] { #expect(!rings(env, at: try date(day)), "December \(day)") }
        for day in [16, 17, 18, 21, 22] { #expect(rings(env, at: try date(day)), "December \(day)") }
        env.now = try date(10, 9)
        await env.engine.refresh()
        #expect(env.router.challenge == nil)
        #expect(!rings(env, at: try date(11)))
        #expect(rings(env, at: try date(16)))
    }

    @Test
    func undoingASkipRestoresEverything() async throws {
        let (env, alarm) = await environment()
        let before = env.system.scheduled.filter { $0.value.context.kind == .main }
        await env.engine.skipNext(id: alarm.id)
        await env.engine.pause(id: alarm.id, until: nil)
        #expect(env.system.scheduled.filter { $0.value.context.kind == .main } == before)
        #expect(rings(env, at: try date(2)))
    }

    @Test
    func refreshingDuringAPauseChangesNothing() async {
        let (env, alarm) = await environment()
        await env.engine.skipNext(id: alarm.id)
        let before = env.system.scheduled
        for _ in 0..<4 { await env.engine.refresh() }
        #expect(env.system.scheduled == before)
    }

    @Test
    func deletingOrSwitchingOffLeavesNoStandIn() async {
        let (env, alarm) = await environment()
        await env.engine.skipNext(id: alarm.id)
        await env.engine.setEnabled(false, id: alarm.id)
        #expect(env.system.scheduled.isEmpty)
        await env.engine.setEnabled(true, id: alarm.id)
        #expect(env.engine.alarm(id: alarm.id)?.pausedUntil == nil, "Switched on means it rings")
        await env.engine.skipNext(id: alarm.id)
        await env.engine.delete(id: alarm.id)
        #expect(env.system.scheduled.isEmpty)
    }

    @Test
    func aStandInTheSystemRefusesIsReported() async {
        let (env, alarm) = await environment()
        env.system.limit = 1
        env.system.scheduled = [:]
        await env.engine.skipNext(id: alarm.id)
        #expect(env.engine.issue == .tooManyAlarms)
        #expect(env.engine.unscheduled == [alarm.id])
    }

    @Test
    func oneTimeAlarmsHaveNothingToSkip() async {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7)
        await env.engine.save(alarm)
        await env.engine.skipNext(id: alarm.id)
        #expect(env.engine.alarm(id: alarm.id)?.pausedUntil == nil)
    }

    @Test
    func theEveningBeforeASkippedMorningIsQuiet() async throws {
        let (env, alarm) = await environment()
        // Wednesday evening, before the wind-down for Thursday.
        env.now = try date(2, 12)
        await env.engine.skipNext(id: alarm.id)
        let reminders = ReminderPlanner.reminders(
            for: env.engine.alarms, sleepGoalHours: 8, now: env.now, calendar: env.calendar
        )
        #expect(!reminders.contains { $0.repeats && $0.fireComponents.weekday == 4 }, "Not every Wednesday")
        #expect(reminders.contains { !$0.repeats && $0.fireComponents.day == 9 }, "But the next one")
        #expect(reminders.contains { $0.repeats && $0.fireComponents.weekday == 5 })
    }

    /// Ledgers written by the previous version have no stand-ins.
    @Test
    func anOldLedgerCanStillBeRead() throws {
        let old = #"{"backupIDs":[],"fingerprint":"7:0"}"#
        let ledger = try JSONDecoder().decode(AlarmLedger.self, from: Data(old.utf8))
        #expect(ledger.fingerprint == "7:0")
        #expect(ledger.standInIDs == nil)
    }
}
