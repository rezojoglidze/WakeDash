import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Shown after the last problem is solved: the sun is up, your streak, and a push to get out of bed.
struct GoodMorningView: View {
    let model: ChallengeViewModel
    let onDone: () -> Void

    private static let quotes: [LocalizedStringResource] = [
        "The sun is up. So are you.",
        "Small wins first: you're already ahead of snooze-you.",
        "Drink some water, open a window, take a deep breath.",
        "Future you says thanks.",
        "Today is a good day to start.",
        "You did the hard part. The rest is easy.",
        "Stretch for ten seconds. Seriously.",
    ]

    private var quote: LocalizedStringResource {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: .now) ?? 0
        return Self.quotes[day % Self.quotes.count]
    }

    var body: some View {
        FittingScroll {
            VStack(spacing: Spacing.l) {
                // Keeps the text on the ground, below the risen sun.
                Color.clear.containerRelativeFrame(.vertical) { height, _ in height * 0.5 }
                VStack(spacing: Spacing.xs) {
                    Text(title)
                        .font(Typography.hero)
                        .accessibilityAddTraits(.isHeader)
                    Text(quote)
                        .foregroundStyle(.white.opacity(0.78))
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                if model.isWake { stats }
                Spacer(minLength: 0)
                Button(model.isWake ? "I'm up" : "Done", action: onDone)
                    .buttonStyle(PrimaryButtonStyle())
            }
            .foregroundStyle(.white)
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.m)
        }
    }

    private var title: LocalizedStringKey {
        if !model.isWake { return "Nicely done" }
        return model.isStayAwakeCheck ? "Great, you're awake!" : "Good morning!"
    }

    private var stats: some View {
        HStack(spacing: Spacing.s) {
            stat(
                Text(Duration.seconds(model.solveSeconds).formatted(
                    .units(allowed: [.minutes, .seconds], width: .narrow, maximumUnitCount: 2)
                )),
                "Solved in"
            )
            if !model.isStayAwakeCheck {
                stat(Text(model.streak, format: .number), model.streak == 1 ? "Day streak" : "Days streak")
            }
        }
    }

    private func stat(_ value: Text, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: Spacing.xxs) {
            value.font(Typography.figure)
            Text(label).font(.caption).foregroundStyle(.white.opacity(0.78))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.m)
        .skySurface()
        .accessibilityElement(children: .combine)
    }
}
