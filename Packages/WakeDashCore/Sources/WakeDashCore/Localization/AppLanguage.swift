import Foundation

/// The language WakeDash speaks. `system` follows the iPhone.
///
/// Raw values are language codes, as iOS stores them.
public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system
    case english = "en"
    case georgian = "ka"

    public var id: String { rawValue }

    /// Languages are called what their speakers call them, so that everyone finds their own.
    public var title: LocalizedStringResource {
        switch self {
        case .system: "System Default"
        case .english: "English"
        case .georgian: "ქართული"
        }
    }

    /// Where iOS keeps the language of a single app, also when it is chosen in the Settings app. Using the same
    /// place means there is one answer, and everything drawn by iOS follows it from the next launch on.
    static let key = "AppleLanguages"

    /// - Parameter domain: Without it the languages of the whole iPhone would be found too.
    init(defaults: UserDefaults, domain: String) {
        let stored = defaults.persistentDomain(forName: domain)?[Self.key] as? [String]
        let code = stored?.first.flatMap { Locale(identifier: $0).language.languageCode?.identifier }
        self = code.flatMap(AppLanguage.init) ?? .system
    }

    func save(to defaults: UserDefaults) {
        if self == .system {
            defaults.removeObject(forKey: Self.key)
        } else {
            defaults.set([rawValue], forKey: Self.key)
        }
    }

    /// The language that is really spoken: with `system`, the first one of the iPhone that WakeDash knows.
    public var code: String {
        guard self == .system else { return rawValue }
        return Bundle.preferredLocalizations(from: Self.allCases.dropFirst().map(\.rawValue), forPreferences: Locale.preferredLanguages)
            .first ?? Self.english.rawValue
    }

    public var locale: Locale { .speaking(code) }
}

extension Locale {
    /// The language chosen in Settings, with the region and the clock of the iPhone.
    ///
    /// iOS fixes `Locale.current` when an app is launched. Every text and date that isn't resolved by a SwiftUI
    /// `Text` has to ask for this one, or it stays in the old language until the next launch.
    public static var app: Locale { AppLanguage.system.locale }

    public static func speaking(_ code: String) -> Locale {
        let current = Locale.current
        // As it is, because it knows more about the user's settings than its parts.
        guard current.language.languageCode?.identifier != code else { return current }
        var parts = Locale.Components(locale: current)
        parts.languageComponents = Locale.Language.Components(languageCode: Locale.LanguageCode(code))
        parts.hourCycle = current.hourCycle
        parts.firstDayOfWeek = current.firstDayOfWeek
        return Locale(components: parts)
    }
}

extension Calendar {
    /// The user's calendar with the names of days and months in the app's language.
    public static var app: Calendar { .current.speaking(.app) }

    public func speaking(_ locale: Locale) -> Calendar {
        var calendar = self
        calendar.locale = locale
        // Setting a locale brings its own first day of the week along.
        calendar.firstWeekday = firstWeekday
        return calendar
    }
}

extension String {
    /// A text from the catalog in the app's language. `String(localized:)` would use the language of the launch.
    public init(app text: LocalizedStringResource, locale: Locale = .app) {
        var text = text
        text.locale = locale
        self.init(localized: text)
    }
}
