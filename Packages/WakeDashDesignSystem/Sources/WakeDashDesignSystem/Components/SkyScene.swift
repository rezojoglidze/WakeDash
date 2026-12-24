import SwiftUI

/// WakeDash's signature scene. The horizon is a dash: it runs across the screen as you make progress, and
/// the sun rises behind it.
///
/// By default it follows the color scheme: a soft morning in light mode, dusk in dark mode. Nothing animates
/// by itself, so a resting scene costs nothing to keep on screen.
public struct SkyScene: View {
    @Environment(\.colorScheme) private var colorScheme

    private let sunrise: Double
    private let dash: Double
    private let horizon: Double
    private let sunDiameter: CGFloat
    private let daylight: Double?

    /// - Parameters:
    ///   - sunrise: From below the horizon (0) to risen (1).
    ///   - dash: How much of the horizon the dash has covered, 0 to 1.
    ///   - horizon: Where the horizon sits, as a fraction of the height.
    ///   - daylight: Dusk (0) or morning (1), instead of following the color scheme.
    public init(
        sunrise: Double, dash: Double, horizon: Double = 0.5, sunDiameter: CGFloat = 150, daylight: Double? = nil
    ) {
        self.sunrise = min(max(sunrise, 0), 1)
        self.dash = min(max(dash, 0), 1)
        self.horizon = horizon
        self.sunDiameter = sunDiameter
        self.daylight = daylight
    }

    public var body: some View {
        SkyCanvas(
            sunrise: sunrise, dash: dash, horizon: horizon,
            daylight: daylight ?? (colorScheme == .light ? 1 : 0), sunDiameter: sunDiameter
        )
        .accessibilityHidden(true)
    }
}

@Animatable
private struct SkyCanvas: View {
    var sunrise: Double
    var dash: Double
    var horizon: Double
    var daylight: Double
    @AnimatableIgnored var sunDiameter: CGFloat

    private static let margin: CGFloat = 24
    private var dashHeight: CGFloat { max(sunDiameter * 0.05, 4) }

    /// The color between dusk and morning.
    private func blend(_ color: (Palette.Sky) -> Color) -> Color {
        color(.dusk).mix(with: color(.morning), by: daylight)
    }

    private func sky(_ stop: (Palette.Sky) -> (from: Color, to: Color)) -> Color {
        blend { stop($0).from.mix(with: stop($0).to, by: sunrise) }
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let line = size.height * horizon
            let track = max(size.width - Self.margin * 2, 0)
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    stops: [
                        .init(color: sky(\.zenith), location: 0),
                        .init(color: sky(\.middle), location: horizon * 0.62),
                        .init(color: sky(\.horizon), location: horizon),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                sun.position(x: size.width / 2, y: line + sunDiameter * (0.62 - 0.98 * sunrise))
                blend(\.ground)
                    .frame(height: max(size.height - line, 0))
                    .offset(y: line)
                Capsule()
                    .fill(blend(\.dash).opacity(0.2))
                    .frame(width: track, height: dashHeight)
                    .offset(x: Self.margin, y: line - dashHeight / 2)
                Capsule()
                    .fill(blend(\.dash))
                    .frame(width: max(track * dash, dashHeight), height: dashHeight)
                    .offset(x: Self.margin, y: line - dashHeight / 2)
            }
        }
    }

    private var sun: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [blend(\.sunBottom).opacity(0.38), blend(\.sunBottom).opacity(0)],
                    center: .center, startRadius: sunDiameter * 0.3, endRadius: sunDiameter * 1.4
                ))
                .frame(width: sunDiameter * 2.8, height: sunDiameter * 2.8)
                .opacity(0.35 + 0.65 * sunrise)
            Circle()
                .fill(LinearGradient(
                    colors: [blend(\.sunTop), blend(\.sunBottom)], startPoint: .top, endPoint: .bottom
                ))
                .frame(width: sunDiameter, height: sunDiameter)
        }
    }
}
