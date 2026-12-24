import Foundation
import Observation

/// The user's light/dark preference. `system` follows the device setting.
public enum AppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var title: LocalizedStringResource {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

/// The single source of preferences. Every change is written through immediately.
@MainActor
@Observable
public final class Preferences {
    /// Persisted: renaming one resets that preference for existing users.
    public enum Key {
        public static let appearance = "appearance"
        public static let sleepGoal = "sleepGoalHours"
        public static let bedtimeReminders = "bedtimeReminders"
        public static let hasOnboarded = "hasOnboarded"
        public static let practiceDifficulty = "practiceDifficulty"
        public static let practiceMission = "practiceMission"
        public static let seaPlace = "seaPlace"
        public static let usesNumberKeys = "usesNumberKeys"
    }

    public static let sleepGoalRange: ClosedRange<Double> = 5...10

    @ObservationIgnored private let defaults: UserDefaults

    public var appearance: AppearanceMode {
        didSet { defaults.set(appearance.rawValue, forKey: Key.appearance) }
    }
    /// Not a key of our own: see `AppLanguage.key`.
    public var language: AppLanguage {
        didSet { language.save(to: defaults) }
    }
    public var sleepGoalHours: Double {
        didSet { defaults.set(sleepGoalHours, forKey: Key.sleepGoal) }
    }
    public var bedtimeReminders: Bool {
        didSet { defaults.set(bedtimeReminders, forKey: Key.bedtimeReminders) }
    }
    public var hasOnboarded: Bool {
        didSet { defaults.set(hasOnboarded, forKey: Key.hasOnboarded) }
    }

    /// The mission of practice runs from Settings.
    public var practiceMission: Mission {
        didSet { defaults.set(practiceMission.rawValue, forKey: Key.practiceMission) }
    }
    /// The level of practice runs from Settings. Alarms have their own.
    public var practiceDifficulty: Difficulty {
        didSet { defaults.set(practiceDifficulty.rawValue, forKey: Key.practiceDifficulty) }
    }

    /// Where Pebble floats: a raw value of the design system's `SeaPlace`.
    public var seaPlace: String {
        didSet { defaults.set(seaPlace, forKey: Key.seaPlace) }
    }
    /// Sums are typed instead of stacked. Remembered, because whoever needs keys needs them every morning.
    public var usesNumberKeys: Bool {
        didSet { defaults.set(usesNumberKeys, forKey: Key.usesNumberKeys) }
    }

    /// - Parameter domain: The name `defaults` are stored under.
    public init(defaults: UserDefaults = .standard, domain: String = Bundle.main.bundleIdentifier ?? "") {
        self.defaults = defaults
        language = AppLanguage(defaults: defaults, domain: domain)
        appearance = defaults.string(forKey: Key.appearance).flatMap(AppearanceMode.init) ?? .system
        let goal = defaults.object(forKey: Key.sleepGoal) == nil ? 8 : defaults.double(forKey: Key.sleepGoal)
        sleepGoalHours = min(max(goal, Self.sleepGoalRange.lowerBound), Self.sleepGoalRange.upperBound)
        bedtimeReminders = defaults.object(forKey: Key.bedtimeReminders) == nil
            || defaults.bool(forKey: Key.bedtimeReminders)
        hasOnboarded = defaults.bool(forKey: Key.hasOnboarded)
        practiceMission = defaults.string(forKey: Key.practiceMission).flatMap(Mission.init) ?? .math
        practiceDifficulty = defaults.string(forKey: Key.practiceDifficulty).flatMap(Difficulty.init) ?? .medium
        seaPlace = defaults.string(forKey: Key.seaPlace) ?? ""
        usesNumberKeys = defaults.bool(forKey: Key.usesNumberKeys)
    }
}
