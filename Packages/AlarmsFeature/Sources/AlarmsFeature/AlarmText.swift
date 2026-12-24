import Foundation
import WakeDashCore

/// How alarms are described in this feature.
enum AlarmText {
    /// "3 sums", "4 rounds of pearls", "Toothpaste dive"
    static func mission(_ alarm: AlarmItem) -> String {
        switch alarm.mission {
        case .math:
            return alarm.problemCount == 1 ? String(localized: "1 sum") : String(localized: "\(alarm.problemCount) sums")
        case .memory:
            return alarm.problemCount == 1
                ? String(localized: "1 round of pearls") : String(localized: "\(alarm.problemCount) rounds of pearls")
        case .barcode:
            if alarm.acceptsAnyCode { return String(localized: "Any barcode") }
            guard let name = alarm.barcode?.name, !name.isEmpty else { return String(localized: "Your barcode") }
            return String(localized: "\(name) dive")
        }
    }

    /// "Gym, weekdays. 3 sums to stop it."
    static func sentence(_ alarm: AlarmItem) -> String {
        let days = WeekdayFormatting.summary(for: alarm.weekdays)
        let name = alarm.label.isEmpty ? days : "\(alarm.label), \(days.sentenceMiddle)"
        return String(localized: "\(name). \(mission(alarm)) to stop it.")
    }

    /// The second line of a row.
    static func detail(_ alarm: AlarmItem) -> String {
        let mission = mission(alarm)
        return alarm.label.isEmpty ? mission : "\(mission), \(WeekdayFormatting.summary(for: alarm.weekdays).sentenceMiddle)"
    }
}

private extension String {
    /// "Every day" becomes "every day" inside a sentence, but "Mon, Wed" and "Monday" stay as they are.
    var sentenceMiddle: String {
        let phrases = [[], Array(1...7), Array(2...6), [1, 7]].map { WeekdayFormatting.summary(for: $0) }
        return phrases.contains(self) ? prefix(1).lowercased() + dropFirst() : self
    }
}
