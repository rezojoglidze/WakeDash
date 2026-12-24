import Foundation
import Testing
import WakeDashCore
import WakeDashTestSupport
@testable import AlarmsFeature

@MainActor
struct AlarmsFeatureTests {
    private let sounds = MockSoundPreview()
    private let scanner = MockBarcodeScanner()

    private func makeModel(_ env: TestEnvironment) -> AlarmsViewModel {
        AlarmsViewModel(
            engine: env.engine, preferences: env.preferences, router: env.router, sounds: sounds, scanner: scanner,
            calendar: { env.calendar }
        )
    }

    @Test
    func draftRoundTripsAnAlarm() {
        let alarm = AlarmItem(
            hour: 6, minute: 45, label: "Run", weekdays: [2, 4], mission: .barcode,
            barcode: Barcode(payload: "1", name: "Tea"), problemCount: 4, difficulty: .hard, sound: .pulse,
            wakeCheckMinutes: 10, toughLove: true
        )
        #expect(AlarmDraft(alarm: alarm).alarm == alarm)
    }

    @Test
    func savingADraftSwitchesTheAlarmOnAndTrimsTheLabel() {
        var draft = AlarmDraft(alarm: AlarmItem(isEnabled: false))
        draft.label = "  Gym \n"
        #expect(draft.alarm.isEnabled)
        #expect(draft.alarm.label == "Gym")
        #expect(draft.alarm.id == draft.original.id)
    }

    @Test
    func theNextAlarmIsNeverOneThatCannotRing() async {
        let early = AlarmItem(hour: 7, weekdays: Array(1...7)), late = AlarmItem(hour: 9, weekdays: Array(1...7))
        let env = TestEnvironment(alarms: [early, late])
        env.system.schedulingFailures = 1
        await env.engine.refresh()
        let model = makeModel(env)
        #expect(model.willNotRing(early))
        #expect(model.nextAlarm(after: env.now)?.alarm.id == late.id)
    }

    @Test
    func neverClaimsAlarmsAreOffWhenTheyAreOnlyBlocked() async {
        let env = TestEnvironment(alarms: [AlarmItem(hour: 7, weekdays: [2])], permission: .denied)
        await env.engine.refresh()
        #expect(makeModel(env).state(at: env.now) == .frozen(.denied))
        #expect(makeModel(TestEnvironment()).state(at: env.now) == .empty)
    }

    @Test
    func aSkippedMorningIsADayOffUntilTheNextAlarm() async {
        let alarm = AlarmItem(hour: 7, weekdays: Array(1...7))
        let env = TestEnvironment(alarms: [alarm])
        await env.engine.refresh()
        let model = makeModel(env)
        guard case .next(let next) = model.state(at: env.now) else {
            Issue.record("Expected the next alarm")
            return
        }
        await model.skipNext(alarm)
        guard case .dayOff(let skipped, let date) = model.state(at: env.now) else {
            Issue.record("Expected a day off")
            return
        }
        #expect(skipped.id == alarm.id)
        #expect(date == next.date)
        await model.resume(alarm)
        #expect(model.state(at: env.now) == .next(next))
    }

    @Test
    func anotherAlarmBeforeTheSkippedOneIsMoreImportant() async {
        let late = AlarmItem(hour: 9, weekdays: Array(1...7)), early = AlarmItem(hour: 7, weekdays: Array(1...7))
        let env = TestEnvironment(alarms: [early, late])
        await env.engine.refresh()
        let model = makeModel(env)
        guard case .next(let first) = model.state(at: env.now) else {
            Issue.record("Expected the next alarm")
            return
        }
        let other = first.alarm.id == early.id ? late : early
        await model.skipNext(other)
        guard case .next(let next) = model.state(at: env.now) else {
            Issue.record("Expected the next alarm")
            return
        }
        #expect(next.alarm.id == first.alarm.id)
        #expect(model.rows(for: model.state(at: env.now)).on.map(\.id) == [other.id])
    }

    @Test
    func switchedOffAlarmsLieBelowTheOthers() async {
        let off = AlarmItem(hour: 5, isEnabled: false), on = AlarmItem(hour: 7, weekdays: Array(1...7))
        let env = TestEnvironment(alarms: [off, on])
        await env.engine.refresh()
        let model = makeModel(env)
        #expect(model.rows(for: model.state(at: env.now)).off.map(\.id) == [off.id])
        await model.setEnabled(false, on)
        #expect(model.state(at: env.now) == .calm)
        #expect(model.rows(for: .calm).off.count == 2)
    }

    @Test
    func anyTimeOfTheDayCanBeSet() throws {
        let model = makeModel(TestEnvironment())
        model.addAlarm()
        let editor = try #require(model.editor)
        editor.minutes = 6 * 60 + 45
        #expect(editor.draft.alarm.hour == 6)
        #expect(editor.draft.alarm.minute == 45)
        editor.minutes = -10
        #expect(editor.minutes == 23 * 60 + 50, "Past midnight is the evening before")
        editor.minutes = 24 * 60 + 5
        #expect(editor.minutes == 5)
        editor.hour = 18
        editor.minute = 40
        #expect(editor.minutes == 18 * 60 + 40, "One wheel must not turn the other")
    }

