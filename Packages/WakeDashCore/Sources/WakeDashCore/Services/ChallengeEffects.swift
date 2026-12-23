import Foundation

/// The looping tone played while a real challenge is on screen.
@MainActor
public protocol ChallengeSoundPlaying: AnyObject {
    /// Starts the tone and returns a token for stopping exactly this playback, so a screen that is
    /// going away can't silence the one that replaced it.
    func start(_ sound: AlarmSound) -> UUID
    /// Briefly ducks the volume, as a reward for a correct answer.
    func ease()
    func stop(_ token: UUID)
}
