import Foundation
import WakeDashCore

/// An editable copy of an alarm, so "Cancel" really discards changes.
struct AlarmDraft: Equatable {
    private(set) var original: AlarmItem
    var time: Date
    var label: String
    var weekdays: Set<Int>
    var mission: Mission
    var barcode: Barcode?
    var acceptsAnyCode: Bool
    var problemCount: Int
    var difficulty: Difficulty
    var sound: AlarmSound
    var wakeCheckMinutes: Int?
    var toughLove: Bool
    var pausedUntil: Date?

    init(alarm: AlarmItem = AlarmItem()) {
        original = alarm
        time = ClockTime.date(hour: alarm.hour, minute: alarm.minute)
        label = alarm.label
        weekdays = Set(alarm.weekdays)
        mission = alarm.mission
        barcode = alarm.barcode
        acceptsAnyCode = alarm.acceptsAnyCode
        problemCount = alarm.problemCount
        difficulty = alarm.difficulty
        sound = alarm.sound
        wakeCheckMinutes = alarm.wakeCheckMinutes
        toughLove = alarm.toughLove
        pausedUntil = alarm.pausedUntil
    }

    /// The edited alarm. Saving always switches it on.
    var alarm: AlarmItem {
        let parts = ClockTime.components(of: time)
        let barcode = barcode.map {
            Barcode(payload: $0.payload, name: $0.name.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return AlarmItem(
            id: original.id,
            hour: parts.hour,
            minute: parts.minute,
            label: label.trimmingCharacters(in: .whitespacesAndNewlines),
            weekdays: weekdays.sorted(),
            isEnabled: true,
            mission: mission,
            barcode: barcode,
            acceptsAnyCode: acceptsAnyCode,
            problemCount: problemCount,
            difficulty: difficulty,
            sound: sound,
            wakeCheckMinutes: wakeCheckMinutes,
            toughLove: toughLove,
            // A one-time alarm has nothing to skip.
            pausedUntil: weekdays.isEmpty ? nil : pausedUntil
        )
    }

    /// A barcode mission needs a code to look for, unless any will do.
    var isComplete: Bool { mission != .barcode || acceptsAnyCode || barcode != nil }

    mutating func toggle(_ weekday: Int) {
        if weekdays.remove(weekday) == nil { weekdays.insert(weekday) }
    }
}
