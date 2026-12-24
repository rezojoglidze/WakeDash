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
        toughLove: Bool = false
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
    }

    public var isRepeating: Bool { !weekdays.isEmpty }

    /// Difficulty after tough-love adjustments.
    public var effectiveDifficulty: Difficulty {
        toughLove ? max(difficulty, .medium) : difficulty
    }

    /// The next time this alarm would ring after `date`.
    public func nextFireDate(after date: Date, calendar: Calendar = .current) -> Date? {
        AlarmSchedule.nextFireDate(hour: hour, minute: minute, weekdays: weekdays, after: date, calendar: calendar)
    }

    /// The last time this alarm should have rung, up to and including `date`.
    public func previousFireDate(before date: Date, calendar: Calendar = .current) -> Date? {
        AlarmSchedule.previousFireDate(hour: hour, minute: minute, weekdays: weekdays, before: date, calendar: calendar)
    }
}
