import SwiftUI

/// A large button with the shape every Pebble button shares.
public struct SeaButtonStyle: ButtonStyle {
    public enum Role: Sendable {
        /// The one prominent action on a sheet or plain screen.
        case primary
        /// An action that matters, next to the primary one.
        case soft
        /// The prominent action on a dark scene.
        case amber
        /// A quiet action on the sea.
        case sea
        /// The prominent action on a bright scene.
        case light
        /// A quiet action on the sand or in the sky.
        case plain
    }

    @Environment(\.isEnabled) private var isEnabled
    private let role: Role
    private let expands: Bool
    private var padding: CGFloat

    public init(_ role: Role = .primary, expands: Bool = true) {
        self.role = role
        self.expands = expands
        padding = expands ? Spacing.m : Spacing.l
    }

    /// A square one for an icon.
    static func icon(_ role: Role) -> SeaButtonStyle {
        var style = SeaButtonStyle(role, expands: false)
        style.padding = Spacing.m
        return style
    }

    private var colors: (text: Color, fill: Color) {
        switch role {
        case .primary: (Palette.onAccent, Palette.accent)
        case .soft: (Palette.text, Palette.raised)
        case .amber: (Palette.onAmber, Palette.amber)
        case .sea: (Palette.onSea, Palette.inTheSea)
        case .light: (Color(hex: 0x0F3440), .white)
        case .plain: (Palette.text, Palette.canvas)
        }
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(colors.text)
            .padding(.horizontal, padding)
            .frame(maxWidth: expands ? .infinity : nil, minHeight: 56)
            .background(colors.fill, in: .rect(cornerRadius: Radius.control))
            .contentShape(.rect(cornerRadius: Radius.control))
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

/// A text button for ways out and other secondary actions.
public struct QuietButtonStyle: ButtonStyle {
    private let color: Color

    public init(_ color: Color = Palette.textSecondary) { self.color = color }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.callout)
            .multilineTextAlignment(.center)
            .foregroundStyle(color)
            .frame(minWidth: 44, minHeight: 46)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Something under the finger that gives way: stones, shells, choices.
public struct PressableStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

/// A square button with an icon.
public struct IconButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    let role: SeaButtonStyle.Role
    let action: () -> Void

    public init(
        _ title: LocalizedStringKey, systemImage: String, role: SeaButtonStyle.Role = .soft, action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(minWidth: 24)
        }
        .buttonStyle(SeaButtonStyle.icon(role))
        .accessibilityLabel(title)
    }
}

/// Has to be held for a moment, so it can't be answered in your sleep.
///
/// VoiceOver and Switch Control activate it directly: their gestures already take intent.
public struct HoldButton<Label: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHolding = false
    @State private var completions = 0

    let duration: Double
    let action: () -> Void
    let label: Label

    public init(duration: Double = 1, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.duration = duration
        self.action = action
        self.label = label()
    }

    public var body: some View {
        label
            .padding(14)
            .background {
                Circle().stroke(.black.opacity(0.25), lineWidth: 9)
                Circle()
                    .trim(from: 0, to: isHolding ? 1 : 0)
                    .stroke(Palette.amber, style: .init(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(isHolding ? .linear(duration: duration) : .easeOut(duration: 0.2), value: isHolding)
            }
            .scaleEffect(isHolding && !reduceMotion ? 0.95 : 1)
            .animation(Motion.press, value: isHolding)
            .contentShape(.circle)
            .onLongPressGesture(minimumDuration: duration, maximumDistance: 60) {
                finish()
            } onPressingChanged: { isPressing in
                isHolding = isPressing
            }
            .sensoryFeedback(.impact(weight: .light), trigger: isHolding) { _, isHolding in isHolding }
            .sensoryFeedback(.success, trigger: completions)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { finish() }
    }

    private func finish() {
        completions += 1
        action()
    }
}
