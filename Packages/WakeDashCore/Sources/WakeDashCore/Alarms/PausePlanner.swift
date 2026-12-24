import Foundation

/// How a repeating alarm is handed to the system while some of its rings are skipped.
public struct PausePlan: Equatable, Sendable {
    /// Weekdays the pause doesn't touch. They keep ringing every week.
    public var weekdays: [Int]
    /// The first rings after the pause, one by one, of the weekdays it does touch.
    public var dates: [Date]
}

/// The system knows "every week" and "once", but not "every week except this Friday".
///
/// Leaving the alarm out until the pause is over would need the app to run at the right time, and nothing
/// guarantees that. So the affected weekdays are scheduled as single rings for the following weeks. The first
/// one that rings, or the app being opened, puts the weekly alarm back.
public enum PausePlanner {
    /// How many single rings one weekday gets, and how many an alarm gets in all: the system limits the
    /// number of alarms without saying where.
    static let ringsPerWeekday = 4
    static let maxDates = 10

    /// `nil` when nothing is skipped, so the alarm simply repeats.
    public static func plan(for alarm: AlarmItem, now: Date, calendar: Calendar) -> PausePlan? {
        guard alarm.isRepeating, let end = alarm.pausedUntil, end > now else { return nil }
        var plan = PausePlan(weekdays: [], dates: [])
        for weekday in alarm.weekdays {
            func ring(after date: Date) -> Date? {
                AlarmSchedule.nextFireDate(
                    hour: alarm.hour, minute: alarm.minute, weekdays: [weekday], after: date, calendar: calendar
                )
            }
            guard let next = ring(after: now) else { continue }
            if next >= end {
                plan.weekdays.append(weekday)
                continue
            }
            // Just before the end, because the search excludes its starting point.
            var date = ring(after: end.addingTimeInterval(-1))
            for _ in 0..<ringsPerWeekday {
                guard let found = date else { break }
                plan.dates.append(found)
                date = ring(after: found)
            }
        }
        guard !plan.dates.isEmpty else { return nil }
        plan.weekdays.sort()
        plan.dates = Array(plan.dates.sorted().prefix(maxDates))
        return plan
    }
}
