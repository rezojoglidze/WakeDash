import Foundation

/// Pure scheduling math.
public enum AlarmSchedule {
    public static func nextFireDate(
        hour: Int,
        minute: Int,
        weekdays: [Int],
        after date: Date,
        calendar: Calendar = .current
    ) -> Date? {
        if weekdays.isEmpty {
            let components = DateComponents(hour: hour, minute: minute, second: 0)
            return calendar.nextDate(after: date, matching: components, matchingPolicy: .nextTime)
        }
        return weekdays
            .compactMap { weekday -> Date? in
                let components = DateComponents(hour: hour, minute: minute, second: 0, weekday: weekday)
                return calendar.nextDate(after: date, matching: components, matchingPolicy: .nextTime)
            }
            .min()
    }

    public static func previousFireDate(
        hour: Int,
        minute: Int,
        weekdays: [Int],
        before date: Date,
        calendar: Calendar = .current
    ) -> Date? {
        let days: [Int?] = weekdays.isEmpty ? [nil] : weekdays
        return days
            .compactMap { weekday -> Date? in
                let components = DateComponents(hour: hour, minute: minute, second: 0, weekday: weekday)
                // The search excludes its starting point, which counts here.
                return calendar.nextDate(
                    after: date.addingTimeInterval(1), matching: components,
                    matchingPolicy: .nextTime, direction: .backward
                )
            }
            .max()
    }
}

/// Converts between an hour/minute pair and the `Date` that pickers and formatters need.
///
/// It anchors to a fixed mid-January day rather than today: on a spring-forward day some wall-clock times
/// don't exist, and editing an alarm then would silently move it by an hour.
public enum ClockTime {
    public static func date(hour: Int, minute: Int, calendar: Calendar = .current) -> Date {
        let components = DateComponents(year: 2001, month: 1, day: 15, hour: hour, minute: minute)
        return calendar.date(from: components) ?? Date(timeIntervalSinceReferenceDate: 0)
    }

    public static func components(of date: Date, calendar: Calendar = .current) -> (hour: Int, minute: Int) {
        (calendar.component(.hour, from: date), calendar.component(.minute, from: date))
    }

    public static func formatted(hour: Int, minute: Int) -> String {
        formatted(date(hour: hour, minute: minute))
    }

    /// "7:00 AM", or "07:00" where the clock has 24 hours.
    public static func formatted(_ date: Date, locale: Locale = .app) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale))
    }
}
