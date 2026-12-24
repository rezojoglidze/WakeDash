import Foundation
import WakeDashCore

/// An editable copy of an alarm, so "Cancel" really discards changes.
struct AlarmDraft: Equatable {
    private(set) var original: AlarmItem
    var time: Date
    var label: String
    var weekdays: Set<Int>
    var problemCount: Int
    var difficulty: Difficulty
    var sound: AlarmSound
    var stayAwakeCheck: Bool
    var toughLove: Bool

    init(alarm: AlarmItem = AlarmItem()) {
        original = alarm
        time = ClockTime.date(hour: alarm.hour, minute: alarm.minute)
        label = alarm.label
        weekdays = Set(alarm.weekdays)
        problemCount = alarm.problemCount
        difficulty = alarm.difficulty
        sound = alarm.sound
        stayAwakeCheck = alarm.stayAwakeCheck
        toughLove = alarm.toughLove
    }

    /// The edited alarm. Saving always switches it on.
    var alarm: AlarmItem {
        let parts = ClockTime.components(of: time)
        return AlarmItem(
            id: original.id,
            hour: parts.hour,
            minute: parts.minute,
            label: label.trimmingCharacters(in: .whitespacesAndNewlines),
            weekdays: weekdays.sorted(),
            isEnabled: true,
            problemCount: problemCount,
            difficulty: difficulty,
            sound: sound,
            stayAwakeCheck: stayAwakeCheck,
            toughLove: toughLove
        )
    }

    mutating func toggle(_ weekday: Int) {
        if weekdays.remove(weekday) == nil { weekdays.insert(weekday) }
    }
}
