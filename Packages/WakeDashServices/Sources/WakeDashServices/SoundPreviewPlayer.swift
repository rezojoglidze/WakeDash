import AVFoundation
import OSLog
import WakeDashCore

/// Lets the user hear a tone before choosing it.
@MainActor
public final class SoundPreviewPlayer: NSObject, SoundPreviewing {
    public var onFinish: (@MainActor () -> Void)?

    private var player: AVAudioPlayer?
    private let bundle: Bundle
    private let soundFile: (AlarmSound) -> String
    private let logger = Logger.wakedash("SoundPreview")

    public init(bundle: Bundle = .main, soundFile: @escaping (AlarmSound) -> String = \.fileName) {
        self.bundle = bundle
        self.soundFile = soundFile
    }

    public func play(_ sound: AlarmSound) {
        player?.stop()
        guard let url = bundle.url(forResource: soundFile(sound), withExtension: nil) else {
            return logger.error("Missing sound file \(self.soundFile(sound))")
        }
        do {
            // Audible with the silent switch on, because the alarm will be too.
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.play()
            self.player = player
        } catch {
            logger.error("Could not preview sound: \(error.localizedDescription)")
        }
    }

    public func stop() {
        guard let player else { return }
        self.player = nil
        player.stop()
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            logger.debug("Could not release the audio session: \(error.localizedDescription)")
        }
    }
}

extension SoundPreviewPlayer: AVAudioPlayerDelegate {
    public nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            stop()
            onFinish?()
        }
    }
}
