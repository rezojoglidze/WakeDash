import ActivityKit
import Foundation

/// What the widgets show: the next rings and what is needed to describe them.
///
/// A widget can't ask the engine. It gets this list ahead and moves on to the next ring by itself.
public struct WidgetBoard: Codable, Equatable, Sendable {
    public struct Ring: Codable, Equatable, Sendable {
        public var alarmID: UUID
        public var date: Date
        public var label: String
        /// Only repeating alarms can be skipped once.
        public var isRepeating: Bool

        public init(alarmID: UUID, date: Date, label: String, isRepeating: Bool) {
            self.alarmID = alarmID
            self.date = date
            self.label = label
            self.isRepeating = isRepeating
        }
    }

    public var rings: [Ring]
    public var sleepGoalHours: Double
    /// Raw value of the design system's `SeaPlace`.
    public var place: String
    /// The code of the language chosen in WakeDash, or `nil` to follow the iPhone. Older versions don't write it.
    public var language: String?

    /// Enough for more than a week without opening the app.
    static let maxRings = 12

    public init(rings: [Ring] = [], sleepGoalHours: Double = 8, place: String = "", language: String? = nil) {
        self.rings = rings
        self.sleepGoalHours = sleepGoalHours
        self.place = place
        self.language = language
    }

    /// The widgets run in a process of their own, which doesn't know what was chosen in the app.
    public var locale: Locale { language.map(Locale.speaking) ?? .app }

    /// - Parameter alarms: Only those that will really ring.
    init(
        alarms: [AlarmItem], sleepGoalHours: Double, place: String, language: AppLanguage, now: Date, calendar: Calendar
    ) {
        let rings = alarms.flatMap { alarm in
            var result: [Ring] = [], date = now
            while result.count < (alarm.isRepeating ? Self.maxRings : 1),
                  let next = alarm.nextFireDate(after: date, calendar: calendar) {
                result.append(Ring(alarmID: alarm.id, date: next, label: alarm.label, isRepeating: alarm.isRepeating))
                date = next
            }
            return result
        }
        self.init(
            rings: Array(rings.sorted { $0.date < $1.date }.prefix(Self.maxRings)),
            sleepGoalHours: sleepGoalHours, place: place,
            language: language == .system ? nil : language.rawValue
        )
    }

    public func next(after date: Date) -> Ring? { rings.first { $0.date > date } }

    public func bedtime(for ring: Ring) -> Date { ring.date.addingTimeInterval(-sleepGoalHours * 3600) }
}

/// The time between two rings, when the alarm was stopped but the mission isn't done.
public struct Drift: Codable, Hashable, Sendable {
    public var ringsAt: Date
    public var label: String
    /// How often it was stopped without the mission. Pebble is further away every time.
    public var stops: Int

    public init(ringsAt: Date, label: String, stops: Int) {
        self.ringsAt = ringsAt
        self.label = label
        self.stops = stops
    }
}

/// The Live Activity between two rings.
public struct DriftAttributes: ActivityAttributes {
    public typealias ContentState = Drift

    /// Raw value of the design system's `SeaPlace`.
    public var place: String

    public init(place: String) { self.place = place }
}

/// Everything that can be seen of WakeDash without opening it.
///
/// None of this may ever get in the way of an alarm: implementations log their failures and go on.
@MainActor
public protocol GlancePublishing: AnyObject {
    func publish(_ board: WidgetBoard)
    /// Shows the time until the next ring, or updates it.
    func show(_ drift: Drift, place: String) async
    func endDrift() async
}

/// Where the app leaves the board for the widgets.
public enum WidgetBoardStore {
    /// Also in the entitlements of the app and the widgets.
    static let group = "group.com.joglika.wakedash"
    static let key = "widgetBoard"

    public static var defaults: UserDefaults? {
        // A suite without its container would be written to but never shared.
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil else { return nil }
        return UserDefaults(suiteName: group)
    }

    public static func load(from defaults: UserDefaults) -> WidgetBoard? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(WidgetBoard.self, from: $0) }
    }

    public static func save(_ board: WidgetBoard, to defaults: UserDefaults) throws {
        defaults.set(try JSONEncoder().encode(board), forKey: key)
    }
}
