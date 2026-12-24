import Foundation
import Observation
import WakeDashCore

/// One observation about the user's mornings, in words.
enum Insight: Equatable {
    case faster(seconds: Double)
    case slower(seconds: Double)
    case firstRing(count: Int, of: Int)
    case steady(minutes: Int, around: Date)
    case gettingStarted
}

struct DayPoint: Identifiable, Equatable {
    let day: Date
    /// Minutes from the first ring to being up.
    let minutesToGetUp: Double?
    /// The time of day the user was up, on an arbitrary common day.
    let timeOfDay: Date
    var id: Date { day }
}

struct MissionStat: Identifiable, Equatable {
    let mission: Mission
    let count: Int
    let averageSeconds: Double
    var id: Mission { mission }
}

/// Everything the Insights screen shows. Only finished missions count as wake-ups.
struct InsightsSummary: Equatable {
    var streak: Int
    var bestStreak: Int
    var total: Int
    var week: [WakeDay]
    /// Averages and rates cover the last two weeks: old habits shouldn't hide new ones.
    var averageSecondsToGetUp: Double?
    var firstRing: (count: Int, of: Int)?
    var checksPassed: (count: Int, of: Int)?
    var emergencies: Int
    var missions: [MissionStat]
    var chart: [DayPoint]
    var insight: Insight

    static let days = 14

    init(records: [WakeRecord], now: Date, calendar: Calendar = .current) {
        let wakeUps = records.wakeUps
        let dates = wakeUps.map(\.date)
        let today = calendar.startOfDay(for: now)
        func start(daysAgo: Int) -> Date { calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today }

        streak = StreakCalculator.current(dates: dates, today: now, calendar: calendar)
        bestStreak = StreakCalculator.longest(dates: dates, calendar: calendar)
        total = wakeUps.count
        week = WakeDay.week(records: records, now: now, calendar: calendar)

        let periodStart = start(daysAgo: Self.days - 1)
        let recent = wakeUps.filter { $0.date >= periodStart && $0.date <= now }
        // Older versions didn't record the ring, so those mornings can't tell how long it took.
        let timed = recent.filter { $0.rangAt != nil }
        averageSecondsToGetUp = Self.average(timed.compactMap(\.secondsToGetUp))
        firstRing = timed.isEmpty ? nil : (timed.count { $0.reRings == 0 }, timed.count)
        let checks = recent.compactMap(\.wakeCheck)
        checksPassed = checks.isEmpty ? nil : (checks.count { $0 == .confirmed }, checks.count)
        emergencies = records.count { $0.outcome == .emergency && $0.date >= periodStart }

        missions = Mission.allCases.compactMap { mission in
            let matching = recent.filter { $0.mission == mission }
            guard let average = Self.average(matching.map(\.solveSeconds)) else { return nil }
            return MissionStat(mission: mission, count: matching.count, averageSeconds: average)
        }

        chart = Dictionary(grouping: recent) { calendar.startOfDay(for: $0.date) }
            .compactMap { day, records in
                // The first wake-up of a day is the morning; later ones are naps.
                guard let first = records.min(by: { $0.date < $1.date }) else { return nil }
                let parts = calendar.dateComponents([.hour, .minute], from: first.date)
                return DayPoint(
                    day: day,
                    minutesToGetUp: first.secondsToGetUp.map { $0 / 60 },
                    timeOfDay: ClockTime.date(hour: parts.hour ?? 0, minute: parts.minute ?? 0, calendar: calendar)
                )
            }
            .sorted { $0.day < $1.day }

        insight = Self.insight(
            thisWeek: timed.filter { $0.date >= start(daysAgo: 6) },
            lastWeek: timed.filter { $0.date < start(daysAgo: 6) },
            chart: chart
        )
    }

    static func == (lhs: InsightsSummary, rhs: InsightsSummary) -> Bool {
        lhs.streak == rhs.streak && lhs.total == rhs.total && lhs.chart == rhs.chart && lhs.week == rhs.week
            && lhs.insight == rhs.insight && lhs.missions == rhs.missions
    }

    private static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    /// Says something only when there is enough behind it: a trend needs three mornings in both weeks.
    private static func insight(thisWeek: [WakeRecord], lastWeek: [WakeRecord], chart: [DayPoint]) -> Insight {
        if thisWeek.count >= 3, lastWeek.count >= 3,
           let now = average(thisWeek.compactMap(\.secondsToGetUp)),
           let before = average(lastWeek.compactMap(\.secondsToGetUp)),
           abs(now - before) >= 15 {
            return now < before ? .faster(seconds: before - now) : .slower(seconds: now - before)
        }
        let onFirst = thisWeek.count { $0.reRings == 0 }
        if thisWeek.count >= 3, onFirst * 3 >= thisWeek.count * 2 { return .firstRing(count: onFirst, of: thisWeek.count) }
        if chart.count >= 4 {
            let times = chart.map(\.timeOfDay.timeIntervalSinceReferenceDate).sorted()
            let middle = times[times.count / 2]
            let spread = times.map { abs($0 - middle) }.max() ?? 0
            if spread <= 45 * 60 {
                return .steady(minutes: max(Int((spread / 60).rounded(.up)), 5), around: Date(timeIntervalSinceReferenceDate: middle))
            }
        }
        return .gettingStarted
    }
}

@MainActor
@Observable
public final class InsightsViewModel {
    enum Metric: CaseIterable, Identifiable {
        case timeToGetUp
        case wakeUpTime

        var id: Self { self }

        var title: LocalizedStringResource {
            switch self {
            case .timeToGetUp: "Time to get up"
            case .wakeUpTime: "Up at"
            }
        }
    }

    var metric = Metric.timeToGetUp

    @ObservationIgnored private let engine: WakeEngine

    public init(engine: WakeEngine) {
        self.engine = engine
    }

    var isEmpty: Bool { engine.records.wakeUps.isEmpty }

    func summary(now: Date) -> InsightsSummary {
        InsightsSummary(records: engine.records, now: now)
    }
}
