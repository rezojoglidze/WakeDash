import Foundation

/// A user-configured alarm, independent of how it is stored or rung.
public struct AlarmItem: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var hour: Int
    public var minute: Int
    public var label: String
    /// Calendar weekday numbers (1 = Sunday … 7 = Saturday). Empty means "ring once".
    public var weekdays: [Int]
    public var isEnabled: Bool
    public var mission: Mission
    /// Kept when another mission is chosen, so switching back doesn't mean scanning again.
    public var barcode: Barcode?
    /// Any barcode or QR code finishes a barcode mission, instead of only the registered one.
    public var acceptsAnyCode: Bool
    /// Questions or memory rounds.
    public var problemCount: Int
    public var difficulty: Difficulty
    public var sound: AlarmSound
    /// Minutes after the mission until the wake-up check, or `nil` for none.
    public var wakeCheckMinutes: Int?
    /// Re-rings every minute and never goes below medium difficulty.
    public var toughLove: Bool
    /// A repeating alarm skips every ring before this moment and then goes on by itself.
    public var pausedUntil: Date?

    public init(
        id: UUID = UUID(),
        hour: Int = 7,
        minute: Int = 0,
        label: String = "",
        weekdays: [Int] = [],
        isEnabled: Bool = true,
        mission: Mission = .math,
        barcode: Barcode? = nil,
        acceptsAnyCode: Bool = false,
        problemCount: Int = 3,
        difficulty: Difficulty = .medium,
        sound: AlarmSound = .sunrise,
        wakeCheckMinutes: Int? = ChallengeLimits.defaultWakeCheck,
        toughLove: Bool = false,
        pausedUntil: Date? = nil
    ) {
        self.id = id
        self.hour = hour
        self.minute = minute
        self.label = label
        self.weekdays = weekdays
        self.isEnabled = isEnabled
        self.mission = mission
        self.barcode = barcode
        self.acceptsAnyCode = acceptsAnyCode
        self.problemCount = ChallengeLimits.clamp(problemCount)
        self.difficulty = difficulty
        self.sound = sound
        self.wakeCheckMinutes = wakeCheckMinutes
        self.toughLove = toughLove
        self.pausedUntil = pausedUntil
    }

    public var isRepeating: Bool { !weekdays.isEmpty }

    /// Difficulty after tough-love adjustments.
    public var effectiveDifficulty: Difficulty {
        toughLove ? max(difficulty, .medium) : difficulty
    }

    /// The next time this alarm would ring after `date`, leaving out what is skipped.
    public func nextFireDate(after date: Date, calendar: Calendar = .current) -> Date? {
        var start = date
        // Just before the end, because the search excludes its starting point.
        if isRepeating, let pausedUntil { start = max(date, pausedUntil.addingTimeInterval(-1)) }
        return AlarmSchedule.nextFireDate(
            hour: hour, minute: minute, weekdays: weekdays, after: start, calendar: calendar
        )
    }

    /// The next ring that is left out because the alarm is paused.
    public func skippedFireDate(after date: Date, calendar: Calendar = .current) -> Date? {
        guard isRepeating, let pausedUntil, pausedUntil > date else { return nil }
        let next = AlarmSchedule.nextFireDate(
            hour: hour, minute: minute, weekdays: weekdays, after: date, calendar: calendar
        )
        return next.flatMap { $0 < pausedUntil ? $0 : nil }
    }

    /// The last time this alarm should have rung, up to and including `date`.
    public func previousFireDate(before date: Date, calendar: Calendar = .current) -> Date? {
        AlarmSchedule.previousFireDate(hour: hour, minute: minute, weekdays: weekdays, before: date, calendar: calendar)
    }
}
