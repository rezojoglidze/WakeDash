import Foundation
import Observation
import OSLog

/// A failure the user needs to know about.
public enum EngineIssue: Equatable, Sendable {
    case scheduling
    case tooManyAlarms
    case saving
    case loading
}

/// The single source of alarm state: the stored alarms, what the system has scheduled for them,
/// and the unfinished wake-up, if any.
///
/// Every operation that touches the system runs one at a time, in the order requested. App Intents,
/// the mission screen and the alarm list all change the same alarms, and interleaving them at an `await`
/// would leave re-rings behind that nothing could cancel.
@MainActor
@Observable
public final class WakeEngine {
    public private(set) var alarms: [AlarmItem] = []
    /// Newest first.
    public private(set) var records: [WakeRecord] = []
    public private(set) var permission: AlarmPermission
    public private(set) var notificationPermission: NotificationPermission = .notDetermined
    /// Enabled alarms the system refused or lost: they will not ring.
    public private(set) var unscheduled: Set<UUID> = []
    /// Wake-up checks still to come or waiting for an answer, earliest first.
    public private(set) var wakeChecks: [WakeCheck] = []
    public var issue: EngineIssue?

    @ObservationIgnored private let system: any AlarmSystem
    @ObservationIgnored private let repository: any AlarmRepository
    @ObservationIgnored private let history: any WakeHistoryRepository
    @ObservationIgnored private let store: any WakeStateStoring
    @ObservationIgnored private let reminders: any ReminderScheduling
    @ObservationIgnored private let glances: any GlancePublishing
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let router: AppRouter
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: () -> Calendar
    @ObservationIgnored private let logger = Logger.wakedash("WakeEngine")
    @ObservationIgnored private var tail: Task<Void, Never>?
    /// Ringing alarms already turned into an episode. Two alarms ringing at once would otherwise take
    /// turns being "new" every time the system reported a change.
    @ObservationIgnored private var adopted: Set<UUID> = []
    /// Whether `alarms` is really everything the user has. If not, alarms that seem unknown are left alone.
    @ObservationIgnored private var knowsAllAlarms = false
    @ObservationIgnored private let storageIsTemporary: Bool
    @ObservationIgnored private var lastExtension = Date.distantPast
    /// When to try again to schedule backups the system refused.
    @ObservationIgnored private var backupRetries: [UUID: Date] = [:]
    @ObservationIgnored private var plannedBackups: [UUID: [BackupRing]] = [:]

    /// Re-rings kept scheduled ahead during an episode, so it goes on even if iOS doesn't report a dismissal.
    static let reRingsAhead = 3
    /// How long after an unanswered alarm opening the app still leads to its mission.
    static let missedRingWindow: TimeInterval = 30 * 60
    /// Every attempt makes the system report a change, which leads to a refresh. Without a pause, a lasting
    /// refusal would keep the app busy for as long as it is open.
    static let backupRetryInterval: TimeInterval = 10 * 60
    /// How often working on a mission pushes the next ring back.
    static let activityInterval: TimeInterval = 30

    public init(
        system: any AlarmSystem,
        repository: any AlarmRepository,
        history: any WakeHistoryRepository,
        store: any WakeStateStoring,
        reminders: any ReminderScheduling,
        glances: any GlancePublishing,
        preferences: Preferences,
        router: AppRouter,
        storageIsTemporary: Bool = false,
        now: @escaping () -> Date = { .now },
        calendar: @escaping () -> Calendar = { .autoupdatingCurrent }
    ) {
        self.system = system
        self.repository = repository
        self.history = history
        self.store = store
        self.reminders = reminders
        self.glances = glances
        self.preferences = preferences
        self.router = router
        self.storageIsTemporary = storageIsTemporary
        self.now = now
        self.calendar = calendar
        permission = system.permission
        reload()
        publishWakeChecks()
    }

    private func serialized(_ operation: @escaping @MainActor () async -> Void) async {
        let previous = tail
        let task = Task {
            await previous?.value
            await operation()
        }
        tail = task
        await task.value
    }

    private func reload() {
        do {
            alarms = try repository.alarms()
            records = try history.records()
            knowsAllAlarms = !storageIsTemporary
        } catch {
            logger.error("Could not load data: \(error.localizedDescription)")
            knowsAllAlarms = false
            issue = .loading
        }
    }

