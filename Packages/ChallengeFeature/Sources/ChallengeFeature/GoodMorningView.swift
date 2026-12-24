import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// The reward: the room lights up, the sun is out, and today joins the week.
struct GoodMorningView: View {
    let model: ChallengeViewModel
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsToday = false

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
                Color.clear.containerRelativeFrame(.vertical) { height, _ in height * 0.41 }
                VStack(spacing: Spacing.xs) {
                    Text(title).font(Typography.hero).accessibilityAddTraits(.isHeader)
                    Text(detail).foregroundStyle(Palette.textSecondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                if model.isWake, !model.isWakeCheck { summary }
                Spacer(minLength: 0)
                if let check = model.nextCheck {
                    Label(
                        "We'll check on you at \(check.formatted(date: .omitted, time: .shortened)).",
                        systemImage: "bell.badge"
                    )
                    .font(.subheadline)
                    .foregroundStyle(Palette.textSecondary)
                }
                Button(model.isWake ? "I'm up" : "Done", action: onDone).buttonStyle(PrimaryButtonStyle())
            }
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.m)
        }
        .onAppear {
            withAnimation(Motion.respecting(reduceMotion, .bouncy(duration: 0.6)).delay(reduceMotion ? 0 : 0.9)) {
                showsToday = true
            }
        }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: showsToday)
    }

    private var title: LocalizedStringKey {
        if !model.isWake { return "Nicely done" }
        return model.isWakeCheck ? "Great, you're awake!" : "Good morning!"
    }

    private var detail: LocalizedStringResource {
        if case .rehearsal = model.request.mode { return "That's how your alarm will end. Nothing was saved." }
        return quote
    }

    private var summary: some View {
        VStack(spacing: Spacing.m) {
            HStack(spacing: 0) {
                ForEach(model.week) { day in
                    let isLit = day.wokeUp && (!day.isToday || showsToday)
                    VStack(spacing: 6) {
                        Image(systemName: isLit ? "sun.max.fill" : "circle.dotted")
                            .font(day.isToday ? .title2 : .body)
                            .foregroundStyle(isLit ? Palette.accent : Palette.textSecondary.opacity(0.6))
                            .scaleEffect(day.isToday && !showsToday ? 0.6 : 1)
                            .frame(height: 30)
                        Text(day.symbol)
                            .font(.caption.weight(day.isToday ? .semibold : .regular))
                            .foregroundStyle(day.isToday ? Palette.text : Palette.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline) {
                Text(model.streak == 1 ? "1 day in a row" : "\(model.streak) days in a row").font(.headline)
                Spacer()
                if let seconds = model.secondsToGetUp {
                    Text("Up in \(Self.format(seconds))").foregroundStyle(Palette.textSecondary)
                }
            }
            .font(.subheadline)
            .accessibilityElement(children: .combine)
        }
        .padding(Spacing.m)
        .background(Palette.raised, in: .rect(cornerRadius: Radius.card))
    }

    private static func format(_ seconds: Double) -> String {
        Duration.seconds(seconds.rounded()).formatted(
            .units(allowed: [.minutes, .seconds], width: .narrow, maximumUnitCount: 2)
        )
    }
}

/// After an emergency stop: no judgement, no celebration.
struct StoppedView: View {
    let onDone: () -> Void

    var body: some View {
        FittingScroll {
            VStack(spacing: Spacing.m) {
                Color.clear.containerRelativeFrame(.vertical) { height, _ in height * 0.41 }
                Text("The alarm is off").font(Typography.hero).accessibilityAddTraits(.isHeader)
                Text("It won't ring again now. Your other alarms are unchanged.")
                    .foregroundStyle(Palette.textSecondary)
                Spacer(minLength: 0)
                Button("Close", action: onDone).buttonStyle(PrimaryButtonStyle())
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.m)
        }
    }
}
