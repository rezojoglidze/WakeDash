import SwiftUI

/// A large on-screen number pad. Not the system keyboard, so the keys stay big enough to hit while half
/// asleep, and nothing can be autocorrected or pasted.
public struct NumberPad: View {
    let canSubmit: Bool
    let onDigit: (Int) -> Void
    let onDelete: () -> Void
    let onSubmit: () -> Void

    public init(
        canSubmit: Bool,
        onDigit: @escaping (Int) -> Void,
        onDelete: @escaping () -> Void,
        onSubmit: @escaping () -> Void
    ) {
        self.canSubmit = canSubmit
        self.onDigit = onDigit
        self.onDelete = onDelete
        self.onSubmit = onSubmit
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    public var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(1...9, id: \.self) { key($0) }
            Button(action: onDelete) {
                Image(systemName: "delete.left")
                    .font(.title2)
                    .foregroundStyle(Palette.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 58)
            }
            .accessibilityLabel("Delete")
            key(0)
            Button(action: onSubmit) {
                Image(systemName: "checkmark")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(canSubmit ? Palette.onAccent : Palette.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .background(
                        canSubmit ? AnyShapeStyle(Palette.accent) : AnyShapeStyle(Palette.raised.opacity(0.6)),
                        in: .rect(cornerRadius: Radius.control)
                    )
            }
            .disabled(!canSubmit)
            .accessibilityLabel("Submit answer")
        }
        .buttonStyle(KeyButtonStyle())
    }

    private func key(_ digit: Int) -> some View {
        Button { onDigit(digit) } label: {
            Text(digit, format: .number)
                .font(.title.weight(.regular))
                .foregroundStyle(Palette.text)
                .frame(maxWidth: .infinity, minHeight: 58)
                .keySurface()
        }
    }
}
