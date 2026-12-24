import Foundation
import Testing
import WakeDashCore
import WakeDashTestSupport

private let weekdays = [2, 3, 4, 5, 6]

@MainActor
private func finish(_ env: TestEnvironment, seconds: Double = 20) async throws {
    let session = try #require(env.store.session)
    await env.engine.completeChallenge(
        episode: session.id, solved: ChallengeConfig(context: session.context), record: record(env, seconds: seconds)
    )
}

@MainActor
private func record(_ env: TestEnvironment, seconds: Double = 20) -> WakeRecord {
    WakeRecord(date: env.now, solveSeconds: seconds, problemCount: 3, wrongAnswers: 0, difficulty: .medium)
}

// MARK: - Scheduling

@MainActor
struct SchedulingEngineTests {
    @Test
    func savingSchedulesTheAlarm() async {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        await env.engine.save(alarm)
        #expect(env.system.scheduled[alarm.id]?.trigger == .time(hour: 7, minute: 0, weekdays: weekdays))
        #expect(env.engine.unscheduled.isEmpty)
        #expect(env.engine.issue == nil)
    }

    /// The permission prompt makes the app inactive and active again, which triggers a refresh before the
    /// alarm is scheduled. That refresh used to conclude the alarm had already rung and switch it off.
    @Test
    func aRefreshBeforeSchedulingDoesNotSwitchOffANewOneShot() async throws {
        let alarm = AlarmItem(hour: 7)
        let env = TestEnvironment()
        env.store.ledger[alarm.id] = AlarmLedger(dueDate: env.now.addingTimeInterval(3600))
        env.repository.items = [alarm]
        await env.engine.refresh()
        #expect(try #require(env.engine.alarm(id: alarm.id)).isEnabled)
        #expect(env.system.scheduled[alarm.id] != nil)
    }

    @Test
    func anAlarmTheSystemRefusesIsReportedNotHidden() async {
        let env = TestEnvironment(permission: .denied)
        env.system.permissionAfterPrompt = .denied
        let alarm = AlarmItem(hour: 7)
        await env.engine.save(alarm)
        #expect(env.engine.unscheduled == [alarm.id])
        #expect(env.engine.permission == .denied)
        #expect(env.engine.issue == nil, "The list explains a missing permission; an alert would repeat it")
    }

    @Test
    func anUnexpectedSchedulingFailureRaisesAnAlert() async {
        let env = TestEnvironment()
        env.system.schedulingFailures = 1
        await env.engine.save(AlarmItem(hour: 7))
        #expect(env.engine.unscheduled.count == 1)
        #expect(env.engine.issue == .scheduling)
    }

    @Test
    func reachingTheSystemLimitIsExplained() async {
        let env = TestEnvironment()
        env.system.limit = 0
        await env.engine.save(AlarmItem(hour: 7))
        #expect(env.engine.issue == .tooManyAlarms)
    }

    @Test
    func grantingPermissionLaterSchedulesWaitingAlarms() async {
        let env = TestEnvironment(alarms: [AlarmItem(hour: 7, weekdays: [2])], permission: .notDetermined)
        await env.engine.refresh()
        #expect(env.engine.unscheduled.count == 1)
        await env.engine.requestAuthorization()
        #expect(env.engine.unscheduled.isEmpty)
        #expect(env.system.ids(of: .main).count == 1)
    }

    @Test
    func revokedPermissionIsNoticedAndLeadsToNoMission() async {
        let alarm = AlarmItem(hour: 7, weekdays: Array(1...7))
        let env = TestEnvironment()
        await env.engine.save(alarm)
        env.system.permission = .denied
        env.advance(by: 3700)
        await env.engine.refresh()
        #expect(env.engine.unscheduled == [alarm.id])
        env.system.permission = .authorized
        await env.engine.refresh()
        #expect(env.router.challenge == nil, "It couldn't ring at seven, so it wasn't ignored")
        #expect(env.engine.unscheduled.isEmpty)
    }

