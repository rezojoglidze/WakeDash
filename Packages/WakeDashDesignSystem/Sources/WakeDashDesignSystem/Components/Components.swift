import SwiftUI

/// The one prominent action on a screen.
public struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Palette.onAccent)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Palette.accent.opacity(isEnabled ? 1 : 0.4), in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

/// A quiet text button for secondary actions.
public struct SecondaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// A glass key that reacts under the finger. Used by the number pad and the answer choices.
public struct KeyButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect(cornerRadius: Radius.control))
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .brightness(configuration.isPressed ? 0.12 : 0)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

extension View {
    public func cardBackground(cornerRadius: CGFloat = Radius.card) -> some View {
        background(Palette.card, in: .rect(cornerRadius: cornerRadius))
    }

    /// A translucent surface for controls that sit on the sky scene.
    public func skySurface(cornerRadius: CGFloat = Radius.control) -> some View {
        background(.white.opacity(0.10), in: .rect(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.white.opacity(0.10)))
    }
}

public struct Chip: View {
    let text: Text
    let systemImage: String

    public init(_ text: Text, systemImage: String) {
        self.text = text
        self.systemImage = systemImage
    }

    public var body: some View {
        HStack(spacing: Spacing.xxs) {
            Image(systemName: systemImage).imageScale(.small)
            text
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, Spacing.xs)
        .padding(.vertical, Spacing.xxs)
        .background(.secondary.opacity(0.12), in: .capsule)
    }
}

/// A horizontal shake driven by an incrementing counter.
public struct ShakeEffect: GeometryEffect {
    public var animatableData: CGFloat

    public init(count: Int) { animatableData = CGFloat(count) }

    public func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(animatableData * .pi * 4), y: 0))
    }
}

/// Fills the screen when there is room and scrolls when large text needs more.
public struct FittingScroll<Content: View>: View {
    @ViewBuilder let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content.frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}
