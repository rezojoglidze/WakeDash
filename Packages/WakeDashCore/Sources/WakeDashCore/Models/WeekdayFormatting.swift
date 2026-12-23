import Foundation

public enum WeekdayFormatting {
    /// Calendar weekdays (1 = Sunday) ordered starting from the user's first weekday.
    public static func orderedWeekdays(calendar: Calendar = .current) -> [Int] {
        let first = calendar.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    public static func shortSymbol(for weekday: Int, calendar: Calendar = .current) -> String {
        symbol(weekday, in: calendar.shortWeekdaySymbols)
    }

    public static func veryShortSymbol(for weekday: Int, calendar: Calendar = .current) -> String {
        symbol(weekday, in: calendar.veryShortWeekdaySymbols)
    }

    public static func fullSymbol(for weekday: Int, calendar: Calendar = .current) -> String {
        symbol(weekday, in: calendar.weekdaySymbols)
    }

    private static func symbol(_ weekday: Int, in symbols: [String]) -> String {
        symbols.indices.contains(weekday - 1) ? symbols[weekday - 1] : ""
    }

    /// "Once", "Every day", "Weekdays", "Weekends" or a list like "Mon, Wed, Fri".
    public static func summary(for weekdays: [Int], calendar: Calendar = .current) -> String {
        let set = Set(weekdays)
        switch set {
        case []: return String(localized: "Once")
        case Set(1...7): return String(localized: "Every day")
        case Set(2...6): return String(localized: "Weekdays")
        case [1, 7]: return String(localized: "Weekends")
        default:
            return orderedWeekdays(calendar: calendar)
                .filter(set.contains)
                .map { shortSymbol(for: $0, calendar: calendar) }
                .formatted(.list(type: .and, width: .narrow))
        }
    }
}