    @Test
    func refreshRestoresARepeatingAlarmTheSystemLost() async {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.refresh()
        #expect(env.system.scheduled[alarm.id] != nil)
    }

    /// The app can be killed after an edit was saved and before the system heard about it.
    @Test
    func refreshReplacesAnOutdatedSystemAlarm() async throws {
        let env = TestEnvironment()
        var alarm = AlarmItem(hour: 7, weekdays: weekdays)
        await env.engine.save(alarm)
        alarm.hour = 9
        alarm.difficulty = .hard
        try env.repository.save(alarm)
        await env.engine.refresh()
        #expect(env.system.scheduled[alarm.id]?.trigger == .time(hour: 9, minute: 0, weekdays: weekdays))
        #expect(env.system.scheduled[alarm.id]?.context.difficulty == .hard)
        #expect(env.system.ids(of: .main).count == 1)
    }

    @Test
    func refreshingRepeatedlyChangesNothing() async {
        let env = TestEnvironment()
        await env.engine.save(AlarmItem(hour: 7, weekdays: weekdays))
        let before = env.system.scheduled
        for _ in 0..<5 { await env.engine.refresh() }
        #expect(env.system.scheduled == before)
    }

    @Test
    func editingLeavesNothingOfTheOldAlarm() async {
        let env = TestEnvironment()
        var alarm = AlarmItem(hour: 7, weekdays: weekdays)
        await env.engine.save(alarm)
        alarm.hour = 9
        await env.engine.save(alarm)
        let hours = env.system.scheduled.values.map { scheduled -> Int? in
            if case .time(let hour, _, _) = scheduled.trigger { hour } else { nil }
        }
        #expect(hours.allSatisfy { $0 == 9 })
        #expect(env.system.ids(of: .main).count == 1)
    }

    @Test
    func aOneShotThatHasRungIsSwitchedOff() async throws {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7)
        await env.engine.save(alarm)
        env.advance(by: 4 * 3600)
        env.system.scheduled = [:]
        await env.engine.refresh()
        #expect(try #require(env.engine.alarm(id: alarm.id)).isEnabled == false)
        #expect(env.system.scheduled.isEmpty)
    }

    @Test
    func failingToListAlarmsSwitchesNothingOff() async throws {
        let alarm = AlarmItem(hour: 7)
        let env = TestEnvironment(alarms: [alarm])
        env.system.listingFails = true
        await env.engine.refresh()
        #expect(try #require(env.engine.alarm(id: alarm.id)).isEnabled)
    }

    @Test
    func rapidTogglingEndsInTheLastState() async {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        async let a: Void = env.engine.setEnabled(false, id: alarm.id)
        async let b: Void = env.engine.setEnabled(true, id: alarm.id)
        async let c: Void = env.engine.setEnabled(false, id: alarm.id)
        _ = await (a, b, c)
        let isOn = env.engine.alarm(id: alarm.id)?.isEnabled ?? false
        #expect(!env.system.scheduled.isEmpty == isOn)
    }

    @Test
    func aFailedSaveIsReportedAndSchedulesNothing() async {
        let env = TestEnvironment()
        env.repository.fails = true
        await env.engine.save(AlarmItem())
        #expect(env.engine.issue == .saving)
        #expect(env.system.scheduled.isEmpty)
    }

    /// An alarm that can't be seen can't be switched off either.
    @Test
    func aDeletedAlarmThatCouldNotBeCancelledIsRemovedLater() async {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        await env.engine.save(alarm)
        env.system.cancellationFails = true
        await env.engine.delete(id: alarm.id)
        #expect(!env.system.scheduled.isEmpty)
        env.system.cancellationFails = false
        await env.engine.refresh()
        #expect(env.system.scheduled.isEmpty)
    }
}

// MARK: - Backups

@MainActor
struct BackupTests {
    @Test
    func everyAlarmHasBackupsThatNeedNoneOfOurCode() async {
        let env = TestEnvironment()
        await env.engine.save(AlarmItem(hour: 7, weekdays: weekdays))
        let expected = (1...5).map { AlarmTrigger.time(hour: 7, minute: $0 * 2, weekdays: weekdays) }
        #expect(Set(env.system.triggers(of: .backup)) == Set(expected))
    }

