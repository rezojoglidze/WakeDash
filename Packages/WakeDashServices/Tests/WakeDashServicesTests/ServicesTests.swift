import AlarmKit
import Foundation
import Testing
import UserNotifications
import WakeDashCore
import WakeDashTestSupport
@testable import WakeDashServices

@MainActor
struct ServicesTests {
    @Test
    func localeWeekdayMappingCoversAllDays() {
        let days = (1...7).compactMap(AlarmKitService.localeWeekday(from:))
        #expect(Set(days).count == 7)
        #expect(days.first == .sunday)
        #expect(AlarmKitService.localeWeekday(from: 0) == nil)
        #expect(AlarmKitService.localeWeekday(from: 8) == nil)
    }

    @Test
    func triggersBecomeAlarmKitSchedules() {
        #expect(AlarmKitService.schedule(for: .time(hour: 7, minute: 5, weekdays: []))
            == .relative(.init(time: .init(hour: 7, minute: 5), repeats: .never)))
        #expect(AlarmKitService.schedule(for: .time(hour: 7, minute: 5, weekdays: [2]))
            == .relative(.init(time: .init(hour: 7, minute: 5), repeats: .weekly([.monday]))))
    }

    @Test
    func alarmsRoundTripThroughTheDatabase() throws {
        let store = try SwiftDataStore(inMemory: true)
        var alarm = AlarmItem(hour: 6, minute: 45, label: "Run", weekdays: [2, 4], problemCount: 4, difficulty: .hard, sound: .pulse, toughLove: true)
        try store.save(alarm)
        #expect(try store.alarms() == [alarm])
        alarm.isEnabled = false
        try store.save(alarm)
        #expect(try store.alarms() == [alarm])
        try store.delete(id: alarm.id)
        #expect(try store.alarms().isEmpty)
    }

    @Test
    func recordsAreNewestFirst() throws {
        let store = try SwiftDataStore(inMemory: true)
        for offset in [1.0, 3, 2] {
            try store.add(WakeRecord(
                date: Date(timeIntervalSince1970: offset), solveSeconds: offset,
                problemCount: 3, wrongAnswers: 0, difficulty: .hard
            ))
        }
        #expect(try store.records().map(\.solveSeconds) == [3, 2, 1])
    }

    @Test
    func wakeStateSurvivesARelaunch() {
        let defaults = TestEnvironment.makeDefaults()
        let context = WakeContext(alarm: AlarmItem(label: "Gym"))
        let session = WakeSession(context: context, startedAt: .distantPast, lastDismissAt: .distantPast, reRingIDs: [UUID()])
        let check = StayAwakeCheck(id: UUID(), context: context)
        let first = UserDefaultsWakeStateStore(defaults: defaults)
        first.session = session
        first.stayAwakeChecks[context.alarmID] = check
        first.oneShotFireDates[context.alarmID] = .distantFuture

        let second = UserDefaultsWakeStateStore(defaults: defaults)
        #expect(second.session == session)
        #expect(second.stayAwakeChecks == [context.alarmID: check])
        #expect(second.oneShotFireDates == [context.alarmID: .distantFuture])
        second.session = nil
        #expect(first.session == nil)
    }

    @Test
    func reminderRequestsRepeatOnTheirWeekday() throws {
        let reminder = try #require(ReminderPlanner.reminders(
            for: [AlarmItem(hour: 7, weekdays: [2])], sleepGoalHours: 8, now: .now
        ).first)
        let request = BedtimeNotificationService.request(for: reminder)
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.repeats)
        #expect(trigger.dateComponents.weekday == 1)
        #expect(request.identifier.hasPrefix(ReminderPlanner.identifierPrefix))
    }
}
