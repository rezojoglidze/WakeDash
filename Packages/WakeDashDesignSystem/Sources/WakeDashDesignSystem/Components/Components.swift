import SwiftUI

/// The one prominent action on a screen.
public struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(Palette.onAccent)
            .padding(.horizontal, Spacing.m)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Palette.accent.opacity(isEnabled ? 1 : 0.4), in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

/// An action that matters, next to the primary one.
public struct SoftButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(Palette.accent)
            .padding(.horizontal, Spacing.m)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Palette.raised, in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.8 : 1)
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
            .multilineTextAlignment(.center)
            .foregroundStyle(Palette.textSecondary)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// A key that reacts under the finger.
public struct KeyButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect(cornerRadius: Radius.control))
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

extension View {
    public func cardBackground(cornerRadius: CGFloat = Radius.card) -> some View {
        background(Palette.card, in: .rect(cornerRadius: cornerRadius))
    }

    /// A surface for controls that sit on the ground of the sky scene.
    public func keySurface(cornerRadius: CGFloat = Radius.control) -> some View {
        background(Palette.card, in: .rect(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(Palette.text.opacity(0.07)))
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
        .foregroundStyle(Palette.textSecondary)
        .padding(.horizontal, Spacing.xs)
        .padding(.vertical, Spacing.xxs)
        .background(Palette.raised, in: .capsule)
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