    @Test
    func answeringTheAlarmTakesBackTodaysBackupsOnly() async {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        await env.engine.save(alarm)
        env.advance(by: 3600)
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        // It is Wednesday (4).
        #expect(env.system.triggers(of: .backup).allSatisfy {
            if case .time(_, _, let days) = $0 { days == [2, 3, 5, 6] } else { false }
        })
        env.advance(by: 3600)
        await env.engine.refresh()
        #expect(env.system.triggers(of: .backup).contains(.time(hour: 7, minute: 2, weekdays: weekdays)))
    }

    @Test
    func backupsOfAOneShotAreGoneOnceAnswered() async {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7)
        await env.engine.save(alarm)
        #expect(env.system.ids(of: .backup).count == 5)
        env.advance(by: 3600)
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        #expect(env.system.ids(of: .backup).isEmpty)
    }

    /// Set at 7:01 for 7:00, the alarm is for tomorrow. A backup at 7:02 would ring in a minute.
    @Test
    func anAlarmSetJustAfterItsTimeDoesNotRingToday() async {
        let env = TestEnvironment()
        env.advance(by: 3660)
        await env.engine.save(AlarmItem(hour: 7))
        #expect(env.system.ids(of: .backup).isEmpty)
        await env.engine.save(AlarmItem(hour: 7, weekdays: Array(1...7)))
        #expect(env.system.triggers(of: .backup).allSatisfy {
            if case .time(_, _, let days) = $0 { !days.contains(4) } else { false }
        })
    }

    @Test
    func backupsAfterMidnightBelongToTheNextDay() {
        let rings = BackupPlanner.rings(
            for: AlarmItem(hour: 23, minute: 59, weekdays: [7]), depth: 1, answeredAt: nil,
            now: Date(timeIntervalSince1970: 1_796_191_200), calendar: TestEnvironment.calendar
        )
        #expect(rings.map(\.trigger) == [.time(hour: 0, minute: 1, weekdays: [1])])
    }

    @Test
    func aBackupStartsTheMissionIfTheAlarmWasSilencedUnnoticed() async throws {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        await env.engine.save(alarm)
        env.advance(by: 3720)
        await env.engine.handleDismissal(WakeContext(alarm: alarm, kind: .backup))
        #expect(env.store.session?.context.kind == .main)
        #expect(env.router.challenge?.mode == .wake)
        #expect(env.system.ids(of: .reRing).count == 3)
    }

    @Test
    func aBackupAfterTheMissionStartsNothing() async throws {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7, weekdays: weekdays, wakeCheckMinutes: nil)
        await env.engine.save(alarm)
        env.advance(by: 3600)
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        try await finish(env)
        env.advance(by: 60)
        await env.engine.handleDismissal(WakeContext(alarm: alarm, kind: .backup))
        #expect(env.store.session == nil)
    }

    @Test
    func manyAlarmsShareTheBudgetAndStayFirst() async {
        let alarms = (0..<20).map { AlarmItem(hour: 7, minute: $0, weekdays: weekdays) }
        let env = TestEnvironment(alarms: alarms)
        env.system.limit = 25
        await env.engine.refresh()
        #expect(env.system.ids(of: .main).count == 20)
        #expect(env.engine.unscheduled.isEmpty)
        #expect(env.engine.issue == nil, "Missing backups are no reason to alarm the user")
    }

    /// Every attempt makes the system report a change, so retrying at once would never end.
    @Test
    func refusedBackupsAreNotRetriedEndlessly() async {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment()
        env.system.limit = 3
        await env.engine.save(alarm)
        let first = Set(env.system.scheduled.keys)
        #expect(first.count == 3)
        for _ in 0..<5 { await env.engine.refresh() }
        #expect(Set(env.system.scheduled.keys) == first)

        env.system.limit = .max
        env.advance(by: 11 * 60)
        await env.engine.refresh()
        #expect(env.system.ids(of: .backup).count == 5)
    }

    @Test
    func answeringTakesRefusedBackupsBackWithoutWaiting() async {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment()
        env.advance(by: 3500)
        env.system.limit = 3
        await env.engine.save(alarm)
        env.system.limit = .max
        env.advance(by: 100)
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        #expect(env.system.triggers(of: .backup).allSatisfy {
            if case .time(_, _, let days) = $0 { !days.contains(4) } else { false }
        })
    }

    @Test
    func openingTheAppAfterAnUnreportedDismissalLeadsToTheMission() async throws {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        await env.engine.save(alarm)
        env.advance(by: 3600)
        env.system.ringAndSwipeAway(alarm.id)
        env.advance(by: 30)
        await env.engine.refresh()
        #expect(env.router.challenge?.mode == .wake)
        try await finish(env)
        env.router.challenge = nil
        await env.engine.refresh()
        #expect(env.router.challenge == nil, "Once is enough")
    }

    @Test
    func aMissedOneShotLeadsToTheMissionToo() async throws {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7)
        await env.engine.save(alarm)
        env.advance(by: 3700)
        env.system.ringAndSwipeAway(alarm.id)
        await env.engine.refresh()
        #expect(env.router.challenge?.mode == .wake)
        #expect(try #require(env.engine.alarm(id: alarm.id)).isEnabled == false)
    }

    @Test
    func hoursLaterAnUnansweredAlarmIsForgotten() async {
        let env = TestEnvironment()
        await env.engine.save(AlarmItem(hour: 7, weekdays: weekdays))
        env.advance(by: 3 * 3600)
        await env.engine.refresh()
        #expect(env.router.challenge == nil)
    }
}

