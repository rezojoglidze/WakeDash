import SwiftUI

/// The WakeDash mark: a sun rising behind a dash.
///
/// The geometry is the same as in `Scripts/generate_icon.swift`, which draws the icon and the launch image.
public struct BrandMark: View {
    public static let launchSize: CGFloat = 112

    let size: CGFloat

    public init(size: CGFloat) { self.size = size }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            HalfSun()
                .fill(LinearGradient(colors: [Palette.Sky.sunTop, Palette.Sky.sunBottom], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.62, height: size * 0.31)
                .offset(x: size * 0.32, y: size * 0.19)
            dash(length: 1).offset(y: size * 0.56)
            dash(length: 0.42).offset(y: size * 0.715)
        }
        .frame(width: size, height: size, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private func dash(length: CGFloat) -> some View {
        Capsule().fill(Palette.Sky.dash).frame(width: size * length, height: size * 0.10)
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
                Palette.Sky.ink.opacity(leaves ? 0 : 1)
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
