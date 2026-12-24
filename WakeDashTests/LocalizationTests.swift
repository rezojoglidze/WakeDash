import Foundation
import Testing
import WakeDashCore
@testable import WakeDash

/// The catalog as it is built into the app. `Scripts/strings.py --check` compares it with the code.
struct LocalizationTests {
    private func table(_ language: String) throws -> [String: String] {
        let url = try #require(Bundle.main.url(
            forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: language
        ))
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    @Test
    func theAppSpeaksEveryLanguageItOffers() throws {
        for language in AppLanguage.allCases where language != .system {
            #expect(Bundle.main.localizations.contains(language.rawValue))
            #expect(try !table(language.rawValue).values.contains(""))
        }
    }

    @Test(arguments: [("en", "1 sum", "3 sums"), ("ka", "1 მაგალითი", "3 მაგალითი")])
    func numbersAgreeWithTheirNouns(language: String, one: String, many: String) {
        let locale = Locale.speaking(language)
        #expect(String(app: "\(1) sums", locale: locale) == one)
        #expect(String(app: "\(3) sums", locale: locale) == many)
    }

    /// Whatever language the app was launched in.
    @Test
    func aTextFollowsTheLanguageItIsAskedFor() {
        #expect(String(app: "Still up?", locale: .speaking("ka")) == "ისევ ფეხზე ხარ?")
        #expect(String(app: "Still up?", locale: .speaking("en")) == "Still up?")
        #expect(String(app: Mission.memory.title, locale: .speaking("ka")) == "მარგალიტები")
        #expect(String(app: "\(8) of \(12)", locale: .speaking("ka")) == "12-დან 8", "The order of the numbers changes")
    }

    @Test
    func iOSAsksForPermissionInGeorgian() throws {
        let url = try #require(Bundle.main.url(
            forResource: "InfoPlist", withExtension: "strings", subdirectory: nil, localization: "ka"
        ))
        let texts = try #require(NSDictionary(contentsOf: url) as? [String: String])
        #expect(texts["NSAlarmKitUsageDescription"]?.isEmpty == false)
        #expect(texts["NSCameraUsageDescription"]?.isEmpty == false)
    }

    /// Without the file iOS would ring with its own sound.
    @Test
    func simulatorsHaveASilentAlarm() {
        #expect(Bundle.main.url(forResource: "silence.wav", withExtension: nil) != nil)
    }
}
