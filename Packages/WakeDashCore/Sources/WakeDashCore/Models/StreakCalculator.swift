import Foundation

/// Streak maths over a list of wake-up dates.
public enum StreakCalculator {
    /// Consecutive days (ending today, or yesterday if today has no wake-up yet) with at least one wake-up.
    public static func current(dates: [Date], today: Date = .now, calendar: Calendar = .current) -> Int {
        let days = Set(dates.map { calendar.startOfDay(for: $0) })
        let startOfToday = calendar.startOfDay(for: today)
        guard var cursor = calendar.date(byAdding: .day, value: days.contains(startOfToday) ? 0 : -1, to: startOfToday) else {
            return 0
        }
        var streak = 0
        while days.contains(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = calendar.startOfDay(for: previous)
        }
        return streak
    }

    /// The longest run of consecutive days ever recorded.
    public static func longest(dates: [Date], calendar: Calendar = .current) -> Int {
        let days = Set(dates.map { calendar.startOfDay(for: $0) }).sorted()
        var best = 0
        var run = 0
        var previous: Date?
        for day in days {
            // Compared by day, not instant: where DST starts at midnight a day doesn't begin at 00:00.
            if let previous, let next = calendar.date(byAdding: .day, value: 1, to: previous),
               calendar.isDate(next, inSameDayAs: day) {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }
        return best
    }
}
