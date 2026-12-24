import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

struct AlarmRow: View {
    let alarm: AlarmItem
    let willNotRing: Bool
    let onTap: () -> Void
    let onToggle: (Bool) -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var timeSize = 44

    private var time: String { ClockTime.formatted(hour: alarm.hour, minute: alarm.minute) }

    var body: some View {
        HStack(spacing: Spacing.s) {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(time)
                        .font(Typography.numerals(timeSize))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(2)
                    if willNotRing {
                        Label("Won't ring", systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.danger)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) { chips }
                        VStack(alignment: .leading, spacing: 6) { chips }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(accessibilitySummary)
            .accessibilityHint("Opens the alarm editor")

            Toggle("\(time) alarm", isOn: Binding(get: { alarm.isEnabled }, set: { onToggle($0) }))
                .labelsHidden()
                .tint(Palette.accent)
                .sensoryFeedback(.selection, trigger: alarm.isEnabled)
        }
        .padding(.vertical, 6)
        .opacity(alarm.isEnabled ? 1 : 0.6)
    }

    @ViewBuilder
    private var chips: some View {
        Chip(missionSummary, systemImage: alarm.mission.systemImage)
        if alarm.toughLove { Chip(Text("Tough love"), systemImage: "flame.fill") }
    }

    private var missionSummary: Text {
        guard alarm.mission == .barcode else {
            return Text("\(alarm.problemCount) × \(Text(alarm.effectiveDifficulty.title))")
        }
        if alarm.acceptsAnyCode { return Text("Any code") }
        return alarm.barcode.map(\.name).flatMap { $0.isEmpty ? nil : Text($0) } ?? Text(alarm.mission.title)
    }

    private var subtitle: String {
        let days = WeekdayFormatting.summary(for: alarm.weekdays)
        return alarm.label.isEmpty ? days : "\(alarm.label), \(days)"
    }

    private var accessibilitySummary: Text {
        var parts = [time, subtitle, String(localized: alarm.mission.title)]
        if alarm.toughLove { parts.append(String(localized: "Tough love")) }
        if willNotRing { parts.append(String(localized: "Won't ring")) }
        return Text(parts.joined(separator: ", "))
    }
}