    public func alarm(id: UUID) -> AlarmItem? {
        alarms.first { $0.id == id }
    }

    // MARK: - Authorization

    @discardableResult
    public func requestAuthorization() async -> AlarmPermission {
        await askForAlarms()
        if permission == .authorized { await refresh() }
        return permission
    }

    private func askForAlarms() async {
        do {
            permission = try await system.requestAuthorization()
        } catch {
            logger.error("Authorization failed: \(error.localizedDescription)")
            permission = system.permission
        }
    }

    public func requestNotificationAuthorization() async {
        notificationPermission = await reminders.requestAuthorization()
        await refreshReminders()
    }

    // MARK: - User alarms

    public func save(_ alarm: AlarmItem) async {
        guard persist(alarm) else { return }
        // The prompt is shown outside the queue so an alarm firing meanwhile isn't held up behind it.
        if system.permission == .notDetermined { await askForAlarms() }
        permission = system.permission
        await apply(alarm.id)
    }

    public func setEnabled(_ enabled: Bool, id: UUID) async {
        guard var alarm = alarm(id: id), alarm.isEnabled != enabled else { return }
        alarm.isEnabled = enabled
        // Switching it on again means it should ring, whatever was skipped before.
        alarm.pausedUntil = nil
        if enabled {
            await save(alarm)
        } else {
            guard persist(alarm) else { return }
            await serialized { [self] in cancelWakeCheck(for: id) }
            await apply(id)
        }
    }

    /// Leaves out the next ring of a repeating alarm. The one after that rings again by itself.
    public func skipNext(id: UUID) async {
        guard let alarm = alarm(id: id), alarm.isEnabled, alarm.isRepeating,
              let next = alarm.nextFireDate(after: now(), calendar: calendar())
        else { return }
        await pause(id: id, until: next.addingTimeInterval(60))
    }

    /// Leaves out every ring of a repeating alarm before `date`, or none with `nil`.
    public func pause(id: UUID, until date: Date?) async {
        guard var alarm = alarm(id: id), alarm.isRepeating, alarm.pausedUntil != date else { return }
        alarm.pausedUntil = date
        await save(alarm)
    }

    public func delete(id: UUID) async {
        do {
            try repository.delete(id: id)
        } catch {
            logger.error("Could not delete alarm: \(error.localizedDescription)")
            issue = .saving
            return
        }
        reload()
        await serialized { [self] in
            withdraw(id)
            cancelWakeCheck(for: id)
            store.ledger[id] = nil
        }
        await refreshReminders()
    }

    private func persist(_ alarm: AlarmItem) -> Bool {
        do {
            try repository.save(alarm)
        } catch {
            logger.error("Could not save alarm: \(error.localizedDescription)")
            issue = .saving
            return false
        }
        // Recorded before any suspension, so a refresh that runs first knows this alarm is still due.
        updateLedger(alarm.id) {
            $0.answeredAt = now()
            $0.dueDate = alarm.isEnabled && !alarm.isRepeating
                ? alarm.nextFireDate(after: now(), calendar: calendar())
                : nil
        }
        reload()
        return true
    }

    private func updateLedger(_ id: UUID, _ change: (inout AlarmLedger) -> Void) {
        var entry = store.ledger[id] ?? AlarmLedger()
        change(&entry)
        store.ledger[id] = entry
    }

    /// Makes the system match the stored alarm.
    private func apply(_ id: UUID) async {
        await serialized { [self] in
            guard let alarm = alarm(id: id), alarm.isEnabled else { return withdraw(id) }
            // Without permission the alarm list already explains what to do.
            if let failure = await schedule(alarm), permission == .authorized { issue = failure }
            await updateBackups()
        }
        await refreshReminders()
    }

    /// Takes an alarm and its backups away from the system.
    private func withdraw(_ id: UUID) {
        cancelSystemAlarm(id)
        store.ledger[id]?.standInIDs?.forEach(cancelSystemAlarm)
        store.ledger[id]?.backupIDs.forEach(cancelSystemAlarm)
        if store.ledger[id] != nil {
            updateLedger(id) {
                $0.fingerprint = nil
                $0.standInIDs = nil
                $0.backupIDs = []
                $0.backupFingerprint = nil
            }
        }
        unscheduled.remove(id)
    }

