import SwiftUI

/// Still water, for small pictures. The living sea is drawn by `SeaScene`.
public struct WaterShape: Shape {
    /// How much of the height is filled.
    var level: CGFloat
    let wavelength: CGFloat
    let amplitude: CGFloat

    public init(level: CGFloat = 1, wavelength: CGFloat = 80, amplitude: CGFloat = 7) {
        self.level = level
        self.wavelength = wavelength
        self.amplitude = amplitude
    }

    public var animatableData: CGFloat {
        get { level }
        set { level = newValue }
    }

    public func path(in rect: CGRect) -> Path {
        Path { path in
            let surface = rect.maxY - (rect.height - amplitude) * level
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            for x in stride(from: CGFloat(0), through: rect.width + 3, by: 3) {
                path.addLine(to: CGPoint(x: rect.minX + x, y: surface + sin(x / wavelength * 2 * .pi) * amplitude))
            }
            path.addLine(to: CGPoint(x: rect.maxX + 3, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// A day of the week as a column of water: high tide when the alarm rings, low tide when it is skipped.
public struct TideColumn: View {
    public enum Tide: Sendable {
        case high
        case low
        case none
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.seaPlace) private var place
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let tide: Tide
    let label: String

    public init(_ tide: Tide, label: String) {
        self.tide = tide
        self.label = label
    }

    public var body: some View {
        let colors = place.swatch(isDark: colorScheme == .dark)
        ZStack(alignment: .bottom) {
            tide == .none ? Palette.raised : colors.sky
            Circle()
                .fill(Color(hex: 0xFF9A5C))
                .frame(width: 22, height: 22)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 32)
                .opacity(tide == .none ? 0 : 1)
            WaterShape(level: level, wavelength: 23, amplitude: 4)
                .fill(water(colors))
            Text(label)
                .font(Typography.headline)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .foregroundStyle(tide == .high ? Palette.onSea : Palette.text)
                .padding(.bottom, 14)
        }
        .frame(maxWidth: .infinity)
        .clipShape(.capsule)
        .animation(Motion.respecting(reduceMotion, Motion.rise), value: tide)
    }

    private var level: CGFloat {
        switch tide {
        case .high: 0.62
        case .low: 0.42
        case .none: 0.2
        }
    }

    private func water(_ colors: SeaSwatch) -> Color {
        switch tide {
        case .high: colors.sea
        case .low: Color(hex: colorScheme == .dark ? 0x2F5C78 : 0x8FBFD6)
        case .none: Palette.rule
        }
    }
}