// MARK: - Time

@MainActor
struct TimeChangeTests {
    @Test
    func flyingPastTheAlarmTimeIsNotIgnoringIt() async throws {
        let env = TestEnvironment()
        await env.engine.save(AlarmItem(hour: 7, weekdays: weekdays))
        await env.engine.refresh()
        // 06:10 in London becomes 07:10 in Paris.
        env.advance(by: 600)
        env.calendar.timeZone = try #require(TimeZone(identifier: "Europe/Paris"))
        await env.engine.refresh()
        #expect(env.router.challenge == nil)
    }

    @Test
    func aOneShotStaysSetWhenTheZoneMovesItsDueDate() async throws {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7)
        await env.engine.save(alarm)
        env.calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        await env.engine.refresh()
        let due = try #require(env.store.ledger[alarm.id]?.dueDate)
        #expect(due.timeIntervalSince(env.now) == 6 * 3600)
        #expect(try #require(env.engine.alarm(id: alarm.id)).isEnabled)
    }

    @Test
    func daylightSavingKeepsTheWallClockTime() async throws {
        let env = TestEnvironment()
        env.calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        // Saturday 2027-03-27 20:00 UTC; the clocks go forward that night.
        env.now = Date(timeIntervalSince1970: 1_806_177_600)
        let alarm = AlarmItem(hour: 7)
        await env.engine.save(alarm)
        let due = try #require(env.store.ledger[alarm.id]?.dueDate)
        #expect(env.calendar.dateComponents([.hour, .minute], from: due) == DateComponents(hour: 7, minute: 0))
        #expect(env.system.scheduled[alarm.id]?.trigger == .time(hour: 7, minute: 0, weekdays: []))
    }
}

// MARK: - Keep ringing until solved

@MainActor
struct EpisodeTests {
    @Test
    func dismissingSchedulesReRingsAndShowsTheMission() async {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        let expected = [120.0, 240, 360].map { AlarmTrigger.fixed(env.now.addingTimeInterval($0)) }
        #expect(Set(env.system.triggers(of: .reRing)) == Set(expected))
        #expect(Set(env.store.session?.reRingIDs ?? []) == Set(env.system.ids(of: .reRing)))
        #expect(env.router.challenge?.mode == .wake)
    }

