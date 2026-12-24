import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// An alarm in the water, on a float that gives way under the finger: that is what says it can be opened.
/// Switched off, it lies deeper, smaller and without a shadow.
struct AlarmRow: View {
    let alarm: AlarmItem
    let model: AlarmsViewModel
    let now: Date
    let isFrozen: Bool
    let onToggle: (Bool) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false

    /// The room the switch takes on top of the float.
    private static let switchWidth: CGFloat = 64

    private static let hasPeriod = Date.now.formatted(.dateTime.hour().minute().attributedStyle).runs
        .contains { $0.dateField == .amPM }

    private var time: String { ClockTime.formatted(hour: alarm.hour, minute: alarm.minute) }
    private var isPaused: Bool { model.isSkipping(alarm, at: now) }
    private var willNotRing: Bool { model.willNotRing(alarm) }

    var body: some View {
        // The button is the whole float, so touching any of it but the switch opens the alarm.
        Button { model.edit(alarm) } label: {
            layout {
                BigTime(ClockTime.date(hour: alarm.hour, minute: alarm.minute), size: alarm.isEnabled ? 40 : 34)
                    .strikethrough(isPaused)
                    .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : Self.hasPeriod ? 112 : 100, alignment: .leading)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(Typography.headline).lineLimit(2)
                    Text(detail)
                        .font(Typography.detail)
                        .foregroundStyle(willNotRing && !isFrozen ? AnyShapeStyle(Palette.coral) : AnyShapeStyle(.primary))
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, Spacing.s)
            .padding(.trailing, Spacing.s * 2 + Self.switchWidth)
            .padding(.vertical, 9)
            .frame(minHeight: alarm.isEnabled ? 72 : 64)
            .background { float }
            .contentShape(.rect(cornerRadius: Radius.card))
            .contentShape(.contextMenuPreview, .rect(cornerRadius: Radius.card))
        }
        .buttonStyle(FloatButtonStyle(isPressed: $isPressed))
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel([time, title, detail].joined(separator: ", "))
        .accessibilityHint("Opens the alarm editor")
        .modifier(AlarmActions(alarm: alarm, model: model))
        .overlay(alignment: .trailing) {
            Toggle("\(time) alarm", isOn: Binding(get: { alarm.isEnabled }, set: { onToggle($0) }))
                .labelsHidden()
                // A dark float needs the switch as it looks in the dark, whatever the app is in.
                .tint(isFrozen && colorScheme == .light ? Palette.inTheSea : Palette.success)
                .environment(\.colorScheme, isFrozen ? colorScheme : .dark)
                .padding(.trailing, Spacing.s)
        }
        // The switch goes down with the float it lies on.
        .scaleEffect(isPressed && !reduceMotion ? 0.96 : 1)
        .animation(Motion.press, value: isPressed)
        .padding(.vertical, Spacing.xxs)
    }

    private var float: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        let isSolid = contrast == .increased || reduceTransparency
        // On the sea it is darker than the water, which keeps the white text readable. On ice and on plain
        // screens the text is dark, so it is the pale fill of the canvas.
        let fill = isFrozen
            ? Palette.raised.opacity(isSolid ? 1 : 0.85)
            : Palette.inTheSea.opacity(isSolid ? 1 : alarm.isEnabled ? 0.7 : 0.4)
        return shape
            .fill(fill)
            .shadow(color: .black.opacity(alarm.isEnabled && !isPressed ? 0.22 : 0), radius: 8, y: 5)
            .overlay {
                // Light from above, fading out before the sides.
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(alarm.isEnabled ? 0.18 : 0.08), .clear],
                        startPoint: .top, endPoint: .center
                    ),
                    lineWidth: 1
                )
            }
            .overlay { shape.fill(.white.opacity(isPressed ? 0.08 : 0)) }
    }

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: Spacing.s))
    }

    private var title: String {
        alarm.label.isEmpty ? WeekdayFormatting.summary(for: alarm.weekdays) : alarm.label
    }

    private var detail: String {
        if !alarm.isEnabled { return String(localized: "Off") }
        // In the ice nothing rings, and the text above the rows says what to do.
        if willNotRing { return isFrozen ? String(localized: "Won’t ring") : String(localized: "Won’t ring. Open it and save again.") }
        if isPaused, let day = model.returnDay(of: alarm, after: now) { return String(localized: "Skipped until \(day)") }
        return AlarmText.detail(alarm)
    }
}

/// Tells the row that it is being touched, so that the switch can move with it.
private struct FloatButtonStyle: ButtonStyle {
    @Binding var isPressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, pressed in isPressed = pressed }
    }
}
