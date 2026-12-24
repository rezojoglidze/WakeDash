import Foundation
import Testing
import WakeDashCore
import WakeDashTestSupport

struct SchedulingTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        return calendar
    }

    /// Wednesday 2026-12-02 at the given time (UTC).
    private func wednesday(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: hour, minute: minute))!
    }

    @Test
    func oneShotAlarmLaterTodayRingsToday() {
        let fire = AlarmSchedule.nextFireDate(hour: 7, minute: 30, weekdays: [], after: wednesday(6), calendar: calendar)
        #expect(fire == wednesday(7, 30))
    }

    @Test
    func oneShotAlarmEarlierTodayRingsTomorrow() {
        let fire = AlarmSchedule.nextFireDate(hour: 7, minute: 30, weekdays: [], after: wednesday(8), calendar: calendar)
        #expect(fire == calendar.date(byAdding: .day, value: 1, to: wednesday(7, 30)))
    }

    @Test
    func repeatingAlarmPicksTheNearestMatchingWeekday() {
        // Wednesday 8:00, alarm 7:00 on Mon (2) and Fri (6) → Friday.
        let fire = AlarmSchedule.nextFireDate(hour: 7, minute: 0, weekdays: [2, 6], after: wednesday(8), calendar: calendar)
        #expect(fire == calendar.date(byAdding: .day, value: 2, to: wednesday(7)))
        #expect(calendar.component(.weekday, from: fire!) == 6)
    }

    @Test
    func repeatingAlarmLaterTodayRingsToday() {
        // Wednesday is weekday 4.
        let fire = AlarmSchedule.nextFireDate(hour: 9, minute: 0, weekdays: [4], after: wednesday(8), calendar: calendar)
        #expect(fire == wednesday(9))
    }

    @Test
    func weekdaySummaries() {
        #expect(WeekdayFormatting.summary(for: []) == "Once")
        #expect(WeekdayFormatting.summary(for: Array(1...7)) == "Every day")
        #expect(WeekdayFormatting.summary(for: [2, 3, 4, 5, 6]) == "Weekdays")
        #expect(WeekdayFormatting.summary(for: [1, 7]) == "Weekends")
    }

    @Test
    func weekdayOrderStartsAtTheFirstWeekday() {
        #expect(WeekdayFormatting.orderedWeekdays(calendar: calendar) == [2, 3, 4, 5, 6, 7, 1])
    }
}

struct BedtimeTests {
    @Test
    func bedtimeLeavesTheRequestedSleep() {
        let result = BedtimePlanner.bedtime(alarmHour: 7, alarmMinute: 0, sleepHours: 8)
        #expect(result.hour == 23)
        #expect(result.minute == 0)
        #expect(result.isPreviousDay)
    }

    @Test
    func windDownReminderComesThirtyMinutesEarlier() {
        let result = BedtimePlanner.bedtime(alarmHour: 7, alarmMinute: 0, sleepHours: 8, leadMinutes: 30)
        #expect(result.hour == 22)
        #expect(result.minute == 30)
    }

    @Test
    func afternoonAlarmStaysOnTheSameDay() {
        let result = BedtimePlanner.bedtime(alarmHour: 15, alarmMinute: 0, sleepHours: 7.5)
        #expect(result.hour == 7)
        #expect(result.minute == 30)
        #expect(!result.isPreviousDay)
    }

    @Test
    func previousWeekdayWrapsAround() {
        #expect(BedtimePlanner.previousWeekday(1) == 7)
        #expect(BedtimePlanner.previousWeekday(4) == 3)
    }
}

struct RaftTests {
    private func record(_ date: Date, _ outcome: WakeOutcome = .solved) -> WakeRecord {
        WakeRecord(date: date, solveSeconds: 1, problemCount: 1, wrongAnswers: 0, difficulty: .easy, outcome: outcome)
    }

    @Test
    func everyMorningAddsOneAndNothingTakesOneAway() {
        let today = Date(timeIntervalSince1970: 1_796_191_200)
        let calendar = TestEnvironment.calendar
        #expect(Raft.size(records: [], calendar: calendar) == 1, "Pebble is always there")
        let mornings = [0, 1, 5, 40].map { record(today.addingTimeInterval(-86_400 * $0)) }
        #expect(Raft.size(records: mornings, calendar: calendar) == 5, "Gaps don't matter")
        let nap = record(today.addingTimeInterval(3600))
        #expect(Raft.size(records: mornings + [nap], calendar: calendar) == 5, "A day counts once")
        let emergency = record(today.addingTimeInterval(-86_400 * 2), .emergency)
        #expect(Raft.size(records: mornings + [emergency], calendar: calendar) == 5)
    }

    @Test
    func thereIsAlwaysANextBay() {
        #expect(Raft.missing(size: 9) == 6)
        #expect(Raft.missing(size: 15) == 15)
        #expect(Raft.missing(size: 16) == 14)
    }
}

struct DaylightSavingTests {
    /// 2:30 doesn't exist in New York on 2027-03-14.
    @Test
    func editingOnASpringForwardDayKeepsTheTime() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let parts = ClockTime.components(of: ClockTime.date(hour: 2, minute: 30, calendar: calendar), calendar: calendar)
        #expect(parts == (2, 30))
    }

    /// In Santiago the clocks skip midnight, so that day starts at 01:00.
    @Test
    func aDayWithoutMidnightCountsOnce() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Santiago"))
        let records = try (4...7).map { day in
            let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: day, hour: 8)))
            return WakeRecord(date: date, solveSeconds: 1, problemCount: 1, wrongAnswers: 0, difficulty: .easy)
        }
        #expect(Raft.size(records: records, calendar: calendar) == 5)
    }
}