    @Test
    func aDismissedOneShotIsSwitchedOffRightAway() async throws {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7)
        await env.engine.save(alarm)
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        #expect(try #require(env.engine.alarm(id: alarm.id)).isEnabled == false)
    }

    @Test
    func aFailedReRingIsRetried() async {
        let env = TestEnvironment()
        env.system.schedulingFailures = 1
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem()))
        #expect(env.system.ids(of: .reRing).count == 3)
    }

    @Test
    func progressKeepsTheOldReRingsIfNewOnesFail() async throws {
        let env = TestEnvironment()
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem()))
        let pending = Set(env.system.ids(of: .reRing))
        env.system.schedulingFailures = 2
        await env.engine.recordProgress(MissionProgress(solved: 1), episode: try #require(env.store.session).id)
        #expect(Set(env.system.ids(of: .reRing)) == pending)
        #expect(Set(env.store.session?.reRingIDs ?? []) == pending)
    }

    /// Quick answers used to schedule overlapping re-rings and remember only one of them.
    @Test
    func quickAnswersLeaveNoOrphanedReRing() async throws {
        let env = TestEnvironment()
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem(wakeCheckMinutes: nil)))
        let session = try #require(env.store.session)
        async let a: Void = env.engine.recordProgress(MissionProgress(solved: 1), episode: session.id)
        async let b: Void = env.engine.recordProgress(MissionProgress(solved: 2), episode: session.id)
        async let c: Void = env.engine.completeChallenge(
            episode: session.id, solved: ChallengeConfig(context: session.context), record: record(env)
        )
        _ = await (a, b, c)
        #expect(env.store.session == nil)
        #expect(env.system.scheduled.isEmpty)
    }

    @Test
    func solvingWhileTheReRingIsBeingScheduledCancelsIt() async throws {
        let env = TestEnvironment()
        var solving: Task<Void, Never>?
        env.system.duringSchedule = { [unowned env] in
            guard solving == nil, let session = env.store.session else { return }
            solving = Task {
                await env.engine.completeChallenge(
                    episode: session.id, solved: ChallengeConfig(context: session.context), record: record(env)
                )
            }
            await Task.yield()
        }
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem(wakeCheckMinutes: nil)))
        await solving?.value
        #expect(env.store.session == nil)
        #expect(env.system.scheduled.isEmpty)
    }

    @Test
    func workingOnTheMissionPushesTheRingBackButNotOnEveryTap() async throws {
        let env = TestEnvironment()
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem()))
        let episode = try #require(env.store.session).id
        let first = Set(env.system.ids(of: .reRing))
        env.advance(by: 5)
        await env.engine.noteActivity(episode: episode)
        #expect(Set(env.system.ids(of: .reRing)) == first)
        env.advance(by: 40)
        await env.engine.noteActivity(episode: episode)
        #expect(env.system.triggers(of: .reRing).contains(.fixed(env.now.addingTimeInterval(120))))
        #expect(env.system.ids(of: .reRing).count == 3)
    }

    /// The process can die at any moment; the next launch has to continue where it stopped.
    @Test
    func aRelaunchResumesTheMissionWithItsProgress() async throws {
        let env = TestEnvironment()
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem()))
        let session = try #require(env.store.session)
        await env.engine.recordProgress(MissionProgress(solved: 2, mistakes: 1), episode: session.id)

        let router = AppRouter()
        let relaunched = WakeEngine(
            system: env.system, repository: env.repository, history: env.history, store: env.store,
            reminders: env.reminders, glances: env.glances, preferences: env.preferences, router: router,
            now: { env.now }, calendar: { env.calendar }
        )
        await relaunched.refresh()
        #expect(router.challenge?.mode == .wake)
        #expect(router.challenge?.session?.id == session.id)
        #expect(router.challenge?.session?.progress?.solved == 2)
        #expect(env.system.ids(of: .reRing).count == 3)
    }

    /// "Good morning" left on screen used to block every later mission.
    @Test
    func aNewEpisodeReplacesAFinishedOneOnScreen() async throws {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        let first = env.router.challenge?.id
        try await finish(env)
        #expect(env.router.challenge?.id == first)
        env.advance(by: 7 * 60)
        await env.engine.handleDismissal(WakeContext(alarm: alarm).followUp())
        #expect(env.router.challenge?.id != first)
    }

    @Test
    func solvingAnOutdatedMissionDoesNotEndAStricterOne() async throws {
        let env = TestEnvironment()
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem(problemCount: 2, difficulty: .easy)))
        let easy = try #require(env.router.challenge)
        env.advance(by: 60)
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem(problemCount: 4, difficulty: .hard)))
        await env.engine.completeChallenge(
            episode: try #require(easy.session).id, solved: easy.config, record: record(env)
        )
        #expect(env.store.session != nil)
        #expect(env.engine.records.isEmpty)
        #expect(env.router.challenge?.config.problemCount == 4)
    }

    @Test
    func anOldUnfinishedMissionExpires() async {
        let env = TestEnvironment()
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem()))
        env.router.challenge = nil
        env.advance(by: 13 * 3600)
        await env.engine.refresh()
        #expect(env.router.challenge == nil)
        #expect(env.store.session == nil)
        #expect(env.system.ids(of: .reRing).isEmpty)
    }

    @Test
    func theEmergencyStopEndsEverythingAndIsNoWakeUp() async throws {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.refresh()
        env.advance(by: 3600)
        env.system.alerting = [alarm.id]
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        await env.engine.stopInEmergency(episode: try #require(env.store.session).id, record: record(env))
        #expect(env.store.session == nil)
        #expect(env.system.alerting.isEmpty)
        #expect(env.system.ids(of: .reRing).isEmpty)
        #expect(env.store.wakeChecks.isEmpty)
        #expect(env.engine.records.map(\.outcome) == [.emergency])
        #expect(env.engine.records.wakeUps.isEmpty)
        #expect(env.system.scheduled[alarm.id] != nil, "Tomorrow's alarm stays")
    }

    @Test
    func theRecordTellsWhenItRangAndHowOften() async throws {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7, weekdays: weekdays, wakeCheckMinutes: nil)
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        env.advance(by: 130)
        await env.engine.handleDismissal(WakeContext(alarm: alarm, kind: .reRing))
        env.advance(by: 50)
        try await finish(env)
        let saved = try #require(env.engine.records.first)
        #expect(saved.reRings == 1)
        #expect(saved.secondsToGetUp == 180)
    }

    // MARK: Opening the app while it rings

    @Test
    func openingTheAppDuringAnAlarmShowsTheMissionWithoutSilencingIt() async throws {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.refresh()
        env.system.alerting = [alarm.id]
        await env.engine.refresh()
        #expect(env.router.challenge?.mode == .wake)
        #expect(env.system.alerting == [alarm.id])
        #expect(env.system.ids(of: .reRing).count == 3)

        try await finish(env)
        #expect(env.system.stopped == [alarm.id])
        #expect(env.system.scheduled[alarm.id] != nil, "A repeating alarm must still ring tomorrow")
    }

    @Test
    func twoAlarmsRingingTogetherAreAdoptedOnce() async {
        let alarms = [AlarmItem(hour: 7, weekdays: weekdays), AlarmItem(hour: 7, weekdays: weekdays)]
        let env = TestEnvironment(alarms: alarms)
        await env.engine.refresh()
        env.system.alerting = Set(alarms.map(\.id))
        for _ in 0..<5 {
            await env.engine.refresh()
            env.advance(by: 20)
        }
        #expect(env.system.ids(of: .reRing).count == 3)
        #expect(env.store.session?.reRingCount == 1)
    }

    @Test
    func aWakeUpReplacesAPracticeRun() async {
        let env = TestEnvironment()
        env.router.practice(.practice(.math, .easy))
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem()))
        #expect(env.router.challenge?.mode == .wake)
        env.router.rehearse(AlarmItem())
        #expect(env.router.challenge?.mode == .wake)
    }
}

