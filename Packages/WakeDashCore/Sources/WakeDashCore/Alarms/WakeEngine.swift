import Foundation
import Observation
import OSLog

/// A failure the user needs to know about.
public enum EngineIssue: Equatable, Sendable {
    case scheduling
    case saving
    case loading
}

/// The single source of alarm state: the stored alarms, what the system has scheduled for them,
/// and the unsolved wake-up, if any.
///
/// Every operation that touches the system runs one at a time, in the order requested. App Intents,
/// the challenge screen and the alarm list all change the same alarms, and interleaving them at an `await`
/// used to leave re-rings behind that nothing could cancel.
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
    public var issue: EngineIssue?

    @ObservationIgnored private let system: any AlarmSystem
    @ObservationIgnored private let repository: any AlarmRepository
    @ObservationIgnored private let history: any WakeHistoryRepository
    @ObservationIgnored private let store: any WakeStateStoring
    @ObservationIgnored private let reminders: any ReminderScheduling
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let router: AppRouter
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: () -> Calendar
    @ObservationIgnored private let logger = Logger.wakedash("WakeEngine")
    @ObservationIgnored private var tail: Task<Void, Never>?
    /// Ringing alarms already turned into a challenge. Two alarms ringing at once would otherwise take
    /// turns being "new" every time the system reported a change.
    @ObservationIgnored private var adopted: Set<UUID> = []

    public init(
        system: any AlarmSystem,
        repository: any AlarmRepository,
        history: any WakeHistoryRepository,
        store: any WakeStateStoring,
        reminders: any ReminderScheduling,
        preferences: Preferences,
        router: AppRouter,
        now: @escaping () -> Date = { .now },
        calendar: @escaping () -> Calendar = { .current }
    ) {
        self.system = system
        self.repository = repository
        self.history = history
        self.store = store
        self.reminders = reminders
        self.preferences = preferences
        self.router = router
        self.now = now
        self.calendar = calendar
        permission = system.permission
        reload()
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
        } catch {
            logger.error("Could not load data: \(error.localizedDescription)")
            issue = .loading
        }
    }

    public func alarm(id: UUID) -> AlarmItem? {
        alarms.first { $0.id == id }
    }

    // MARK: - Authorization

    @discardableResult
    public func requestAuthorization() async -> AlarmPermission {
        do {
            permission = try await system.requestAuthorization()
        } catch {
            logger.error("Authorization failed: \(error.localizedDescription)")
            permission = system.permission
        }
        if permission == .authorized { await refresh() }
        return permission
    }

    public func requestNotificationAuthorization() async {
        notificationPermission = await reminders.requestAuthorization()
        await refreshReminders()
    }

    // MARK: - User alarms

    public func save(_ alarm: AlarmItem) async {
        guard persist(alarm) else { return }
        // Prompts are shown outside the queue so an alarm firing meanwhile isn't held up behind them.
        if system.permission == .notDetermined {
            do {
                _ = try await system.requestAuthorization()
            } catch {
                logger.error("Authorization failed: \(error.localizedDescription)")
            }
        }
        permission = system.permission
        await apply(alarm.id)
    }

    public func setEnabled(_ enabled: Bool, id: UUID) async {
        guard var alarm = alarm(id: id), alarm.isEnabled != enabled else { return }
        alarm.isEnabled = enabled
        if enabled {
            await save(alarm)
        } else {
            guard persist(alarm) else { return }
            await serialized { [self] in cancelStayAwakeCheck(for: id) }
            await apply(id)
        }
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
            cancelSystemAlarm(id)
            cancelStayAwakeCheck(for: id)
            store.oneShotFireDates[id] = nil
            unscheduled.remove(id)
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
        store.oneShotFireDates[alarm.id] = alarm.isEnabled && !alarm.isRepeating
            ? alarm.nextFireDate(after: now(), calendar: calendar())
            : nil
        reload()
        return true
    }

    /// Makes the system match the stored alarm.
    private func apply(_ id: UUID) async {
        await serialized { [self] in
            cancelSystemAlarm(id)
            unscheduled.remove(id)
            guard let alarm = alarm(id: id), alarm.isEnabled else { return }
            // Without permission the alarm list already explains what to do.
            if await !schedule(alarm), permission == .authorized { issue = .scheduling }
        }
        await refreshReminders()
    }

    private func schedule(_ alarm: AlarmItem) async -> Bool {
        do {
            try await system.schedule(
                id: alarm.id,
                context: WakeContext(alarm: alarm),
                trigger: .time(hour: alarm.hour, minute: alarm.minute, weekdays: alarm.weekdays)
            )
            unscheduled.remove(alarm.id)
            return true
        } catch {
            logger.error("Could not schedule alarm: \(error.localizedDescription)")
            unscheduled.insert(alarm.id)
            return false
        }
    }

    // MARK: - Reconciliation

    /// Called on launch and whenever the app becomes active.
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
        discardExpiredSession()
        permission = system.permission
        guard permission == .authorized else {
            unscheduled = Set(alarms.filter(\.isEnabled).map(\.id))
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

        for alarm in alarms {
            if !alarm.isEnabled {
                unscheduled.remove(alarm.id)
                if let found = byID[alarm.id], !found.isAlerting { cancelSystemAlarm(alarm.id) }
            } else if byID[alarm.id] != nil {
                unscheduled.remove(alarm.id)
            } else if alarm.isRepeating {
                _ = await schedule(alarm)
            } else if let due = store.oneShotFireDates[alarm.id], due > now() {
                _ = await schedule(alarm)
            } else {
                // A one-shot alarm disappears from the system once it has rung.
                disable(alarm)
            }
        }

        let ids = Set(scheduled.map(\.id))
        await adoptRingingAlarms(scheduled.filter(\.isAlerting))
        store.stayAwakeChecks = store.stayAwakeChecks.filter { ids.contains($0.value.id) }
        presentPendingChallenge()
    }

    private func disable(_ alarm: AlarmItem) {
        var disabled = alarm
        disabled.isEnabled = false
        store.oneShotFireDates[alarm.id] = nil
        unscheduled.remove(alarm.id)
        do {
            try repository.save(disabled)
        } catch {
            logger.error("Could not disable alarm: \(error.localizedDescription)")
            issue = .saving
        }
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
        if let session = store.session, session.reRingIDs.contains(id) {
            return nil
        }
        if let check = store.stayAwakeChecks.values.first(where: { $0.id == id }) {
            return check.context
        }
        return alarm(id: id).map { WakeContext(alarm: $0) }
    }

    // MARK: - Dismissal and challenge

    /// The user dismissed an alarm. Make sure it comes back unless the challenge is solved.
    public func handleDismissal(_ context: WakeContext) async {
        await serialized { [self] in
            reload()
            await registerDismissal(context, keeping: [])
            // A one-shot has had its ring. Recording that here doesn't depend on guessing from dates later.
            if context.kind == .main, let alarm = alarm(id: context.alarmID), alarm.isEnabled, !alarm.isRepeating {
                disable(alarm)
            }
            presentPendingChallenge()
        }
    }

    private func registerDismissal(_ context: WakeContext, keeping: Set<UUID>) async {
        let previous = store.session
        let (session, outcome) = WakeStateMachine.dismiss(context, session: previous, now: now())
        switch outcome {
        case .stale:
            previous?.reRingIDs.forEach(cancelSystemAlarm)
            store.session = session
        case .duplicate:
            // If the first attempt couldn't schedule the re-ring, this is the second chance.
            guard let session, session.reRingIDs.isEmpty, session.reRingCount <= session.context.maxReRings else { return }
            await scheduleReRing(replacing: [])
        case .exhausted(let cancel):
            cancel.filter { !keeping.contains($0) }.forEach(cancelSystemAlarm)
            store.session = session
        case .scheduleReRing(_, let cancel):
            store.session = session
            await scheduleReRing(replacing: cancel.filter { !keeping.contains($0) })
        }
    }

    /// Schedules the next re-ring before cancelling the old ones, so a failure never leaves none.
    private func scheduleReRing(replacing old: [UUID]) async {
        guard var session = store.session else { return }
        let id = UUID()
        // Saved first: if the process dies mid-call, the alarm can still be found and cancelled.
        session.reRingIDs = [id]
        store.session = session
        let context = session.context.with(kind: .reRing)
        for attempt in 1...2 {
            do {
                try await system.schedule(
                    id: id,
                    context: context,
                    trigger: .fixed(now().addingTimeInterval(context.reRingInterval))
                )
                old.forEach(cancelSystemAlarm)
                return
            } catch {
                logger.error("Could not schedule re-ring (attempt \(attempt)): \(error.localizedDescription)")
            }
        }
        session.reRingIDs = old
        store.session = session
        issue = .scheduling
    }

    /// Pushes the pending re-ring back: called after each correct answer so progress buys time.
    public func extendReRing() async {
        await serialized { [self] in
            guard let session = store.session else { return }
            await scheduleReRing(replacing: session.reRingIDs)
        }
    }

    /// The challenge was solved: stop all pestering and optionally schedule the stay-awake check.
    ///
    /// Does nothing if the pending session has moved on from what was solved, for example because a
    /// harder alarm was added to it while the last answer was being typed.
    public func completeChallenge(episode: UUID?, solved: ChallengeConfig) async {
        await serialized { [self] in
            guard let finished = store.session,
                  finished.id == episode,
                  ChallengeConfig(context: finished.context) == solved
            else {
                presentPendingChallenge()
                return
            }
            store.session = nil
            // Whatever of ours is still sounding belongs to the wake-up that was just solved.
            silenceRingingAlarms()
            finished.reRingIDs.forEach(cancelSystemAlarm)

            guard finished.context.kind == .main, finished.context.stayAwakeCheck else { return }
            cancelStayAwakeCheck(for: finished.context.alarmID)
            let check = StayAwakeCheck(id: UUID(), context: finished.context.stayAwakeVariant())
            store.stayAwakeChecks[finished.context.alarmID] = check
            do {
                try await system.schedule(
                    id: check.id,
                    context: check.context,
                    trigger: .fixed(now().addingTimeInterval(WakeContext.stayAwakeDelay))
                )
            } catch {
                logger.error("Could not schedule stay-awake check: \(error.localizedDescription)")
                store.stayAwakeChecks[finished.context.alarmID] = nil
                issue = .scheduling
            }
        }
    }

    public func record(_ record: WakeRecord) {
        do {
            try history.add(record)
        } catch {
            logger.error("Could not record wake-up: \(error.localizedDescription)")
            issue = .saving
        }
        reload()
    }

    /// Shows the wake-up challenge if there is an unsolved session.
    public func presentPendingChallenge() {
        discardExpiredSession()
        if let session = store.session { router.presentWake(session) }
    }

    private func discardExpiredSession() {
        guard let session = store.session, session.isExpired(at: now()) else { return }
        session.reRingIDs.forEach(cancelSystemAlarm)
        store.session = nil
    }

    // MARK: - Reminders

    /// Replaces all bedtime reminders to match the current alarms and preferences.
    public func refreshReminders() async {
        await serialized { [self] in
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

    private func cancelStayAwakeCheck(for alarmID: UUID) {
        guard let check = store.stayAwakeChecks.removeValue(forKey: alarmID) else { return }
        cancelSystemAlarm(check.id)
    }
}
