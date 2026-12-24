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
            engine: env.engine, preferences: env.preferences, router: env.router, sounds: sounds, scanner: scanner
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
        #expect(!makeModel(env).showsNextAlarm)
        #expect(makeModel(TestEnvironment()).showsNextAlarm)
    }

    @Test
    func countdownRoundsUpToWholeMinutes() {
        #expect(AlarmsViewModel.countdown(30) == "in less than a minute")
        #expect(AlarmsViewModel.countdown(7 * 3600 - 20) == "in 7 hr")
        #expect(AlarmsViewModel.countdown(7 * 3600 + 12 * 60) == "in 7 hr, 12 min")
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