// MARK: - Wake-up check

@MainActor
struct WakeCheckTests {
    private func solved(notifications: NotificationPermission, minutes: Int? = 5) async throws -> (TestEnvironment, AlarmItem) {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays, wakeCheckMinutes: minutes)
        let env = TestEnvironment(alarms: [alarm])
        env.reminders.current = notifications
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        try await finish(env)
        return (env, alarm)
    }

    @Test
    func asksFirstAndRingsTwoMinutesLater() async throws {
        let (env, alarm) = try await solved(notifications: .authorized)
        #expect(env.reminders.wakeChecks[alarm.id] == env.now.addingTimeInterval(300))
        #expect(env.system.triggers(of: .stayAwake).contains(.fixed(env.now.addingTimeInterval(420))))
        #expect(env.engine.wakeChecks.count == 1)
    }

    @Test
    func withoutNotificationsTheAlarmIsTheCheck() async throws {
        let (env, alarm) = try await solved(notifications: .denied)
        #expect(env.reminders.wakeChecks[alarm.id] == nil)
        #expect(env.system.triggers(of: .stayAwake).contains(.fixed(env.now.addingTimeInterval(300))))
    }

    @Test
    func confirmingCancelsTheAlarmAndIsRemembered() async throws {
        let (env, alarm) = try await solved(notifications: .authorized)
        #expect(await env.engine.confirmAwake(alarmID: alarm.id) == false, "Too early to mean anything")
        #expect(!env.system.ids(of: .stayAwake).isEmpty)
        env.advance(by: 310)
        #expect(await env.engine.confirmAwake(alarmID: alarm.id))
        #expect(env.system.ids(of: .stayAwake).isEmpty)
        #expect(env.reminders.wakeChecks.isEmpty)
        #expect(env.engine.records.first?.wakeCheck == .confirmed)
        #expect(await env.engine.confirmAwake(alarmID: alarm.id) == false)
        #expect(env.engine.records.count == 1)
    }

    @Test
    func anUnansweredCheckAsksOneQuestionAndCountsOnce() async throws {
        let (env, alarm) = try await solved(notifications: .authorized)
        let check = try #require(env.store.wakeChecks[alarm.id])
        env.advance(by: 430)
        await env.engine.handleDismissal(check.context)
        #expect(env.router.challenge?.config.isWakeCheck == true)
        #expect(env.router.challenge?.config.problemCount == 1)
        #expect(env.system.ids(of: .stayAwake).isEmpty, "The backup of the check is withdrawn")
        try await finish(env)
        #expect(env.engine.records.count == 1)
        #expect(env.engine.records.first?.wakeCheck == .alarmNeeded)
        #expect(env.system.ids(of: .stayAwake).isEmpty, "A check doesn't lead to another check")
    }

    @Test
    func aFollowUpAlarmSilencedUnnoticedStillLeadsToItsQuestion() async throws {
        let (env, _) = try await solved(notifications: .authorized)
        env.advance(by: 600)
        for id in env.system.ids(of: .stayAwake) { env.system.ringAndSwipeAway(id) }
        await env.engine.refresh()
        #expect(env.router.challenge?.config.isWakeCheck == true)
    }

    @Test
    func aFailedCheckIsReportedAndLeavesNothingBehind() async throws {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        env.system.schedulingFailures = 50
        try await finish(env)
        #expect(env.engine.issue == .scheduling)
        #expect(env.engine.wakeChecks.isEmpty)
        #expect(env.engine.records.count == 1)
    }

    @Test
    func deletingOrDisablingTheAlarmCancelsItsCheck() async throws {
        let (deleted, first) = try await solved(notifications: .authorized)
        await deleted.engine.delete(id: first.id)
        #expect(deleted.system.scheduled.isEmpty)
        #expect(deleted.reminders.wakeChecks.isEmpty)
        let (disabled, second) = try await solved(notifications: .authorized)
        await disabled.engine.setEnabled(false, id: second.id)
        #expect(disabled.system.scheduled.isEmpty)
        #expect(disabled.engine.wakeChecks.isEmpty)
    }

    @Test
    func switchedOffMeansNoCheck() async throws {
        let (env, _) = try await solved(notifications: .authorized, minutes: nil)
        #expect(env.engine.wakeChecks.isEmpty)
        #expect(env.system.ids(of: .stayAwake).isEmpty)
    }
}

