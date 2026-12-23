import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// The sky over the next alarm: the closer it is, the longer the dash and the higher the sun.
struct NextAlarmCard: View {
    let next: NextAlarm?
    let sleepGoal: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            if let next {
                Text("Next alarm")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.8))
                Text(next.countdown)
                    .font(Typography.hero)
                    .contentTransition(.numericText())
                Spacer(minLength: 84)
                Label("Bed by \(next.bedtime) for \(sleepGoal) h of sleep", systemImage: "bed.double.fill")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
            } else {
                Text("All alarms are off").font(Typography.title)
                Text("Sleep in. Nothing will ring.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
                Spacer(minLength: 70)
            }
        }
        .padding(Spacing.l - Spacing.xxs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.white)
        .background(SkyScene(sunrise: (next?.nearness ?? 0) * 0.8, dash: next?.nearness ?? 0, horizon: 0.72, sunDiameter: 84))
        .clipShape(.rect(cornerRadius: Radius.card))
        .accessibilityElement(children: .combine)
    }
}