    private func fingerprint(of alarm: AlarmItem) -> String {
        let plan = PausePlanner.plan(for: alarm, now: now(), calendar: calendar())
        // Nothing is added without a pause: a new format would reschedule every alarm after an update.
        let pause = plan.map { " \($0.weekdays) \($0.dates.map(\.timeIntervalSinceReferenceDate))" } ?? ""
        return "\(alarm.hour):\(alarm.minute) \(alarm.weekdays.sorted()) \(WakeContext(alarm: alarm).json)\(pause)\(languageMark)"
    }

    /// iOS keeps the texts of an alert as they were when it was scheduled, so another language is a change like any
    /// other. Nothing is added for English, for the same reason as above.
    private var languageMark: String {
        let code = preferences.language.code
        return code == AppLanguage.english.rawValue ? "" : " \(code)"
    }

    /// What the system has to ring for an alarm. The first trigger is its own, the others stand in for the
    /// weekdays a pause touches.
    private func triggers(for alarm: AlarmItem) -> (own: AlarmTrigger, standIns: [AlarmTrigger]) {
        func weekly(_ weekdays: [Int]) -> AlarmTrigger { .time(hour: alarm.hour, minute: alarm.minute, weekdays: weekdays) }
        guard let plan = PausePlanner.plan(for: alarm, now: now(), calendar: calendar()), let first = plan.dates.first
        else { return (weekly(alarm.weekdays), []) }
        guard plan.weekdays.isEmpty else { return (weekly(plan.weekdays), plan.dates.map(AlarmTrigger.fixed)) }
        return (.fixed(first), plan.dates.dropFirst().map(AlarmTrigger.fixed))
    }

    /// Replaces the system's version of an alarm. Returns what went wrong, if anything.
    private func schedule(_ alarm: AlarmItem) async -> EngineIssue? {
        cancelSystemAlarm(alarm.id)
        let (own, standIns) = triggers(for: alarm)
        let oldStandIns = store.ledger[alarm.id]?.standInIDs ?? []
        let ids = standIns.map { _ in UUID() }
        updateLedger(alarm.id) {
            $0.fingerprint = nil
            // Saved first: if the process dies mid-call, everything can still be found and cancelled.
            $0.standInIDs = oldStandIns.isEmpty && ids.isEmpty ? nil : oldStandIns + ids
        }
        do {
            try await system.schedule(id: alarm.id, context: WakeContext(alarm: alarm), trigger: own)
            for (id, trigger) in zip(ids, standIns) {
                try await system.schedule(id: id, context: WakeContext(alarm: alarm), trigger: trigger)
            }
            oldStandIns.forEach(cancelSystemAlarm)
            updateLedger(alarm.id) {
                $0.standInIDs = ids.isEmpty ? nil : ids
                $0.fingerprint = fingerprint(of: alarm)
                // It wasn't there for earlier rings, so none of them can have been ignored.
                $0.answeredAt = $0.answeredAt ?? now()
            }
            unscheduled.remove(alarm.id)
            return nil
        } catch {
            logger.error("Could not schedule alarm: \(error.localizedDescription)")
            unscheduled.insert(alarm.id)
            return error is AlarmLimitReached ? .tooManyAlarms : .scheduling
        }
    }

    // MARK: - Backups

    /// Brings the rings scheduled in advance up to date for every alarm. The alarms themselves come first:
    /// a backup that can't be scheduled is only a smaller safety net.
    private func updateBackups() async {
        guard permission == .authorized else { return }
        let active = alarms.filter { $0.isEnabled && !unscheduled.contains($0.id) }
        let depth = BackupPlanner.depth(enabledAlarms: active.count)
        for alarm in active {
            let entry = store.ledger[alarm.id] ?? AlarmLedger()
            let rings = BackupPlanner.rings(
                for: alarm, depth: depth, answeredAt: entry.answeredAt, now: now(), calendar: calendar()
            )
            let context = WakeContext(alarm: alarm, kind: .backup)
            let fingerprint = rings.map { "\($0.trigger)" }.joined(separator: "|") + context.json + languageMark
            guard fingerprint != entry.backupFingerprint else { continue }
            let isRetry = entry.backupFingerprint == nil && rings == plannedBackups[alarm.id]
            if isRetry, let retry = backupRetries[alarm.id], now() < retry { continue }
            plannedBackups[alarm.id] = rings

            let ids = rings.map { _ in UUID() }
            // Saved first: if the process dies mid-call, everything can still be found and cancelled.
            updateLedger(alarm.id) {
                $0.backupIDs = entry.backupIDs + ids
                $0.backupFingerprint = nil
            }
            entry.backupIDs.forEach(cancelSystemAlarm)
            var isComplete = true
            for (id, ring) in zip(ids, rings) {
                do {
                    try await system.schedule(id: id, context: context, trigger: ring.trigger)
                } catch {
                    logger.error("Could not schedule backup \(ring.index): \(error.localizedDescription)")
                    isComplete = false
                    break
                }
            }
            updateLedger(alarm.id) {
                $0.backupIDs = ids
                $0.backupFingerprint = isComplete ? fingerprint : nil
            }
            backupRetries[alarm.id] = isComplete ? nil : now().addingTimeInterval(Self.backupRetryInterval)
        }
    }

