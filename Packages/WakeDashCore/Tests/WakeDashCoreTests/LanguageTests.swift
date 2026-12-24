import Foundation
import Testing
import WakeDashTestSupport
@testable import WakeDashCore

@MainActor
struct LanguageTests {
    private func makeDefaults() throws -> (UserDefaults, String) {
        let suite = "wakedash.tests.\(UUID().uuidString)"
        return (try #require(UserDefaults(suiteName: suite)), suite)
    }

    @Test
    func theLanguageIsRemembered() throws {
        let (defaults, suite) = try makeDefaults()
        let first = Preferences(defaults: defaults, domain: suite)
        #expect(first.language == .system, "The languages of the iPhone are not a choice made here")
        first.language = .georgian
        #expect(Preferences(defaults: defaults, domain: suite).language == .georgian)
        first.language = .system
        #expect(Preferences(defaults: defaults, domain: suite).language == .system)
        defaults.removePersistentDomain(forName: suite)
    }

    /// The Settings app writes to the same place, with a region, and in languages WakeDash doesn't speak.
    @Test(arguments: [("ka-GE", AppLanguage.georgian), ("en-US", .english), ("de-DE", .system)])
    func aChoiceInTheSettingsAppIsUnderstood(stored: String, expected: AppLanguage) throws {
        let (defaults, suite) = try makeDefaults()
        defaults.set([stored, "fr-FR"], forKey: AppLanguage.key)
        #expect(Preferences(defaults: defaults, domain: suite).language == expected)
        defaults.removePersistentDomain(forName: suite)
    }

    @Test
    func anotherLanguageKeepsTheClockAndTheWeek() {
        let locale = Locale.speaking("ka")
        #expect(locale.language.languageCode == .georgian)
        #expect(locale.hourCycle == Locale.current.hourCycle)
        #expect(locale.firstDayOfWeek == Locale.current.firstDayOfWeek)
        var calendar = TestEnvironment.calendar
        calendar.firstWeekday = 4
        let speaking = calendar.speaking(locale)
        #expect(speaking.firstWeekday == 4)
        #expect(speaking.timeZone == calendar.timeZone)
        #expect(WeekdayFormatting.fullSymbol(for: 2, calendar: speaking) == "ორშაბათი")
    }

    /// iOS keeps the text of an alert, so the alarm would go on ringing in the old language.
    @Test
    func alarmsAndBackupsAreScheduledAgainInANewLanguage() async {
        let alarm = AlarmItem(hour: 7, weekdays: [2, 3, 4, 5, 6])
        let env = TestEnvironment(alarms: [alarm])
        env.preferences.language = .english
        await env.engine.refresh()
        let before = env.store.ledger[alarm.id]
        await env.engine.refresh()
        #expect(env.store.ledger[alarm.id] == before, "Nothing changed")

        env.preferences.language = .georgian
        await env.engine.refresh()
        let after = env.store.ledger[alarm.id]
        #expect(after?.fingerprint != before?.fingerprint)
        #expect(after?.backupIDs != before?.backupIDs)
        #expect(env.system.scheduled[alarm.id] != nil)
        #expect(env.glances.board?.language == "ka")
    }

    /// A new format would reschedule every alarm of everyone after an update.
    @Test
    func englishAddsNothingToTheFingerprint() async {
        let alarm = AlarmItem(hour: 7)
        let env = TestEnvironment(alarms: [])
        env.preferences.language = .english
        await env.engine.save(alarm)
        #expect(env.store.ledger[alarm.id]?.fingerprint == "7:0 [] \(WakeContext(alarm: alarm).json)")
    }

    @Test
    func aBoardWithoutALanguageCanStillBeRead() throws {
        let old = #"{"rings":[],"sleepGoalHours":8,"place":"bay"}"#
        #expect(try JSONDecoder().decode(WidgetBoard.self, from: Data(old.utf8)).language == nil)
    }
}