// MARK: - Reminders and preferences

@MainActor
struct ReminderEngineTests {
    @Test
    func remindersFollowTheAlarmsAndTheSwitch() async {
        let env = TestEnvironment()
        env.reminders.current = .authorized
        await env.engine.save(AlarmItem(hour: 7, weekdays: weekdays))
        #expect(env.reminders.scheduled.count == 5)
        env.preferences.bedtimeReminders = false
        await env.engine.refreshReminders()
        #expect(env.reminders.scheduled.isEmpty)
    }

    @Test
    func savingAnAlarmDoesNotAskForNotifications() async {
        let env = TestEnvironment()
        await env.engine.save(AlarmItem())
        #expect(env.reminders.prompts == 0)
    }
}

struct ReminderPlannerTests {
    private let calendar = TestEnvironment.calendar
    private let now = Date(timeIntervalSince1970: 1_796_191_200)

    @Test
    func aReminderAfterMidnightBelongsToThePreviousEvening() {
        // Monday 07:00 with 8 hours: wind down on Sunday at 22:30.
        let reminders = ReminderPlanner.reminders(
            for: [AlarmItem(hour: 7, weekdays: [2])], sleepGoalHours: 8, now: now, calendar: calendar
        )
        #expect(reminders.map(\.fireComponents) == [DateComponents(hour: 22, minute: 30, weekday: 1)])
        #expect(reminders.first?.bedtimeHour == 23)
    }

