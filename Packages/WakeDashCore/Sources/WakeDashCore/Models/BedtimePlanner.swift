import Foundation

/// Pure maths for "when should I go to bed?".
public enum BedtimePlanner {
    /// How long before bedtime the wind-down reminder fires.
    public static let windDownLead: TimeInterval = 30 * 60

    public struct Result: Equatable, Sendable {
        /// Minutes after midnight.
        public var minutesOfDay: Int
        /// Whether bedtime falls on the previous calendar day relative to the alarm.
        public var isPreviousDay: Bool

        public var hour: Int { minutesOfDay / 60 }
        public var minute: Int { minutesOfDay % 60 }
    }

    /// Bedtime for an alarm at `hour:minute` that leaves `sleepHours` of sleep.
    public static func bedtime(alarmHour: Int, alarmMinute: Int, sleepHours: Double, leadMinutes: Int = 0) -> Result {
        let alarmMinutes = alarmHour * 60 + alarmMinute
        let needed = Int((sleepHours * 60).rounded()) + leadMinutes
        var minutes = alarmMinutes - needed
        var previousDay = false
        while minutes < 0 {
            minutes += 24 * 60
            previousDay = true
        }
        return Result(minutesOfDay: minutes, isPreviousDay: previousDay)
    }

    /// Calendar weekday (1…7) of the day before `weekday`.
    public static func previousWeekday(_ weekday: Int) -> Int {
        weekday == 1 ? 7 : weekday - 1
    }
}
