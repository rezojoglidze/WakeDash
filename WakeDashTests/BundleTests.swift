import AVFoundation
import Foundation
import Testing
import WakeDashCore
@testable import WakeDash

/// Things AlarmKit and the App Store look for in the app bundle itself, not in a package.
struct BundleTests {
    @Test(arguments: AlarmSound.allCases)
    func everySoundIsInTheMainBundleAndPlayable(sound: AlarmSound) throws {
        let url = try #require(Bundle.main.url(forResource: sound.fileName, withExtension: nil))
        // iOS replaces longer notification-style sounds with the default one.
        let duration = try AVAudioPlayer(contentsOf: url).duration
        #expect(duration < 30)
        #expect(duration > 25, "A custom sound may play only once, so it has to last")
    }

    @Test
    func requiredDeclarationsArePresent() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") != nil)
        #expect(Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil)
        #expect(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy") != nil)
    }

    @Test
    func intentsCarryTheirContext() {
        let context = WakeContext(alarm: AlarmItem(label: "Gym"))
        #expect(WakeContext(json: StopGuardIntent(context: context).contextJSON) == context)
        #expect(WakeContext(json: OpenChallengeIntent(context: context).contextJSON) == context)
    }
}
