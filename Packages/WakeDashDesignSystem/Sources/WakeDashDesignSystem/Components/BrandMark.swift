import SwiftUI

/// The WakeDash mark: a sun rising behind a dash.
///
/// The geometry is the same as in `Scripts/generate_icon.swift`, which draws the icon and the launch image.
public struct BrandMark: View {
    @Environment(\.colorScheme) private var colorScheme

    public static let launchSize: CGFloat = 112

    let size: CGFloat

    public init(size: CGFloat) { self.size = size }

    private var sun: [Color] {
        colorScheme == .dark
            ? [Palette.Sky.dusk.sunTop, Palette.Sky.dusk.sunBottom]
            : [Color(red: 0.976, green: 0.780, blue: 0.545), Color(red: 0.914, green: 0.573, blue: 0.353)]
    }

    private var dash: Color {
        colorScheme == .dark ? Palette.Sky.dusk.dash : Color(red: 0.357, green: 0.2, blue: 0.141)
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            HalfSun()
                .fill(LinearGradient(colors: sun, startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.62, height: size * 0.31)
                .offset(x: size * 0.32, y: size * 0.19)
            Capsule().fill(dash).frame(width: size, height: size * 0.10).offset(y: size * 0.56)
            Capsule().fill(dash).frame(width: size * 0.42, height: size * 0.10).offset(y: size * 0.715)
        }
        .frame(width: size, height: size, alignment: .topLeading)
        .accessibilityHidden(true)
    }
}

private struct HalfSun: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addArc(
                center: CGPoint(x: rect.midX, y: rect.maxY), radius: rect.width / 2,
                startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false
            )
            path.closeSubpath()
        }
    }
}

/// Picks up exactly where the static launch screen ends, then dashes off to reveal the app.
/// It never blocks touches or delays anything underneath.
public struct LaunchReveal: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var leaves = false
    @State private var isDone = false

    public init() {}

    public var body: some View {
        if !isDone {
            ZStack {
                Palette.canvas.opacity(leaves ? 0 : 1)
                BrandMark(size: BrandMark.launchSize)
                    .offset(x: leaves && !reduceMotion ? 140 : 0)
                    .opacity(leaves ? 0 : 1)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.easeIn(duration: 0.38).delay(0.12)) {
                    leaves = true
                } completion: {
                    isDone = true
                }
            }
        }
    }
}
