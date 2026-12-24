import SwiftUI

/// A flat stone from the beach.
public struct StoneShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        return Path { path in
            path.move(to: point(0.01, 0.6))
            path.addCurve(to: point(0.5, 0.02), control1: point(0, 0.2), control2: point(0.25, 0.02))
            path.addCurve(to: point(0.99, 0.62), control1: point(0.82, 0.02), control2: point(1, 0.24))
            path.addCurve(to: point(0.46, 0.98), control1: point(0.98, 0.92), control2: point(0.75, 0.98))
            path.addCurve(to: point(0.01, 0.6), control1: point(0.2, 0.98), control2: point(0.02, 0.9))
        }
    }
}

public enum StoneColor: Int, CaseIterable, Sendable {
    case gold
    case coral
    case slate

    public var color: Color {
        switch self {
        case .gold: Color(hex: 0xFFD27A)
        case .coral: Color(hex: 0xFF9A78)
        case .slate: Color(hex: 0xA9C3CB)
        }
    }

    /// A color for the item at `index`, so neighbors differ.
    public static func at(_ index: Int) -> StoneColor { allCases[index % allCases.count] }
}

/// A stone with something written on it.
public struct Stone<Content: View>: View {
    let color: StoneColor
    let content: Content

    public init(_ color: StoneColor, @ViewBuilder content: () -> Content) {
        self.color = color
        self.content = content()
    }

    public var body: some View {
        content
            .foregroundStyle(Palette.onAmber)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                StoneShape().fill(color.color)
                    .overlay {
                        GeometryReader { proxy in
                            Capsule()
                                .fill(.white.opacity(0.55))
                                .frame(width: proxy.size.width * 0.32, height: max(proxy.size.height * 0.07, 2.5))
                                .rotationEffect(.degrees(-7))
                                .offset(x: proxy.size.width * 0.2, y: proxy.size.height * 0.17)
                        }
                    }
            }
    }
}

/// Number keys made of stones: the alternative to stacking them. Large enough to hit while half asleep.
public struct StoneKeys: View {
    let canSubmit: Bool
    let submitTitle: LocalizedStringKey
    let submitLabel: LocalizedStringKey
    let onDigit: (Int) -> Void
    let onDelete: () -> Void
    let onSubmit: () -> Void

    public init(
        canSubmit: Bool, submitTitle: LocalizedStringKey = "Give", submitLabel: LocalizedStringKey = "Submit answer",
        onDigit: @escaping (Int) -> Void, onDelete: @escaping () -> Void, onSubmit: @escaping () -> Void
    ) {
        self.canSubmit = canSubmit
        self.submitTitle = submitTitle
        self.submitLabel = submitLabel
        self.onDigit = onDigit
        self.onDelete = onDelete
        self.onSubmit = onSubmit
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    public var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(1...9, id: \.self) { key($0) }
            Button(action: onDelete) {
                Image(systemName: "delete.left").font(.title2).frame(minHeight: 44)
            }
            .buttonStyle(SeaButtonStyle(.sea))
            .accessibilityLabel("Delete")
            key(0)
            Button(submitTitle, action: onSubmit)
                .buttonStyle(SeaButtonStyle(.amber))
                .disabled(!canSubmit)
                .accessibilityLabel(submitLabel)
        }
    }

    private func key(_ digit: Int) -> some View {
        Button { onDigit(digit) } label: {
            Stone(.at(digit * 2 + digit / 3)) {
                Text(digit, format: .number).font(Typography.text(32, .semibold, relativeTo: .title))
            }
            .frame(maxWidth: 108)
            .frame(height: 70)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
    }
}
