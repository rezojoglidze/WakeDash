import Foundation
import Testing
import WakeDashCore
import WakeDashTestSupport
@testable import InsightsFeature

struct InsightsSummaryTests {
    private let now = Date(timeIntervalSince1970: 1_796_191_200)

    private func record(
        _ daysAgo: Int, toGetUp: Double? = 60, reRings: Int = 0, mission: Mission = .math,
        outcome: WakeOutcome = .solved, check: WakeCheckResult? = nil, shift: Double = 0
    ) -> WakeRecord {
        let date = now.addingTimeInterval(Double(-daysAgo) * 86_400 + shift)
        return WakeRecord(
            date: date, rangAt: toGetUp.map { date.addingTimeInterval(-$0) }, solveSeconds: 30, mission: mission,
            problemCount: 3, wrongAnswers: 0, difficulty: .medium, reRings: reRings, outcome: outcome, wakeCheck: check
        )
    }

    private func summary(_ records: [WakeRecord]) -> InsightsSummary {
        InsightsSummary(records: records, now: now, calendar: TestEnvironment.calendar)
    }

    @Test
    func summarizesTheHistory() {
        let result = summary([
            record(0, toGetUp: 60, check: .confirmed), record(1, toGetUp: 180, reRings: 1, check: .alarmNeeded),
            record(20, toGetUp: 900),
        ])
        #expect(result.streak == 2)
        #expect(result.total == 3)
        #expect(result.averageSecondsToGetUp == 120, "Only the last two weeks")
        #expect(result.firstRing?.count == 1)
        #expect(result.firstRing?.of == 2)
        #expect(result.checksPassed?.count == 1)
        #expect(result.checksPassed?.of == 2)
        #expect(result.week.map(\.wokeUp) == [false, false, false, false, false, true, true])
        #expect(result.chart.map(\.minutesToGetUp) == [3, 1])
    }

    @Test
    func emergencyStopsAreNoWakeUps() {
        let result = summary([record(0, outcome: .emergency), record(1)])
        #expect(result.total == 1)
        #expect(result.emergencies == 1)
        #expect(result.week.last?.wokeUp == false)
        #expect(result.chart.count == 1)
    }

    @Test
    func historyFromBeforeTheRingWasRecordedIsNotGuessed() {
        let result = summary([record(0, toGetUp: nil), record(1, toGetUp: nil)])
        #expect(result.averageSecondsToGetUp == nil)
        #expect(result.firstRing == nil)
        #expect(result.chart.count == 2)
        #expect(result.streak == 2)
    }

    @Test
    func aTrendNeedsBothWeeks() {
        let faster = (0..<4).map { record($0, toGetUp: 60) } + (7..<11).map { record($0, toGetUp: 120) }
        #expect(summary(faster).insight == .faster(seconds: 60))
        let slower = (0..<4).map { record($0, toGetUp: 120) } + (7..<11).map { record($0, toGetUp: 60) }
        #expect(summary(slower).insight == .slower(seconds: 60))
        #expect(summary([record(0, toGetUp: 10), record(8, toGetUp: 600)]).insight == .gettingStarted)
    }

    @Test
    func withoutATrendItLooksForGoodHabits() {
        #expect(summary((0..<4).map { record($0) }).insight == .firstRing(count: 4, of: 4))
        let steady = (0..<4).map { record($0, reRings: 2, shift: Double($0) * 300) }
        guard case .steady(let minutes, _) = summary(steady).insight else {
            Issue.record("Expected a steady rhythm")
            return
        }
        #expect(minutes == 10)
    }

    @Test
    func missionsAreComparedOnlyIfUsed() {
        let result = summary([record(0, mission: .barcode), record(1), record(2)])
        #expect(result.missions.map(\.mission) == [.math, .barcode])
        #expect(result.missions.map(\.count) == [2, 1])
    }

    @Test
    func anEmptyHistoryIsHandled() {
        let result = summary([])
        #expect(result.averageSecondsToGetUp == nil)
        #expect(result.chart.isEmpty)
        #expect(result.week.count == 7)
        #expect(result.insight == .gettingStarted)
    }
}
