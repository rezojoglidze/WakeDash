import Foundation

/// One of the last seven days, and whether the user got up with WakeDash.
public struct WakeDay: Identifiable, Equatable, Sendable {
    public let date: Date
    public let symbol: String
    public let isToday: Bool
    public let wokeUp: Bool
    public var id: Date { date }

    /// The seven days up to and including today.
    public static func week(records: [WakeRecord], now: Date, calendar: Calendar = .current) -> [WakeDay] {
        let today = calendar.startOfDay(for: now)
        let days = Set(records.wakeUps.map { calendar.startOfDay(for: $0.date) })
        return (0..<7).reversed().map { offset in
            let date = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -offset, to: today) ?? today)
            return WakeDay(
                date: date,
                symbol: WeekdayFormatting.veryShortSymbol(for: calendar.component(.weekday, from: date), calendar: calendar),
                isToday: offset == 0,
                wokeUp: days.contains(date)
            )
        }
    }
}
