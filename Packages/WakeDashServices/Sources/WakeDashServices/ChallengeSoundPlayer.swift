import AVFoundation
import OSLog
import UIKit
import WakeDashCore

/// Plays the alarm tone on a loop while the challenge is open, fading in gently so you are not jolted
/// awake. Calls and trips to the Home Screen pause it; it picks up again by itself.
@MainActor
public final class ChallengeSoundPlayer: ChallengeSoundPlaying {
    private var player: AVAudioPlayer?
    private var token: UUID?
    private var observers: [Task<Void, Never>] = []
    private let bundle: Bundle
    private let soundFile: (AlarmSound) -> String
    private let logger = Logger.wakedash("Sound")

    public init(bundle: Bundle = .main, soundFile: @escaping (AlarmSound) -> String = \.fileName) {
        self.bundle = bundle
        self.soundFile = soundFile
    }

    public func start(_ sound: AlarmSound) -> UUID {
        let token = UUID()
        self.token = token
        player?.stop()
        player = nil
        guard let url = bundle.url(forResource: soundFile(sound), withExtension: nil) else {
            logger.error("Missing sound file \(self.soundFile(sound))")
            return token
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.volume = 0.3
            player.play()
            player.setVolume(1, fadeDuration: 20)
            self.player = player
        } catch {
            logger.error("Could not start sound: \(error.localizedDescription)")
        }
        observeInterruptions()
        return token
    }

    public func ease() {
        guard let player else { return }
        player.volume = 0.35
        player.setVolume(1, fadeDuration: 12)
    }

    public func stop(_ token: UUID) {
        guard token == self.token else { return }
        self.token = nil
        observers.forEach { $0.cancel() }
        observers = []
        player?.stop()
        player = nil
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            logger.debug("Could not release the audio session: \(error.localizedDescription)")
        }
    }

    private func observeInterruptions() {
        observers.forEach { $0.cancel() }
        observers = [AVAudioSession.interruptionNotification, UIApplication.didBecomeActiveNotification].map { name in
            Task { [weak self] in
                for await _ in NotificationCenter.default.notifications(named: name).map({ _ in () }) {
                    self?.resume()
                }
            }
        }
    }

    /// Fails harmlessly while an interruption is still going on; its end sends another notification.
    private func resume() {
        guard let player, !player.isPlaying else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            player.play()
        } catch {
            logger.debug("Could not resume sound yet: \(error.localizedDescription)")
        }
    }
}
