import Foundation
import Testing
import WakeDashCore
import WakeDashTestSupport

@MainActor
struct WakeEngineTests {
    private let weekdays = [2, 3, 4, 5, 6]

    private func solve(_ env: TestEnvironment) async throws {
        let session = try #require(env.store.session)
        await env.engine.completeChallenge(episode: session.id, solved: ChallengeConfig(context: session.context))
    }

    // MARK: - Scheduling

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
        env.store.oneShotFireDates[alarm.id] = env.now.addingTimeInterval(3600)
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
    func grantingPermissionLaterSchedulesWaitingAlarms() async {
        let env = TestEnvironment(alarms: [AlarmItem(hour: 7, weekdays: [2])], permission: .notDetermined)
        await env.engine.refresh()
        #expect(env.engine.unscheduled.count == 1)
        await env.engine.requestAuthorization()
        #expect(env.engine.unscheduled.isEmpty)
        #expect(env.system.scheduled.count == 1)
    }

    @Test
    func refreshRestoresARepeatingAlarmTheSystemLost() async {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.refresh()
        #expect(env.system.scheduled[alarm.id] != nil)
    }

    @Test
    func aOneShotThatHasRungIsSwitchedOff() async throws {
        let env = TestEnvironment()
        let alarm = AlarmItem(hour: 7)
        await env.engine.save(alarm)
        env.advance(by: 2 * 3600)
        env.system.scheduled = [:]
        await env.engine.refresh()
        #expect(try #require(env.engine.alarm(id: alarm.id)).isEnabled == false)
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
        #expect((env.system.scheduled[alarm.id] != nil) == isOn)
    }

    @Test
    func aFailedSaveIsReportedAndSchedulesNothing() async {
        let env = TestEnvironment()
        env.repository.fails = true
        await env.engine.save(AlarmItem())
        #expect(env.engine.issue == .saving)
        #expect(env.system.scheduled.isEmpty)
    }

    // MARK: - Keep ringing until solved

    @Test
    func dismissingSchedulesAReRingAndShowsTheChallenge() async {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        #expect(env.system.ids(of: .reRing).count == 1)
        #expect(env.store.session?.reRingIDs == env.system.ids(of: .reRing))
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
        #expect(env.system.ids(of: .reRing).count == 1)
    }

    @Test
    func extendingKeepsTheOldReRingIfTheNewOneFails() async {
        let env = TestEnvironment()
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem()))
        let pending = env.system.ids(of: .reRing)
        env.system.schedulingFailures = 2
        await env.engine.extendReRing()
        #expect(env.system.ids(of: .reRing) == pending)
        #expect(env.store.session?.reRingIDs == pending)
    }

    /// Quick answers used to schedule overlapping re-rings and remember only one of them.
    @Test
    func quickAnswersLeaveNoOrphanedReRing() async throws {
        let env = TestEnvironment()
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem(stayAwakeCheck: false)))
        let session = try #require(env.store.session)
        async let a: Void = env.engine.extendReRing()
        async let b: Void = env.engine.extendReRing()
        async let c: Void = env.engine.completeChallenge(
            episode: session.id, solved: ChallengeConfig(context: session.context)
        )
        _ = await (a, b, c)
        await env.engine.refresh()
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
                    episode: session.id, solved: ChallengeConfig(context: session.context)
                )
            }
            await Task.yield()
        }
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem(stayAwakeCheck: false)))
        await solving?.value
        #expect(env.store.session == nil)
        #expect(env.system.scheduled.isEmpty)
    }

    @Test
    func solvingSchedulesTheStayAwakeCheckOnce() async throws {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays, stayAwakeCheck: true)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        try await solve(env)
        #expect(env.system.ids(of: .reRing).isEmpty)
        #expect(env.system.ids(of: .stayAwake).count == 1)

        let check = try #require(env.store.stayAwakeChecks[alarm.id])
        env.advance(by: 7 * 60)
        await env.engine.handleDismissal(check.context)
        #expect(env.router.challenge?.config.isStayAwakeCheck == true)
        env.system.scheduled[check.id] = nil
        try await solve(env)
        #expect(env.system.ids(of: .stayAwake).isEmpty)
    }

    @Test
    func deletingAnAlarmCancelsItsStayAwakeCheck() async throws {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        try await solve(env)
        await env.engine.delete(id: alarm.id)
        #expect(env.system.scheduled.isEmpty)
        #expect(env.store.stayAwakeChecks.isEmpty)
        #expect(env.engine.alarms.isEmpty)
    }

    /// "Good morning" left on screen used to block every later challenge.
    @Test
    func aNewEpisodeReplacesAFinishedChallengeOnScreen() async throws {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.handleDismissal(WakeContext(alarm: alarm))
        let first = env.router.challenge?.id
        try await solve(env)
        #expect(env.router.challenge?.id == first)
        env.advance(by: 7 * 60)
        await env.engine.handleDismissal(WakeContext(alarm: alarm).stayAwakeVariant())
        #expect(env.router.challenge?.id != first)
    }

    @Test
    func solvingAnOutdatedChallengeDoesNotEndAStricterOne() async throws {
        let env = TestEnvironment()
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem(problemCount: 2, difficulty: .easy)))
        let easy = try #require(env.router.challenge)
        env.advance(by: 60)
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem(problemCount: 4, difficulty: .hard)))
        await env.engine.completeChallenge(episode: easy.episode, solved: easy.config)
        #expect(env.store.session != nil)
        #expect(env.router.challenge?.config.problemCount == 4)
    }

    @Test
    func anOldUnsolvedChallengeExpires() async {
        let env = TestEnvironment()
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem()))
        env.router.challenge = nil
        env.advance(by: 13 * 3600)
        await env.engine.refresh()
        #expect(env.router.challenge == nil)
        #expect(env.store.session == nil)
        #expect(env.system.ids(of: .reRing).isEmpty)
    }

    // MARK: - Opening the app while it rings

    @Test
    func openingTheAppDuringAnAlarmShowsTheChallengeWithoutSilencingIt() async throws {
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.refresh()
        env.system.alerting = [alarm.id]
        await env.engine.refresh()
        #expect(env.router.challenge?.mode == .wake)
        #expect(env.system.alerting == [alarm.id])
        #expect(env.system.ids(of: .reRing).count == 1)

        try await solve(env)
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
        #expect(env.system.ids(of: .reRing).count == 1)
        #expect(env.store.session?.reRingCount == 1)
    }

    @Test
    func wakeChallengeReplacesAPracticeRun() async {
        let env = TestEnvironment()
        env.router.presentPreview(.practice(.easy))
        await env.engine.handleDismissal(WakeContext(alarm: AlarmItem()))
        #expect(env.router.challenge?.mode == .wake)
        env.router.presentPreview(.practice(.easy))
        #expect(env.router.challenge?.mode == .wake)
    }

    // MARK: - Reminders

    @Test
    func remindersFollowTheAlarmsAndTheSwitch() async {
        let env = TestEnvironment()
        env.reminders.current = .authorized
        let alarm = AlarmItem(hour: 7, weekdays: weekdays)
        await env.engine.save(alarm)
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
        first.sleepGoalHours = 6.5
        first.bedtimeReminders = false
        first.appearance = .dark
        first.hasOnboarded = true
        #expect(first.practiceDifficulty == .medium)
        first.practiceDifficulty = .easy
        let second = Preferences(defaults: defaults)
        #expect(second.sleepGoalHours == 6.5)
        #expect(!second.bedtimeReminders)
        #expect(second.appearance == .dark)
        #expect(second.hasOnboarded)
        #expect(second.practiceDifficulty == .easy)
    }
}
