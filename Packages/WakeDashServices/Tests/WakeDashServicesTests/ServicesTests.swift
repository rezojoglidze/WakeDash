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

    /// Reading AlarmKit's state right after the prompt was answered deadlocks with the alarm daemon.
    @Test
    func theAnswerToThePromptIsRememberedInsteadOfReadAgain() async throws {
        let authorization = AlarmAuthorization(initial: .notDetermined, ask: { .authorized })
        #expect(try await authorization.request() == .authorized)
        #expect(authorization.permission == .authorized)
    }

    @Test
    func recheckingThePermissionNoticesSettingsButNeverPrompts() async throws {
        var asked = 0
        let undecided = AlarmAuthorization(initial: .notDetermined) {
            asked += 1
            return .authorized
        }
        #expect(try await !undecided.recheck())
        #expect(asked == 0)

        let changed = AlarmAuthorization(initial: .authorized, ask: { .denied })
        #expect(try await changed.recheck())
        #expect(changed.permission == .denied)
        #expect(try await !changed.recheck())
    }

    @Test
    func alarmsRoundTripThroughTheDatabase() throws {
        let store = try SwiftDataStore(inMemory: true)
        var alarm = AlarmItem(hour: 6, minute: 45, label: "Run", weekdays: [2, 4], problemCount: 4, difficulty: .hard, sound: .pulse, wakeCheckMinutes: 10, toughLove: true)
        try store.save(alarm)
        #expect(try store.alarms() == [alarm])
        alarm.isEnabled = false
        alarm.mission = .barcode
        alarm.barcode = Barcode(payload: "4006381333931", name: "Toothpaste")
        alarm.acceptsAnyCode = true
        alarm.wakeCheckMinutes = nil
        try store.save(alarm)
        #expect(try store.alarms() == [alarm])
        try store.delete(id: alarm.id)
        #expect(try store.alarms().isEmpty)
    }

    @Test
    func recordsAreNewestFirst() throws {
        let store = try SwiftDataStore(inMemory: true)
        for offset in [1.0, 3, 2] {
            try store.save(WakeRecord(
                date: Date(timeIntervalSince1970: offset), solveSeconds: offset,
                problemCount: 3, wrongAnswers: 0, difficulty: .hard
            ))
        }
        #expect(try store.records().map(\.solveSeconds) == [3, 2, 1])
    }

    @Test
    func savingARecordAgainUpdatesIt() throws {
        let store = try SwiftDataStore(inMemory: true)
        var record = WakeRecord(
            date: Date(timeIntervalSince1970: 100), rangAt: Date(timeIntervalSince1970: 40), solveSeconds: 30,
            mission: .memory, problemCount: 3, wrongAnswers: 1, difficulty: .easy, reRings: 2
        )
        try store.save(record)
        record.wakeCheck = .confirmed
        try store.save(record)
        #expect(try store.records() == [record])
    }

    @Test
    func wakeStateSurvivesARelaunch() {
        let defaults = TestEnvironment.makeDefaults()
        let context = WakeContext(alarm: AlarmItem(label: "Gym"))
        let session = WakeSession(
            context: context, startedAt: .distantPast, lastDismissAt: .distantPast, reRingIDs: [UUID()],
            progress: MissionProgress(solved: 2)
        )
        let check = WakeCheck(
            alarmIDs: [UUID()], context: context, asksAt: .distantPast, ringsAt: .distantFuture, recordID: UUID()
        )
        let entry = AlarmLedger(fingerprint: "a", dueDate: .distantFuture, answeredAt: .distantPast, backupIDs: [UUID()])
        let first = UserDefaultsWakeStateStore(defaults: defaults)
        first.session = session
        first.wakeChecks[context.alarmID] = check
        first.ledger[context.alarmID] = entry
        first.timeZoneID = "Asia/Tbilisi"

        let second = UserDefaultsWakeStateStore(defaults: defaults)
        #expect(second.session == session)
        #expect(second.wakeChecks == [context.alarmID: check])
        #expect(second.ledger == [context.alarmID: entry])
        #expect(second.timeZoneID == "Asia/Tbilisi")
        second.session = nil
        #expect(first.session == nil)
    }

    @Test
    func theWakeCheckCanBeAnsweredFromTheNotification() throws {
        let id = UUID()
        let request = NotificationService.wakeCheckRequest(for: id, at: .now.addingTimeInterval(300))
        let trigger = try #require(request.trigger as? UNTimeIntervalNotificationTrigger)
        #expect(abs(trigger.timeInterval - 300) < 2)
        #expect(request.content.categoryIdentifier == NotificationService.wakeCheckCategory)
        #expect(request.content.userInfo[NotificationService.alarmIDKey] as? String == id.uuidString)
    }

    @Test
    func reminderRequestsRepeatOnTheirWeekday() throws {
        let reminder = try #require(ReminderPlanner.reminders(
            for: [AlarmItem(hour: 7, weekdays: [2])], sleepGoalHours: 8, now: .now
        ).first)
        let request = NotificationService.request(for: reminder)
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.repeats)
        #expect(trigger.dateComponents.weekday == 1)
        #expect(request.identifier.hasPrefix(ReminderPlanner.identifierPrefix))
    }
}
