import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// An alarm in the water. Switched off, it lies deeper and is smaller.
struct AlarmRow: View {
    let alarm: AlarmItem
    let model: AlarmsViewModel
    let now: Date
    let isFrozen: Bool
    let onToggle: (Bool) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let hasPeriod = Date.now.formatted(.dateTime.hour().minute().attributedStyle).runs
        .contains { $0.dateField == .amPM }

    private var time: String { ClockTime.formatted(hour: alarm.hour, minute: alarm.minute) }
    private var isPaused: Bool { model.isSkipping(alarm, at: now) }
    private var willNotRing: Bool { model.willNotRing(alarm) }

    var body: some View {
        HStack(spacing: Spacing.s) {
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
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel([time, title, detail].joined(separator: ", "))
            .accessibilityHint("Opens the alarm editor")
            .modifier(AlarmActions(alarm: alarm, model: model))

            Toggle("\(time) alarm", isOn: Binding(get: { alarm.isEnabled }, set: { onToggle($0) }))
                .labelsHidden()
                .tint(colorScheme == .dark ? Palette.success : Palette.inTheSea)
        }
        .padding(.vertical, 9)
        .frame(minHeight: 66)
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
