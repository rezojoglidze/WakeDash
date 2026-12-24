import Foundation

/// The otters holding on to each other: Pebble, and one more for every morning the user got up.
///
/// It only ever grows. A streak would punish weekends and holidays, and losing one is a reason to give up.
public enum Raft {
    /// The bay is reached with this many otters, and then again with every further one of these steps.
    public static let step = 15

    public static func size(records: [WakeRecord], calendar: Calendar = .current) -> Int {
        1 + Set(records.wakeUps.map { calendar.startOfDay(for: $0.date) }).count
    }

    /// How many are missing until the next bay.
    public static func missing(size: Int) -> Int { step - size % step }
}
