import Foundation

public enum ChallengeLimits {
    public static let minProblems = 2
    public static let maxProblems = 4

    public static func clamp(_ count: Int) -> Int {
        min(max(count, minProblems), maxProblems)
    }
}

/// A user-configured alarm, independent of how it is stored or rung.
public struct AlarmItem: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var hour: Int
    public var minute: Int
    public var label: String
    /// Calendar weekday numbers (1 = Sunday … 7 = Saturday). Empty means "ring once".
    public var weekdays: [Int]
    public var isEnabled: Bool
    public var problemCount: Int
    public var difficulty: Difficulty
    public var sound: AlarmSound
    /// Ask one more quick question a few minutes after waking up.
    public var stayAwakeCheck: Bool
    /// Re-rings every minute and never goes below medium difficulty.
    public var toughLove: Bool

    public init(
        id: UUID = UUID(),
        hour: Int = 7,
        minute: Int = 0,
        label: String = "",
        weekdays: [Int] = [],
        isEnabled: Bool = true,
        problemCount: Int = 3,
        difficulty: Difficulty = .medium,
        sound: AlarmSound = .sunrise,
        stayAwakeCheck: Bool = true,
        toughLove: Bool = false
    ) {
        self.id = id
        self.hour = hour
        self.minute = minute
        self.label = label
        self.weekdays = weekdays
        self.isEnabled = isEnabled
        self.problemCount = ChallengeLimits.clamp(problemCount)
        self.difficulty = difficulty
        self.sound = sound
        self.stayAwakeCheck = stayAwakeCheck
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
}
