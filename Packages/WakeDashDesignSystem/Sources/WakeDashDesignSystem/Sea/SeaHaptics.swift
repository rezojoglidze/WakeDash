import CoreHaptics
import OSLog

/// Touch that belongs to a movement, drawn on the same timeline as the picture.
///
/// Simple taps use `sensoryFeedback`. This is for the ones that last as long as what you see.
@MainActor
public final class SeaHaptics {
    public enum Moment: Sendable {
        /// Something heavy goes down and fades.
        case sink
        /// Something light pops up.
        case rise
        /// A wheel comes to rest.
        case land
        /// A long pull, and a tap when Pebble arrives.
        case pull
        /// Two rising taps and a splash.
        case roll
    }

    private var engine: CHHapticEngine?
    private let logger = Logger(subsystem: "com.joglika.wakedash", category: "Haptics")

    public init() {}

    public func play(_ moment: Moment) {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            if engine == nil {
                let engine = try CHHapticEngine()
                engine.isAutoShutdownEnabled = true
                // Without this the audio session would be interrupted, and with it the alarm tone.
                engine.playsHapticsOnly = true
                self.engine = engine
            }
            try engine?.start()
            try engine?.makePlayer(with: try pattern(for: moment)).start(atTime: CHHapticTimeImmediate)
        } catch {
            // Never worth bothering anyone with, but worth knowing about.
            logger.error("Could not play a haptic: \(error.localizedDescription)")
            engine = nil
        }
    }

    private func pattern(for moment: Moment) throws -> CHHapticPattern {
        switch moment {
        case .sink:
            try CHHapticPattern(
                events: [event(at: 0, lasting: 1.1, intensity: 0.75, sharpness: 0.1)],
                parameterCurves: [curve([(0, 0.6), (0.3, 1), (1.1, 0)])]
            )
        case .rise:
            try CHHapticPattern(
                events: [tap(at: 0.18, intensity: 0.45, sharpness: 0.5), tap(at: 0.42, intensity: 0.7, sharpness: 0.6)],
                parameters: []
            )
        case .land:
            try CHHapticPattern(events: [tap(at: 0, intensity: 0.6, sharpness: 0.25)], parameters: [])
        case .pull:
            try CHHapticPattern(
                events: [
                    event(at: 0, lasting: 0.5, intensity: 0.6, sharpness: 0.3),
                    tap(at: 0.56, intensity: 0.9, sharpness: 0.4),
                ],
                parameterCurves: [curve([(0, 0.2), (0.45, 1), (0.5, 0.4)])]
            )
        case .roll:
            try CHHapticPattern(
                events: [
                    tap(at: 0.2, intensity: 0.5, sharpness: 0.4), tap(at: 0.5, intensity: 0.75, sharpness: 0.6),
                    tap(at: 1.24, intensity: 1, sharpness: 0.3),
                    event(at: 1.26, lasting: 0.45, intensity: 0.55, sharpness: 0.7),
                ],
                parameters: []
            )
        }
    }

    private func tap(at time: TimeInterval, intensity: Float, sharpness: Float) -> CHHapticEvent {
        CHHapticEvent(eventType: .hapticTransient, parameters: feel(intensity, sharpness), relativeTime: time)
    }

    private func event(at time: TimeInterval, lasting duration: TimeInterval, intensity: Float, sharpness: Float) -> CHHapticEvent {
        CHHapticEvent(eventType: .hapticContinuous, parameters: feel(intensity, sharpness), relativeTime: time, duration: duration)
    }

    private func feel(_ intensity: Float, _ sharpness: Float) -> [CHHapticEventParameter] {
        [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
        ]
    }

    private func curve(_ points: [(TimeInterval, Float)]) -> CHHapticParameterCurve {
        CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: points.map { CHHapticParameterCurve.ControlPoint(relativeTime: $0.0, value: $0.1) },
            relativeTime: 0
        )
    }
}
