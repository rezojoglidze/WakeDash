import Foundation

/// A ring scheduled in advance, shortly after the user's alarm.
public struct BackupRing: Equatable, Sendable {
    /// 1 for the first ring after the alarm.
    public var index: Int
    public var trigger: AlarmTrigger
}

/// Plans rings that don't depend on any of our code running.
///
/// iOS can silence an alarm without running its Stop intent: developers report it for swiping the alert away
/// on an unlocked iPhone. It may also play a custom sound only once. In both cases nothing would bring the
/// alarm back, so the next rings are handed to the system together with the alarm, and taken back as soon as
/// the user answers it.
public enum BackupPlanner {
    /// The system limits how many alarms an app may have but doesn't document the number.
    static let budget = 30
    static let maxDepth = 5

    public static func depth(enabledAlarms: Int) -> Int {
        min(max(budget / max(enabledAlarms, 1), 1), maxDepth)
    }

    /// - Parameter answeredAt: When the alarm was last answered or changed. Rings that would still follow the
    ///   occurrence before that are left out; they return with the next plan made after they have passed.
    public static func rings(
        for alarm: AlarmItem,
        depth: Int,
        answeredAt: Date?,
        now: Date,
        calendar: Calendar
    ) -> [BackupRing] {
        if let plan = PausePlanner.plan(for: alarm, now: now, calendar: calendar) {
            return rings(for: alarm, plan: plan, depth: depth, answeredAt: answeredAt, now: now, calendar: calendar)
        }
        let interval = Int(WakeContext(alarm: alarm).reRingInterval / 60)
        let previous = alarm.previousFireDate(before: now, calendar: calendar)
        let isAnswered = previous.map { previous in answeredAt.map { $0 >= previous } ?? false } ?? true

        return (1...max(depth, 1)).compactMap { index in
            let total = alarm.hour * 60 + alarm.minute + index * interval
            let crossesMidnight = total >= 24 * 60
            var weekdays = alarm.weekdays.map { crossesMidnight ? $0 % 7 + 1 : $0 }

            if let previous {
                let ring = previous.addingTimeInterval(TimeInterval(index * interval * 60))
                if ring > now, isAnswered {
                    if !alarm.isRepeating { return nil }
                    let today = calendar.component(.weekday, from: ring)
                    weekdays.removeAll { $0 == today }
                    if weekdays.isEmpty { return nil }
                }
            }
            return BackupRing(
                index: index,
                trigger: .time(hour: total / 60 % 24, minute: total % 60, weekdays: weekdays.sorted())
            )
        }
    }

    /// While an alarm is paused, only the weekdays that go on ringing every week have weekly backups. Of the
    /// single rings the first one gets some: answering it puts everything back to normal.
    private static func rings(
        for alarm: AlarmItem, plan: PausePlan, depth: Int, answeredAt: Date?, now: Date, calendar: Calendar
    ) -> [BackupRing] {
        var result: [BackupRing] = []
        if !plan.weekdays.isEmpty {
            var weekly = alarm
            weekly.weekdays = plan.weekdays
            weekly.pausedUntil = nil
            result = rings(for: weekly, depth: depth, answeredAt: answeredAt, now: now, calendar: calendar)
        }
        guard let first = plan.dates.first else { return result }
        let interval = WakeContext(alarm: alarm).reRingInterval
        return result + (1...max(depth, 1)).map { index in
            BackupRing(index: index, trigger: .fixed(first.addingTimeInterval(interval * Double(index))))
        }
    }
}
