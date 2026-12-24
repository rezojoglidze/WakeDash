import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// The sky over the next alarm: the closer it is, the longer the dash and the higher the sun.
struct NextAlarmCard: View {
    let next: NextAlarm?
    let sleepGoal: String

    var body: some View {
        // The sky and the ground are separate, so the footer stays below the dash at any text size.
        VStack(spacing: 0) {
            sky
            footer
        }
        .foregroundStyle(Palette.text)
        .clipShape(.rect(cornerRadius: Radius.card))
        .accessibilityElement(children: .combine)
    }

    private var sky: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            if let next {
                Text("Next alarm")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Palette.textSecondary)
                Text(next.countdown)
                    .font(Typography.hero)
                    .contentTransition(.numericText())
            } else {
                Text("All alarms are off").font(Typography.title)
                Text("Sleep in. Nothing will ring.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .padding([.horizontal, .top], Spacing.l - Spacing.xxs)
        .padding(.bottom, 60)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SkyScene(
            sunrise: (next?.nearness ?? 0) * 0.8, dash: next?.nearness ?? 0, horizon: 0.97, sunDiameter: 84
        ))
    }

    private var footer: some View {
        Group {
            if let next {
                Label("Bed by \(next.bedtime) for \(sleepGoal) h of sleep", systemImage: "bed.double.fill")
                    .font(.subheadline)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .padding(.horizontal, Spacing.l - Spacing.xxs)
        .padding(.vertical, Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.card)
    }
}
