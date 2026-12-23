import Foundation
import Testing
import WakeDashCore
import WakeDashTestSupport
@testable import InsightsFeature

struct InsightsSummaryTests {
    private let now = Date(timeIntervalSince1970: 1_796_191_200)

    private func record(daysAgo: Int, seconds: Double) -> WakeRecord {
        WakeRecord(
            date: now.addingTimeInterval(Double(-daysAgo) * 86_400), solveSeconds: seconds,
            problemCount: 3, wrongAnswers: 0, difficulty: .medium
        )
    }

    @Test
    func summarizesTheHistory() {
        let records = [record(daysAgo: 0, seconds: 20), record(daysAgo: 0, seconds: 40),
                       record(daysAgo: 1, seconds: 60), record(daysAgo: 20, seconds: 80)]
        let summary = InsightsSummary(records: records, now: now, calendar: TestEnvironment.calendar)
        #expect(summary.streak == 2)
        #expect(summary.bestStreak == 2)
        #expect(summary.total == 4)
        #expect(summary.averageSolveSeconds == 50)
        #expect(summary.week.map(\.wokeUp) == [false, false, false, false, false, true, true])
        #expect(summary.week.last?.isToday == true)
        #expect(summary.chart.map(\.seconds) == [60, 30], "One bar per day, last two weeks only")
    }

    @Test
    func emptyHistoryIsAllZeros() {
        let summary = InsightsSummary(records: [], now: now, calendar: TestEnvironment.calendar)
        #expect(summary.averageSolveSeconds == 0)
        #expect(summary.chart.isEmpty)
        #expect(summary.week.count == 7)
    }
}