    @Test
    func alarmsAtTheSameTimeShareAReminder() {
        let alarms = [AlarmItem(hour: 7, weekdays: [2]), AlarmItem(hour: 7, weekdays: [2])]
        #expect(ReminderPlanner.reminders(for: alarms, sleepGoalHours: 8, now: now, calendar: calendar).count == 1)
    }

    @Test
    func neverPlansMoreThanTheSystemKeeps() {
        let alarms = (0..<20).map { AlarmItem(hour: 7, minute: $0, weekdays: Array(1...7)) }
        let count = ReminderPlanner.reminders(for: alarms, sleepGoalHours: 8, now: now, calendar: calendar).count
        #expect(count == ReminderPlanner.pendingLimit)
    }

    @Test
    func disabledAlarmsAndPastRemindersAreSkipped() {
        // It is 06:00: tonight's reminder for a one-shot at 07:00 today has already passed.
        let alarms = [AlarmItem(hour: 7, weekdays: [2], isEnabled: false), AlarmItem(hour: 7)]
        #expect(ReminderPlanner.reminders(for: alarms, sleepGoalHours: 8, now: now, calendar: calendar).isEmpty)
    }
}

@MainActor
struct PreferencesTests {
    @Test
    func changesSurviveARelaunch() {
        let defaults = TestEnvironment.makeDefaults()
        let first = Preferences(defaults: defaults)
        #expect(first.sleepGoalHours == 8)
        #expect(first.bedtimeReminders)
        #expect(first.practiceDifficulty == .medium)
        first.sleepGoalHours = 6.5
        first.bedtimeReminders = false
        first.appearance = .dark
        first.hasOnboarded = true
        first.practiceDifficulty = .easy
        first.practiceMission = .memory
        let second = Preferences(defaults: defaults)
        #expect(second.sleepGoalHours == 6.5)
        #expect(!second.bedtimeReminders)
        #expect(second.appearance == .dark)
        #expect(second.hasOnboarded)
        #expect(second.practiceDifficulty == .easy)
        #expect(second.practiceMission == .memory)
    }
}
