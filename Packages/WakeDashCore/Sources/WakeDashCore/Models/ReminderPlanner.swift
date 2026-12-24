import Foundation

/// One "time to wind down" notification to schedule.
public struct BedtimeReminder: Equatable, Sendable {
    public var identifier: String
    /// Calendar components the notification fires on.
    public var fireComponents: DateComponents
    public var repeats: Bool
    public var bedtimeHour: Int
    public var bedtimeMinute: Int
    public var sleepGoalHours: Double
}

public enum ReminderPlanner {
    public static let identifierPrefix = "wakedash.bedtime."
    /// iOS silently drops pending local notifications beyond this number.
    public static let pendingLimit = 64

    public static func reminders(
        for alarms: [AlarmItem],
        sleepGoalHours: Double,
        now: Date,
        calendar: Calendar = .current
    ) -> [BedtimeReminder] {
        var result: [BedtimeReminder] = []
        // Alarms that share a wake-up time must not produce several identical banners.
        var seen: Set<DateComponents> = []

        for alarm in alarms where alarm.isEnabled {
            let fire = BedtimePlanner.bedtime(
                alarmHour: alarm.hour,
                alarmMinute: alarm.minute,
                sleepHours: sleepGoalHours,
                leadMinutes: Int(BedtimePlanner.windDownLead / 60)
            )
            let bedtime = BedtimePlanner.bedtime(
                alarmHour: alarm.hour, alarmMinute: alarm.minute, sleepHours: sleepGoalHours
            )
            func append(_ identifier: String, _ components: DateComponents, repeats: Bool) {
                guard seen.insert(components).inserted else { return }
                result.append(BedtimeReminder(
                    identifier: identifier,
                    fireComponents: components,
                    repeats: repeats,
                    bedtimeHour: bedtime.hour,
                    bedtimeMinute: bedtime.minute,
                    sleepGoalHours: sleepGoalHours
                ))
            }

            if alarm.isRepeating {
                // No wind-down before a morning that is skipped.
                let plan = PausePlanner.plan(for: alarm, now: now, calendar: calendar)
                for ring in plan?.dates ?? [] {
                    let date = ring.addingTimeInterval(-(sleepGoalHours * 3600 + BedtimePlanner.windDownLead))
                    guard date > now else { continue }
                    append(
                        "\(identifierPrefix)\(alarm.id)-\(Int(ring.timeIntervalSinceReferenceDate))",
                        calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date),
                        repeats: false
                    )
                }
                for weekday in plan?.weekdays ?? alarm.weekdays {
                    let day = fire.isPreviousDay ? BedtimePlanner.previousWeekday(weekday) : weekday
                    append(
                        "\(identifierPrefix)\(alarm.id)-\(weekday)",
                        DateComponents(hour: fire.hour, minute: fire.minute, weekday: day),
                        repeats: true
                    )
                }
            } else if let ring = alarm.nextFireDate(after: now, calendar: calendar) {
                let date = ring.addingTimeInterval(-(sleepGoalHours * 3600 + BedtimePlanner.windDownLead))
                guard date > now else { continue }
                append(
                    "\(identifierPrefix)\(alarm.id)",
                    calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date),
                    repeats: false
                )
            }
        }
        return Array(result.prefix(pendingLimit))
    }
}
