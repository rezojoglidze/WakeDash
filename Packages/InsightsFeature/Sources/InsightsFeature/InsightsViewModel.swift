import Foundation
import Observation
import WakeDashCore

struct DayPoint: Identifiable, Equatable {
    let day: Date
    let seconds: Double
    var id: Date { day }
}

struct WeekDay: Identifiable, Equatable {
    let date: Date
    let symbol: String
    let isToday: Bool
    let wokeUp: Bool
    var id: Date { date }
}

/// Everything the Insights screen shows, computed once per change instead of on every redraw.
struct InsightsSummary: Equatable {
    var streak: Int
    var bestStreak: Int
    var averageSolveSeconds: Double
    var total: Int
    var week: [WeekDay]
    var chart: [DayPoint]

    static let chartDays = 14

    init(records: [WakeRecord], now: Date, calendar: Calendar = .current) {
        let dates = records.map(\.date)
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: -offset, to: today) ?? today }

        streak = StreakCalculator.current(dates: dates, today: now, calendar: calendar)
        bestStreak = StreakCalculator.longest(dates: dates, calendar: calendar)
        total = records.count
        averageSolveSeconds = Self.average(records)

        let byDay = Dictionary(grouping: records) { calendar.startOfDay(for: $0.date) }
        week = (0..<7).reversed().map { offset in
            let date = calendar.startOfDay(for: day(offset))
            return WeekDay(
                date: date,
                symbol: WeekdayFormatting.veryShortSymbol(for: calendar.component(.weekday, from: date), calendar: calendar),
                isToday: offset == 0,
                wokeUp: byDay[date] != nil
            )
        }
        let start = day(Self.chartDays - 1)
        chart = byDay
            .filter { $0.key >= start && $0.key <= today }
            .map { DayPoint(day: $0.key, seconds: Self.average($0.value)) }
            .sorted { $0.day < $1.day }
    }

    private static func average(_ records: [WakeRecord]) -> Double {
        records.isEmpty ? 0 : records.map(\.solveSeconds).reduce(0, +) / Double(records.count)
    }
}

@MainActor
@Observable
public final class InsightsViewModel {
    @ObservationIgnored private let engine: WakeEngine

    public init(engine: WakeEngine) {
        self.engine = engine
    }

    var isEmpty: Bool { engine.records.isEmpty }

    func summary(now: Date) -> InsightsSummary {
        InsightsSummary(records: engine.records, now: now)
    }
}