    @Test
    func theTideStaysOnTheScreen() {
        let tide = Tide(top: 300, bottom: 500)
        for minutes in stride(from: 0, to: 1440, by: 5) { #expect((300...500).contains(tide.rest(at: minutes))) }
        #expect(tide.rest(at: 6 * 60) > tide.rest(at: 9 * 60), "Later alarms float higher")
        #expect(Tide(top: 300, bottom: 200).rest(at: 1200) == 250, "A tiny screen leaves no room to move")
    }

    @Test
    func skippingOnceAndForLongerExcludeEachOther() throws {
        let env = TestEnvironment()
        let model = makeModel(env)
        model.edit(AlarmItem(hour: 7, weekdays: Array(1...7)))
        let editor = try #require(model.editor)
        #expect(!editor.isSkippingNext(at: env.now))
        editor.skipNext(true, now: env.now)
        #expect(editor.isSkippingNext(at: env.now))
        #expect(editor.stretchEnd(at: env.now) == nil)
        editor.skip(until: env.now.addingTimeInterval(9 * 86_400))
        #expect(!editor.isSkippingNext(at: env.now))
        #expect(editor.stretchEnd(at: env.now) != nil)
        #expect((1...7).allSatisfy { editor.isSkipped($0, now: env.now) })
        editor.draft.weekdays = []
        #expect(editor.draft.alarm.pausedUntil == nil, "A one-time alarm has nothing to skip")
    }

    @Test
    func theRemainingTimeRoundsUpToWholeMinutes() {
        #expect(AlarmsViewModel.remaining(30) == "less than a minute")
        #expect(AlarmsViewModel.remaining(7 * 3600 - 20) == "7 hr")
        #expect(AlarmsViewModel.remaining(7 * 3600 + 12 * 60) == "7 hr, 12 min")
    }

    @Test
    func theBedtimeOfferAppearsOnlyWhileItCanHelp() async {
        let env = TestEnvironment(alarms: [AlarmItem(hour: 7, weekdays: [2])])
        await env.engine.refresh()
        let model = makeModel(env)
        #expect(model.offersBedtimeReminders)
        await model.allowBedtimeReminders()
        #expect(!model.offersBedtimeReminders)
        #expect(env.reminders.scheduled.count == 1)
    }

    @Test
    func decliningTheOfferTurnsRemindersOff() async {
        let env = TestEnvironment(alarms: [AlarmItem(hour: 7, weekdays: [2])])
        await env.engine.refresh()
        let model = makeModel(env)
        model.declineBedtimeReminders()
        #expect(!model.offersBedtimeReminders)
        #expect(!env.preferences.bedtimeReminders)
        #expect(env.reminders.prompts == 0)
    }

    @Test
    func thePreviewIsTheAlarmAsEditedNotAsSaved() throws {
        let env = TestEnvironment()
        let model = makeModel(env)
        model.addAlarm()
        let editor = try #require(model.editor)
        editor.draft.mission = .memory
        editor.draft.problemCount = 5
        editor.draft.difficulty = .easy
        editor.draft.toughLove = true
        editor.draft.sound = .harbor
        editor.preview()
        let request: ChallengeRequest = try #require(env.router.challenge)
        #expect(request.config == ChallengeConfig(mission: .memory, problemCount: 5, difficulty: .medium, sound: .harbor))
        guard case .rehearsal(let ring) = request.mode else { throw MockError() }
        #expect(ring.reRingMinutes == 1)
        #expect(env.engine.alarms.isEmpty)
    }

    @Test
    func choosingASoundPlaysItAndTappingAgainStopsIt() throws {
        let model = makeModel(TestEnvironment())
        model.addAlarm()
        let editor = try #require(model.editor)
        editor.choose(.lantern)
        #expect(editor.draft.sound == .lantern)
        #expect(sounds.playing == .lantern)
        editor.choose(.pulse)
        #expect(sounds.playing == .pulse)
        editor.choose(.pulse)
        #expect(sounds.playing == nil)
        #expect(editor.draft.sound == .pulse)
        editor.choose(.beacon)
        sounds.onFinish?()
        #expect(editor.playingSound == nil)
    }

    @Test
    func aBarcodeAlarmCannotBeSavedWithoutACode() async throws {
        let model = makeModel(TestEnvironment())
        model.addAlarm()
        let editor = try #require(model.editor)
        editor.draft.mission = .barcode
        #expect(!editor.draft.isComplete)

        editor.registerBarcode()
        let registration = try #require(editor.registration)
        let run = Task { await registration.run() }
        while registration.status != .scanning { await Task.yield() }
        scanner.see("4006381333931")
        await run.value
        #expect(registration.status == .found)
        #expect(!scanner.isRunning)
        editor.finishRegistration()
        #expect(editor.draft.barcode?.payload == "4006381333931")
        #expect(editor.draft.isComplete)
        #expect(editor.registration == nil)
    }

    @Test
    func anAlarmForAnyCodeNeedsNoRegistration() async throws {
        let env = TestEnvironment()
        let model = makeModel(env)
        model.addAlarm()
        let editor = try #require(model.editor)
        editor.draft.mission = .barcode
        editor.draft.acceptsAnyCode = true
        #expect(editor.draft.isComplete)
        await editor.save()
        let saved = try #require(env.engine.alarms.first)
        #expect(saved.acceptsAnyCode)
        #expect(AlarmDraft(alarm: saved).alarm == saved)
        #expect(env.system.scheduled[saved.id]?.context.mission == .barcode)
        #expect(env.system.scheduled[saved.id]?.context.acceptsAnyCode == true)
    }

    @Test
    func registeringExplainsAMissingCamera() async {
        scanner.permission = .denied
        let denied = BarcodeRegistration(scanner: scanner)
        await denied.run()
        #expect(denied.status == .denied)
        scanner.permission = .authorized
        scanner.fails = true
        let broken = BarcodeRegistration(scanner: scanner)
        await broken.run()
        #expect(broken.status == .unavailable)
    }
}
