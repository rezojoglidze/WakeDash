import Foundation
import QuartzCore

/// The looping tone played while a real mission is on screen.
@MainActor
public protocol ChallengeSoundPlaying: AnyObject {
    /// Starts the tone and returns a token for stopping exactly this playback, so a screen that is
    /// going away can't silence the one that replaced it.
    func start(_ sound: AlarmSound) -> UUID
    /// Briefly ducks the volume, as a reward for a correct answer.
    func ease()
    func stop(_ token: UUID)
}

public enum CameraPermission: Equatable, Sendable {
    case notDetermined
    case denied
    case authorized
}

/// The camera, as far as reading codes goes.
@MainActor
public protocol BarcodeScanning: AnyObject {
    var permission: CameraPermission { get }
    func requestPermission() async -> CameraPermission
    /// Shows what the camera sees. `nil` until `start()` has succeeded.
    var previewLayer: CALayer? { get }
    var hasTorch: Bool { get }
    func setTorch(_ isOn: Bool)
    /// Starts the camera. Throws when there is none, or another app is using it.
    func start() async throws -> AsyncStream<String>
    func stop()
}

/// Plays tones in the sound picker.
@MainActor
public protocol SoundPreviewing: AnyObject {
    /// Called when a tone has played to its end.
    var onFinish: (@MainActor () -> Void)? { get set }
    func play(_ sound: AlarmSound)
    func stop()
}
