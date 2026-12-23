import SwiftUI

/// WakeDash's signature scene. The horizon is a dash: it runs across the screen as you make progress, and
/// the sun rises behind it.
///
/// Nothing animates by itself, so a resting scene costs nothing to keep on screen.
@Animatable
public struct SkyScene: View {
    /// From deep night (0) to sunrise (1).
    var sunrise: Double
    /// How much of the horizon the dash has covered, 0 to 1.
    var dash: Double
    /// Where the horizon sits, as a fraction of the height.
    var horizon: Double
    @AnimatableIgnored var sunDiameter: CGFloat

    public init(sunrise: Double, dash: Double, horizon: Double = 0.5, sunDiameter: CGFloat = 150) {
        self.sunrise = min(max(sunrise, 0), 1)
        self.dash = min(max(dash, 0), 1)
        self.horizon = horizon
        self.sunDiameter = sunDiameter
    }

    private var dashHeight: CGFloat { max(sunDiameter * 0.06, 4) }
    private static let margin: CGFloat = 24

    public var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let line = size.height * horizon
            let track = max(size.width - Self.margin * 2, 0)
            ZStack(alignment: .topLeading) {
                sky
                Stars(horizon: horizon).opacity(1 - sunrise * 0.9)
                sun.position(x: size.width / 2, y: line + sunDiameter * (0.62 - 0.98 * sunrise))
                Palette.Sky.ink
                    .frame(height: max(size.height - line, 0))
                    .offset(y: line)
                Capsule()
                    .fill(Palette.Sky.dash.opacity(0.16))
                    .frame(width: track, height: dashHeight)
                    .offset(x: Self.margin, y: line - dashHeight / 2)
                Capsule()
                    .fill(Palette.Sky.dash)
                    .frame(width: max(track * dash, dashHeight), height: dashHeight)
                    .shadow(color: Palette.Sky.sunTop.opacity(0.6 * sunrise), radius: 10)
                    .offset(x: Self.margin, y: line - dashHeight / 2)
            }
        }
        .accessibilityHidden(true)
    }

    private var sky: some View {
        LinearGradient(
            stops: [
                .init(color: Palette.Sky.nightZenith.mix(with: Palette.Sky.dawnZenith, by: sunrise), location: 0),
                .init(color: Palette.Sky.nightHorizon.mix(with: Palette.Sky.dawnMiddle, by: sunrise), location: horizon * 0.66),
                .init(color: Palette.Sky.nightHorizon.mix(with: Palette.Sky.dawnHorizon, by: sunrise), location: horizon),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var sun: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [Palette.Sky.sunBottom.opacity(0.5), Palette.Sky.sunBottom.opacity(0)],
                    center: .center, startRadius: 0, endRadius: sunDiameter * 1.5
                ))
                .frame(width: sunDiameter * 3, height: sunDiameter * 3)
                .opacity(0.3 + 0.7 * sunrise)
            Circle()
                .fill(LinearGradient(colors: [Palette.Sky.sunTop, Palette.Sky.sunBottom], startPoint: .top, endPoint: .center))
                .frame(width: sunDiameter, height: sunDiameter)
        }
    }
}

private struct Stars: View {
    let horizon: Double

    var body: some View {
        Canvas { context, size in
            // A fixed low-discrepancy sequence: the same sky every time, evenly scattered.
            for index in 1...70 {
                let x = (Double(index) * 0.754_877_666).truncatingRemainder(dividingBy: 1)
                let y = (Double(index) * 0.569_840_291).truncatingRemainder(dividingBy: 1)
                let radius = index.isMultiple(of: 9) ? 1.3 : 0.7
                let rect = CGRect(x: x * size.width, y: y * size.height * horizon, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity((1 - y) * 0.8)))
            }
        }
    }
}
