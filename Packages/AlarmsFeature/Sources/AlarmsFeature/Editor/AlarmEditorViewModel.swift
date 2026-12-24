import Foundation
import Observation
import QuartzCore
import WakeDashCore

@MainActor
@Observable
final class AlarmEditorViewModel: Identifiable {
    let isNew: Bool
    var draft: AlarmDraft
    var registration: BarcodeRegistration?
    private(set) var playingSound: AlarmSound?

    @ObservationIgnored private let engine: WakeEngine
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let router: AppRouter
    @ObservationIgnored private let sounds: any SoundPreviewing
    @ObservationIgnored private let scanner: any BarcodeScanning

    init(
        alarm: AlarmItem?, isNew: Bool, engine: WakeEngine, preferences: Preferences, router: AppRouter,
        sounds: any SoundPreviewing, scanner: any BarcodeScanning
    ) {
        self.isNew = isNew
        draft = AlarmDraft(alarm: alarm ?? AlarmItem())
        self.engine = engine
        self.preferences = preferences
        self.router = router
        self.sounds = sounds
        self.scanner = scanner
    }

    var bedtime: String {
        let alarm = draft.alarm
        let bedtime = BedtimePlanner.bedtime(
            alarmHour: alarm.hour, alarmMinute: alarm.minute, sleepHours: preferences.sleepGoalHours
        )
        return ClockTime.formatted(hour: bedtime.hour, minute: bedtime.minute)
    }

    var sleepGoal: String { preferences.sleepGoalHours.formatted(.number.locale(.app)) }

    var hour: Int {
        get { minutes / 60 }
        set { minutes = newValue * 60 + minute }
    }

    var minute: Int {
        get { minutes % 60 }
        set { minutes = hour * 60 + newValue }
    }

    /// How long until it rings as it is set up right now: "12 hr, 39 min".
    func remaining(after now: Date) -> String? {
        draft.alarm.nextFireDate(after: now).map { AlarmsViewModel.remaining($0.timeIntervalSince(now)) }
    }

    /// Minutes after midnight.
    var minutes: Int {
        get {
            let parts = ClockTime.components(of: draft.time)
            return parts.hour * 60 + parts.minute
        }
        set {
            let minutes = (newValue % 1440 + 1440) % 1440
            draft.time = ClockTime.date(hour: minutes / 60, minute: minutes % 60)
        }
    }

    // MARK: - Skipping

    /// The morning that "skip once" leaves out, as the alarm is set up right now.
    func nextRing(after now: Date) -> Date? {
        var alarm = draft.alarm
        alarm.pausedUntil = nil
        return alarm.nextFireDate(after: now)
    }

    func isSkippingNext(at now: Date) -> Bool {
        guard let end = draft.pausedUntil, let next = nextRing(after: now) else { return false }
        return end > next && end < next.addingTimeInterval(120)
    }

    func skipNext(_ skips: Bool, now: Date) {
        draft.pausedUntil = skips ? nextRing(after: now)?.addingTimeInterval(60) : nil
    }

    /// Whether the next ring on this weekday is left out.
    func isSkipped(_ weekday: Int, now: Date) -> Bool {
        guard let end = draft.pausedUntil else { return false }
        var alarm = draft.alarm
        alarm.pausedUntil = nil
        alarm.weekdays = [weekday]
        return alarm.nextFireDate(after: now).map { $0 < end } ?? false
    }

    /// The first day that rings again after a longer stretch, or `nil` without one.
    func stretchEnd(at now: Date) -> Date? { isSkippingNext(at: now) ? nil : draft.pausedUntil.flatMap { $0 > now ? $0 : nil } }

    func skip(until day: Date?) { draft.pausedUntil = day.map { Calendar.current.startOfDay(for: $0) } }

    /// What the alarm will really ask, after tough love raises it.
    var difficulty: Difficulty { draft.alarm.effectiveDifficulty }

    // MARK: - Sound

    /// Selects a tone and plays it. Tapping the one that is playing stops it.
    func choose(_ sound: AlarmSound) {
        draft.sound = sound
        if playingSound == sound { return stopSound() }
        sounds.onFinish = { [weak self] in self?.playingSound = nil }
        sounds.play(sound)
        playingSound = sound
    }

    func stopSound() {
        guard playingSound != nil else { return }
        sounds.stop()
        playingSound = nil
    }

    // MARK: - Barcode

    func registerBarcode() {
        registration = BarcodeRegistration(scanner: scanner)
    }

    func finishRegistration() {
        guard let code = registration?.code else { return }
        // The item is another one now, so its old name would be misleading.
        if draft.barcode?.payload != code { draft.barcode = Barcode(payload: code) }
        registration = nil
    }

    // MARK: - Actions

    /// Lets the user live through the alarm as it is set up in the editor.
    func preview() {
        stopSound()
        router.rehearse(draft.alarm)
    }

    func save() async {
        stopSound()
        await engine.save(draft.alarm)
    }

    func delete() async { await engine.delete(id: draft.original.id) }
}

/// Reads one code with the camera, to be found again in the morning.
@MainActor
@Observable
final class BarcodeRegistration: Identifiable {
    enum Status: Equatable {
        case starting
        case scanning
        case found
        case denied
        case unavailable
    }

    private(set) var status = Status.starting
    private(set) var code: String?

    @ObservationIgnored private let scanner: any BarcodeScanning

    init(scanner: any BarcodeScanning) { self.scanner = scanner }

    var preview: CALayer? { status == .scanning ? scanner.previewLayer : nil }
    var hasTorch: Bool { status == .scanning && scanner.hasTorch }
    var isTorchOn = false {
        didSet { scanner.setTorch(isTorchOn) }
    }

    func run() async {
        status = .starting
        code = nil
        var permission = scanner.permission
        if permission == .notDetermined { permission = await scanner.requestPermission() }
        guard permission == .authorized else { return status = .denied }
        defer { scanner.stop() }
        do {
            let codes = try await scanner.start()
            guard !Task.isCancelled else { return }
            status = .scanning
            for await found in codes {
                code = found
                status = .found
                return
            }
        } catch {
            status = .unavailable
        }
    }
}