    // MARK: - Reconciliation

    /// Called on launch, whenever the app becomes active, and when the system reports a change.
    public func refresh() async {
        permission = system.permission
        await serialized { [self] in await reconcile() }
        notificationPermission = await reminders.permission()
        await refreshReminders()
    }

    /// Follows system changes while the app is running.
    public func observeSystem() async {
        for await _ in system.updates() {
            await refresh()
        }
    }

    private func reconcile() async {
        reload()
        endPauses()
        noticeTimeZoneChange()
        discardExpiredSession()
        // Also when the app was killed before it could take it away.
        if store.session == nil { await glances.endDrift() }
        permission = system.permission
        guard permission == .authorized else {
            unscheduled = Set(alarms.filter(\.isEnabled).map(\.id))
            // Nothing can ring now, so nothing can be missed.
            for id in unscheduled where store.ledger[id] != nil { updateLedger(id) { $0.answeredAt = now() } }
            presentPendingChallenge()
            return
        }
        let scheduled: [SystemAlarm]
        do {
            scheduled = try system.alarms()
        } catch {
            // Unknown is not the same as empty: treating it as empty would switch alarms off.
            logger.error("Could not list alarms: \(error.localizedDescription)")
            presentPendingChallenge()
            return
        }
        let byID = Dictionary(scheduled.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        // Before anything is rescheduled or switched off, because both hide that an alarm was due.
        await adoptRingingAlarms(scheduled.filter(\.isAlerting))
        let systemIDs = Set(scheduled.map(\.id))
        await adoptMissedRings(systemIDs)

        for alarm in alarms {
            let found = byID[alarm.id]
            // Never touch an alarm that is ringing right now.
            let rings = [alarm.id] + (store.ledger[alarm.id]?.standInIDs ?? [])
            if rings.contains(where: { byID[$0]?.isAlerting == true }) {
                unscheduled.remove(alarm.id)
                continue
            }
            if !alarm.isEnabled {
                if found != nil || store.ledger[alarm.id]?.backupIDs.isEmpty == false { withdraw(alarm.id) }
                unscheduled.remove(alarm.id)
            } else if found != nil {
                if store.ledger[alarm.id]?.fingerprint == fingerprint(of: alarm) {
                    unscheduled.remove(alarm.id)
                    refreshDueDate(alarm)
                } else {
                    // Killed between saving and scheduling, or scheduled by an earlier version.
                    _ = await schedule(alarm)
                    refreshDueDate(alarm)
                }
            } else if alarm.isRepeating {
                _ = await schedule(alarm)
            } else if let due = store.ledger[alarm.id]?.dueDate, due > now() {
                _ = await schedule(alarm)
            } else {
                // A one-shot alarm disappears from the system once it has rung.
                disable(alarm)
            }
        }

        let gone = store.wakeChecks.filter { systemIDs.isDisjoint(with: $0.value.alarmIDs) }
        for alarmID in gone.keys { cancelWakeCheck(for: alarmID) }
        await updateBackups()
        cancelUnknownAlarms(in: scheduled)
        presentPendingChallenge()
    }

    /// One-shot alarms follow the wall clock, so their due date moves with the time zone.
    private func refreshDueDate(_ alarm: AlarmItem) {
        guard !alarm.isRepeating else { return }
        let due = alarm.nextFireDate(after: now(), calendar: calendar())
        if store.ledger[alarm.id]?.dueDate != due { updateLedger(alarm.id) { $0.dueDate = due } }
    }

    /// A pause that is over is forgotten, which brings the weekly alarm back.
    private func endPauses() {
        let over = alarms.filter { alarm in alarm.pausedUntil.map { $0 <= now() } ?? false }
        guard !over.isEmpty else { return }
        for var alarm in over {
            // The rings it left out were skipped, not ignored. Later ones still count.
            updateLedger(alarm.id) { $0.answeredAt = [$0.answeredAt, alarm.pausedUntil].compactMap(\.self).max() }
            alarm.pausedUntil = nil
            do {
                try repository.save(alarm)
            } catch {
                logger.error("Could not end a pause: \(error.localizedDescription)")
                issue = .saving
            }
        }
        reload()
    }

    /// After travelling, "the ring before now" may be a time that was skipped, not one that was ignored.
    private func noticeTimeZoneChange() {
        let current = calendar().timeZone.identifier
        defer { if store.timeZoneID != current { store.timeZoneID = current } }
        guard let previous = store.timeZoneID, previous != current else { return }
        for alarm in alarms { updateLedger(alarm.id) { $0.answeredAt = now() } }
    }

    /// Alarms nothing refers to any more, for example because cancelling failed when theirs was deleted.
    /// Ringing for an alarm the user can't see would be impossible to switch off.
    private func cancelUnknownAlarms(in scheduled: [SystemAlarm]) {
        guard knowsAllAlarms else { return }
        var known = Set(alarms.map(\.id))
        known.formUnion(store.ledger.values.flatMap(\.backupIDs))
        known.formUnion(store.ledger.values.flatMap { $0.standInIDs ?? [] })
        known.formUnion(store.wakeChecks.values.flatMap(\.alarmIDs))
        known.formUnion(store.session?.reRingIDs ?? [])
        for alarm in scheduled where !known.contains(alarm.id) && !alarm.isAlerting {
            cancelSystemAlarm(alarm.id)
        }
    }

    private func disable(_ alarm: AlarmItem) {
        var disabled = alarm
        disabled.isEnabled = false
        do {
            try repository.save(disabled)
        } catch {
            logger.error("Could not disable alarm: \(error.localizedDescription)")
            issue = .saving
        }
        updateLedger(alarm.id) { $0.dueDate = nil }
        store.ledger[alarm.id]?.backupIDs.forEach(cancelSystemAlarm)
        updateLedger(alarm.id) {
            $0.backupIDs = []
            $0.backupFingerprint = nil
        }
        unscheduled.remove(alarm.id)
        reload()
    }

    /// An alarm can be ringing without any intent having run, for example when the app is opened from the
    /// Home Screen. Start the episode here, without silencing the system alert.
    private func adoptRingingAlarms(_ ringing: [SystemAlarm]) async {
        let ids = Set(ringing.map(\.id))
        adopted.formIntersection(ids)
        for alarm in ringing where !adopted.contains(alarm.id) {
            guard let context = context(forRinging: alarm.id) else { continue }
            adopted.insert(alarm.id)
            if let session = store.session,
               session.context.alarmID == context.alarmID,
               !session.reRingIDs.isEmpty {
                continue
            }
            await registerDismissal(context, keeping: ids)
        }
    }

    private func context(forRinging id: UUID) -> WakeContext? {
        if let session = store.session, session.reRingIDs.contains(id) { return nil }
        if let check = store.wakeChecks.values.first(where: { $0.alarmIDs.contains(id) }) { return check.context }
        if let alarm = alarm(id: id) { return WakeContext(alarm: alarm) }
        if let owner = store.ledger.first(where: { $0.value.standInIDs?.contains(id) == true })?.key {
            return alarm(id: owner).map { WakeContext(alarm: $0) }
        }
        guard let owner = store.ledger.first(where: { $0.value.backupIDs.contains(id) })?.key else { return nil }
        return alarm(id: owner).map { WakeContext(alarm: $0, kind: .backup) }
    }

    /// An alarm that was silenced without its Stop button leaves no trace except that nobody answered it.
    private func adoptMissedRings(_ systemIDs: Set<UUID>) async {
        guard store.session == nil else { return }
        for check in store.wakeChecks.values where systemIDs.isDisjoint(with: check.alarmIDs) {
            let age = now().timeIntervalSince(check.ringsAt)
            guard age > 0, age < Self.missedRingWindow else { continue }
            await registerDismissal(check.context, keeping: [])
        }
        // What a paused alarm left out wasn't missed. Rings before the pause were answered by setting it.
        for alarm in alarms where alarm.isEnabled && alarm.pausedUntil == nil {
            guard let rang = alarm.previousFireDate(before: now(), calendar: calendar()),
                  now().timeIntervalSince(rang) < Self.missedRingWindow,
                  let entry = store.ledger[alarm.id],
                  entry.fingerprint != nil,
                  let answered = entry.answeredAt, answered < rang
            else { continue }
            await registerDismissal(WakeContext(alarm: alarm), keeping: [], startedAt: rang)
        }
    }

    // MARK: - Dismissal and mission

    /// The user dismissed an alarm. Make sure it comes back unless the mission is finished.
    public func handleDismissal(_ context: WakeContext) async {
        await serialized { [self] in
            reload()
            await registerDismissal(context, keeping: [])
            // A one-shot has had its ring. Recording that here doesn't depend on guessing from dates later.
            if context.kind == .main || context.kind == .backup,
               let alarm = alarm(id: context.alarmID), alarm.isEnabled, !alarm.isRepeating {
                disable(alarm)
            }
            await updateBackups()
            presentPendingChallenge()
        }
    }

    private func registerDismissal(_ context: WakeContext, keeping: Set<UUID>, startedAt: Date? = nil) async {
        let previous = store.session
        if previous == nil, context.kind == .backup, wasJustFinished(context.alarmID) { return }
        if context.kind == .stayAwake { settleWakeCheck(for: context.alarmID, as: .alarmNeeded, keeping: keeping) }

        var (session, outcome) = WakeStateMachine.dismiss(context, session: previous, now: now())
        if previous == nil, let startedAt { session?.startedAt = startedAt }
        if store.ledger[context.alarmID] != nil { updateLedger(context.alarmID) { $0.answeredAt = now() } }

        switch outcome {
        case .stale:
            previous?.reRingIDs.forEach(cancelSystemAlarm)
            store.session = session
        case .duplicate:
            // If the first attempt couldn't schedule the re-ring, this is the second chance.
            guard let session, session.reRingIDs.isEmpty, session.reRingCount <= session.context.maxReRings else { return }
            await scheduleReRings(replacing: [])
        case .exhausted(let cancel):
            cancel.filter { !keeping.contains($0) }.forEach(cancelSystemAlarm)
            store.session = session
            await glances.endDrift()
        case .scheduleReRing(_, let cancel):
            store.session = session
            await scheduleReRings(replacing: cancel.filter { !keeping.contains($0) })
        }
    }

    /// A backup that was already ringing, or about to, when the mission was finished.
    private func wasJustFinished(_ alarmID: UUID) -> Bool {
        guard let finished = store.ledger[alarmID]?.finishedAt else { return false }
        let age = now().timeIntervalSince(finished)
        return age >= 0 && age < Self.missedRingWindow
    }

    /// Schedules the next re-rings before cancelling the old ones, so a failure never leaves none.
    private func scheduleReRings(replacing old: [UUID]) async {
        guard var session = store.session else { return }
        lastExtension = now()
        let ids = (0..<Self.reRingsAhead).map { _ in UUID() }
        // Saved first: if the process dies mid-call, the alarms can still be found and cancelled.
        session.reRingIDs = old + ids
        store.session = session
        let context = session.context.with(kind: .reRing)
        var scheduled: [UUID] = []
        for (index, id) in ids.enumerated() {
            let trigger = AlarmTrigger.fixed(now().addingTimeInterval(context.reRingInterval * Double(index + 1)))
            // Only the first one is essential; it gets a second try.
            for attempt in 1...(index == 0 ? 2 : 1) {
                do {
                    try await system.schedule(id: id, context: context, trigger: trigger)
                    scheduled.append(id)
                    break
                } catch {
                    logger.error("Could not schedule re-ring \(index + 1), attempt \(attempt): \(error.localizedDescription)")
                }
            }
            if scheduled.isEmpty { break }
        }
        if scheduled.isEmpty {
            session.reRingIDs = old
            issue = .scheduling
        } else {
            old.forEach(cancelSystemAlarm)
            session.reRingIDs = scheduled
        }
        store.session = session
        // Last, because everything that rings matters more.
        if scheduled.isEmpty {
            await glances.endDrift()
        } else {
            await glances.show(
                Drift(
                    ringsAt: now().addingTimeInterval(context.reRingInterval), label: context.label,
                    stops: session.reRingCount
                ),
                place: preferences.seaPlace
            )
        }
    }

    /// Remembers how far the mission got and pushes the next ring back: progress buys time.
    public func recordProgress(_ progress: MissionProgress, episode: UUID) async {
        await serialized { [self] in
            guard var session = store.session, session.id == episode else { return }
            let isStep = progress.solved > (session.progress?.solved ?? 0)
            session.progress = progress
            store.session = session
            if isStep { await scheduleReRings(replacing: session.reRingIDs) }
        }
    }

    /// The user is working on the mission. Without this, a slow but honest attempt would be interrupted
    /// by the alarm it is trying to switch off.
    public func noteActivity(episode: UUID) async {
        guard now().timeIntervalSince(lastExtension) >= Self.activityInterval else { return }
        lastExtension = now()
        await serialized { [self] in
            guard let session = store.session, session.id == episode, !session.reRingIDs.isEmpty else { return }
            await scheduleReRings(replacing: session.reRingIDs)
        }
    }

    /// The mission was finished: stop all pestering, record it and schedule the wake-up check.
    ///
    /// Does nothing if the pending session has moved on from what was solved, for example because a
    /// harder alarm was added to it while the last answer was being typed.
    public func completeChallenge(episode: UUID, solved: ChallengeConfig, record: WakeRecord) async {
        await serialized { [self] in
            guard let finished = store.session,
                  finished.id == episode,
                  ChallengeConfig(context: finished.context) == solved
            else { return presentPendingChallenge() }
            await endEpisode(finished)

            // A follow-up alarm belongs to a wake-up that was already counted.
            guard finished.context.kind != .stayAwake else { return }
            var record = record
            record.rangAt = finished.startedAt
            record.reRings = max(finished.reRingCount - 1, 0)
            save(record)
            if let minutes = finished.context.wakeCheckMinutes {
                await scheduleWakeCheck(after: minutes, for: finished.context, record: record.id)
            }
        }
    }

    /// Ends the episode without the mission. Always possible, never counted as a wake-up.
    public func stopInEmergency(episode: UUID, record: WakeRecord) async {
        await serialized { [self] in
            guard let session = store.session, session.id == episode else { return }
            await endEpisode(session)
            guard session.context.kind != .stayAwake else { return }
            var record = record
            record.rangAt = session.startedAt
            record.reRings = max(session.reRingCount - 1, 0)
            record.outcome = .emergency
            save(record)
        }
    }

    private func endEpisode(_ session: WakeSession) async {
        store.session = nil
        // Whatever of ours is still sounding belongs to the wake-up that just ended.
        silenceRingingAlarms()
        session.reRingIDs.forEach(cancelSystemAlarm)
        if store.ledger[session.context.alarmID] != nil {
            updateLedger(session.context.alarmID) {
                $0.answeredAt = now()
                $0.finishedAt = now()
            }
        }
        await updateBackups()
        await glances.endDrift()
    }

    private func save(_ record: WakeRecord) {
        do {
            try history.save(record)
        } catch {
            logger.error("Could not record wake-up: \(error.localizedDescription)")
            issue = .saving
        }
        reload()
    }

    /// Shows the mission if there is an unfinished session.
    public func presentPendingChallenge() {
        discardExpiredSession()
        if let session = store.session { router.presentWake(session) }
    }

    private func discardExpiredSession() {
        guard let session = store.session, session.isExpired(at: now()) else { return }
        session.reRingIDs.forEach(cancelSystemAlarm)
        store.session = nil
    }

    // MARK: - Wake-up check

    /// iOS can't react to a notification nobody answers, so the alarm is scheduled right away and
    /// confirming cancels it. Without notifications the alarm itself is the check.
    private func scheduleWakeCheck(after minutes: Int, for context: WakeContext, record: UUID) async {
        cancelWakeCheck(for: context.alarmID)
        let asksAt = now().addingTimeInterval(TimeInterval(minutes * 60))
        let canAsk = await reminders.permission() == .authorized
        let check = WakeCheck(
            alarmIDs: [UUID(), UUID()],
            context: context.followUp(),
            asksAt: asksAt,
            ringsAt: canAsk ? asksAt.addingTimeInterval(WakeCheck.grace) : asksAt,
            recordID: record
        )
        store.wakeChecks[context.alarmID] = check
        do {
            for (index, id) in check.alarmIDs.enumerated() {
                let date = check.ringsAt.addingTimeInterval(check.context.reRingInterval * Double(index))
                try await system.schedule(id: id, context: check.context, trigger: .fixed(date))
            }
        } catch {
            logger.error("Could not schedule wake-up check: \(error.localizedDescription)")
            check.alarmIDs.forEach(cancelSystemAlarm)
            store.wakeChecks[context.alarmID] = nil
            issue = .scheduling
            return publishWakeChecks()
        }
        publishWakeChecks()
        guard canAsk else { return }
        do {
            try await reminders.scheduleWakeCheck(for: context.alarmID, at: asksAt)
        } catch {
            // The alarm still rings, so the check isn't lost.
            logger.error("Could not schedule wake-up notification: \(error.localizedDescription)")
        }
    }

    /// The user says they are up. Ignored before the check asks, or it would be no check.
    @discardableResult
    public func confirmAwake(alarmID: UUID) async -> Bool {
        var isConfirmed = false
        await serialized { [self] in
            guard let check = store.wakeChecks[alarmID], now() >= check.asksAt else { return }
            settleWakeCheck(for: alarmID, as: .confirmed)
            isConfirmed = true
        }
        return isConfirmed
    }

    private func settleWakeCheck(
        for alarmID: UUID, as result: WakeCheckResult, keeping: Set<UUID> = []
    ) {
        guard let check = store.wakeChecks[alarmID] else { return }
        check.alarmIDs.filter { !keeping.contains($0) }.forEach(cancelSystemAlarm)
        store.wakeChecks[alarmID] = nil
        reminders.cancelWakeCheck(for: alarmID)
        publishWakeChecks()
        if var record = records.first(where: { $0.id == check.recordID }) {
            record.wakeCheck = result
            save(record)
        }
    }

    private func cancelWakeCheck(for alarmID: UUID) {
        guard let check = store.wakeChecks[alarmID] else { return }
        store.wakeChecks[alarmID] = nil
        check.alarmIDs.forEach(cancelSystemAlarm)
        reminders.cancelWakeCheck(for: alarmID)
        publishWakeChecks()
    }

    private func publishWakeChecks() {
        wakeChecks = store.wakeChecks.values.sorted { $0.asksAt < $1.asksAt }
    }

    // MARK: - Reminders and widgets

    /// Brings everything that is prepared ahead in line with the current alarms and preferences: the bedtime
    /// reminders and the widgets.
    public func refreshReminders() async {
        await serialized { [self] in
            glances.publish(WidgetBoard(
                alarms: permission == .authorized
                    ? alarms.filter { $0.isEnabled && !unscheduled.contains($0.id) } : [],
                sleepGoalHours: preferences.sleepGoalHours, place: preferences.seaPlace, language: preferences.language,
                now: now(), calendar: calendar()
            ))
            let list = preferences.bedtimeReminders
                ? ReminderPlanner.reminders(
                    for: alarms,
                    sleepGoalHours: preferences.sleepGoalHours,
                    now: now(),
                    calendar: calendar()
                )
                : []
            do {
                try await reminders.replace(with: list)
            } catch {
                logger.error("Could not schedule bedtime reminders: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - System helpers

    /// Cancelling an alarm the system no longer has is the normal case, so failures are only logged.
    private func cancelSystemAlarm(_ id: UUID) {
        do {
            try system.cancel(id: id)
        } catch {
            logger.debug("Nothing to cancel for \(id): \(error.localizedDescription)")
        }
    }

    /// Stops alerts that are still sounding. Stopping an alarm that isn't would delete a one-shot.
    private func silenceRingingAlarms() {
        do {
            for alarm in try system.alarms() where alarm.isAlerting {
                try system.stop(id: alarm.id)
            }
        } catch {
            logger.error("Could not stop alarm: \(error.localizedDescription)")
        }
    }
}
