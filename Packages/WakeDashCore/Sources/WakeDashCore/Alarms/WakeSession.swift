import Foundation

/// How far an unsolved mission got, so leaving the app or losing it doesn't start over.
public struct MissionProgress: Codable, Equatable, Sendable {
    public var solved: Int
    public var mistakes: Int
    /// The user switched to math because the chosen mission wasn't possible.
    public var usesAlternative: Bool

    public init(solved: Int = 0, mistakes: Int = 0, usesAlternative: Bool = false) {
        self.solved = solved
        self.mistakes = mistakes
        self.usesAlternative = usesAlternative
    }
}

/// An in-progress "you must finish the mission" episode.
public struct WakeSession: Codable, Equatable, Sendable {
    /// Identifies the episode, so the screen can tell a new one from the one it already shows.
    public var id: UUID
    /// The context of the alarm that started the episode (its kind stays the original kind).
    public var context: WakeContext
    public var startedAt: Date
    public var lastDismissAt: Date
    public var reRingCount: Int
    /// IDs of re-ring alarms that are, or may be, scheduled.
    public var reRingIDs: [UUID]
    /// `nil` in sessions saved before it existed.
    public var progress: MissionProgress?

    public init(
        id: UUID = UUID(),
        context: WakeContext,
        startedAt: Date,
        lastDismissAt: Date,
        reRingCount: Int = 0,
        reRingIDs: [UUID] = [],
        progress: MissionProgress? = nil
    ) {
        self.id = id
        self.context = context
        self.startedAt = startedAt
        self.lastDismissAt = lastDismissAt
        self.reRingCount = reRingCount
        self.reRingIDs = reRingIDs
        self.progress = progress
    }

    /// How long after the last ring an unsolved mission is still worth insisting on. Without a limit,
    /// opening the app days later would ring for a morning that is long gone and count it towards the streak.
    public static let lifetime: TimeInterval = 12 * 60 * 60

    public func isExpired(at now: Date) -> Bool {
        now.timeIntervalSince(lastDismissAt) > Self.lifetime
    }
}

/// What to do after the user dismissed an alarm without finishing the mission.
public enum DismissalOutcome: Equatable, Sendable {
    /// Schedule new re-rings starting `after` seconds from now, replacing `cancel`.
    case scheduleReRing(after: TimeInterval, cancel: [UUID])
    /// Same dismissal reported twice (stop + secondary intent). Nothing to do.
    case duplicate
    /// A stale re-ring fired after the mission was already finished. Nothing to do.
    case stale
    /// We hit the re-ring cap. Keep the session so the mission shows next time the app opens.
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
        var cancel = live == nil ? existing?.reRingIDs ?? [] : []

        // A stale re-ring (no session any more) must never start a new episode.
        if live == nil, context.kind == .reRing { return (nil, .stale) }

        var current: WakeSession
        if let live {
            // The clock may be set backwards, so only a small *positive* gap counts as a repeat.
            let gap = now.timeIntervalSince(live.lastDismissAt)
            if live.context.alarmID == context.alarmID, gap >= 0, gap < duplicateWindow { return (live, .duplicate) }

            current = live
            let isNewAlarm = context.kind == .backup && context.alarmID != live.context.alarmID
            if context.kind == .main || context.kind == .stayAwake || isNewAlarm {
                // A new scheduled ring starts the count again. It adds its demands to the unfinished
                // mission instead of replacing them, and stays the same episode on screen.
                current.context = live.context.merged(with: context)
                current.reRingCount = 0
            }
        } else {
            // A backup that starts an episode stands in for the main alarm nobody told us about.
            let kind = context.kind == .backup ? .main : context.kind
            current = WakeSession(context: context.with(kind: kind), startedAt: now, lastDismissAt: now)
        }

        current.lastDismissAt = now
        cancel = Array(Set(cancel + current.reRingIDs))
        current.reRingIDs = []

        if current.reRingCount >= current.context.maxReRings {
            return (current, .exhausted(cancel: cancel))
        }
        current.reRingCount += 1
        return (current, .scheduleReRing(after: current.context.reRingInterval, cancel: cancel))
    }
}
