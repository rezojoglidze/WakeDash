import Foundation

/// An in-progress "you must solve the challenge" episode.
public struct WakeSession: Codable, Equatable, Sendable {
    /// Identifies the episode, so the screen can tell a new one from the one it already shows.
    public var id: UUID
    /// The context of the alarm that started the episode (its kind stays the original kind).
    public var context: WakeContext
    public var startedAt: Date
    public var lastDismissAt: Date
    public var reRingCount: Int
    /// IDs of re-ring alarms that are currently scheduled.
    public var reRingIDs: [UUID]

    public init(
        id: UUID = UUID(),
        context: WakeContext,
        startedAt: Date,
        lastDismissAt: Date,
        reRingCount: Int = 0,
        reRingIDs: [UUID] = []
    ) {
        self.id = id
        self.context = context
        self.startedAt = startedAt
        self.lastDismissAt = lastDismissAt
        self.reRingCount = reRingCount
        self.reRingIDs = reRingIDs
    }

    /// How long after the last ring an unsolved challenge is still worth insisting on. Without a limit,
    /// opening the app days later would ring for a morning that is long gone and count it towards the streak.
    public static let lifetime: TimeInterval = 12 * 60 * 60

    public func isExpired(at now: Date) -> Bool {
        now.timeIntervalSince(lastDismissAt) > Self.lifetime
    }
}

/// What to do after the user dismissed an alarm without solving the challenge.
public enum DismissalOutcome: Equatable, Sendable {
    /// Schedule a new re-ring after `after` seconds, replacing `cancel`.
    case scheduleReRing(after: TimeInterval, cancel: [UUID])
    /// Same dismissal reported twice (stop + secondary intent). Nothing to do.
    case duplicate
    /// A stale re-ring fired after the challenge was already solved. Nothing to do.
    case stale
    /// We hit the re-ring cap. Keep the session so the challenge shows next time the app opens.
    case exhausted(cancel: [UUID])
}

/// The pure "keep ringing until solved" state machine.
public enum WakeStateMachine {
    /// Dismissals closer together than this are treated as one.
    public static let duplicateWindow: TimeInterval = 15

    public static func dismiss(
        _ context: WakeContext,
        session existing: WakeSession?,
        now: Date
    ) -> (session: WakeSession?, outcome: DismissalOutcome) {
        let live = existing.flatMap { $0.isExpired(at: now) ? nil : $0 }
        let expiredIDs = live == nil ? existing?.reRingIDs ?? [] : []

        // A stale re-ring (no session any more) must never start a new episode.
        if live == nil, context.kind == .reRing { return (nil, .stale) }

        var current: WakeSession
        var cancel = expiredIDs

        if let live {
            let sameAlarm = live.context.alarmID == context.alarmID
            // The clock may be set backwards, so only a small *positive* gap counts as a repeat.
            let gap = now.timeIntervalSince(live.lastDismissAt)
            if sameAlarm, gap >= 0, gap < duplicateWindow { return (live, .duplicate) }

            current = live
            if context.kind != .reRing {
                // A new scheduled ring starts the count again. It adds its demands to the unsolved
                // challenge instead of replacing them, and stays the same episode on screen.
                current.context = live.context.merged(with: context)
                current.startedAt = now
                current.reRingCount = 0
            }
        } else {
            current = WakeSession(context: context, startedAt: now, lastDismissAt: now)
        }

        current.lastDismissAt = now
        cancel += current.reRingIDs
        cancel = Array(Set(cancel))

        if current.reRingCount >= current.context.maxReRings {
            current.reRingIDs = []
            return (current, .exhausted(cancel: cancel))
        }

        current.reRingCount += 1
        current.reRingIDs = []
        return (current, .scheduleReRing(after: current.context.reRingInterval, cancel: cancel))
    }
}
