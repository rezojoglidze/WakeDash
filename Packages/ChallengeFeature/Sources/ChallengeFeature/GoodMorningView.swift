import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// The reward: daylight, and one more otter in the raft.
struct GoodMorningView: View {
    let model: ChallengeViewModel
    let waterline: CGFloat
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasArrived = false

    var body: some View {
        FittingScroll {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(title)
                        .font(Typography.text(model.isWakeCheck ? 40 : model.isWake ? 54 : 46, .semibold, relativeTo: .largeTitle))
                        .kerning(-1.8)
                        .lineHeight(.multiple(factor: 1.08))
                        .accessibilityAddTraits(.isHeader)
                    Text(detail).font(Typography.body)
                }
                .foregroundStyle(SeaLight.ink(SeaLight.day))
                .frame(maxWidth: 280, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .reportsHeadlineHeight()
                .frame(minHeight: max(waterline + 56, 0), alignment: .top)
                Group {
                    if model.isWake, !model.isWakeCheck { raft }
                    Spacer(minLength: Spacing.m)
                    if let check = model.nextCheck {
                        Text("Pebble looks for you again at \(check.formatted(date: .omitted, time: .shortened)).")
                            .font(Typography.callout)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, Spacing.s)
                    }
                    Button(model.isWake ? "Swim off" : "Done", action: onDone).buttonStyle(SeaButtonStyle(.light))
                }
                .foregroundStyle(Palette.onSea)
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.m)
            .padding(.bottom, Spacing.s)
        }
        .onAppear { hasArrived = true }
    }

    private var title: LocalizedStringKey {
        if !model.isWake { return "Nicely done" }
        return model.isWakeCheck ? "Good. You're still up." : "Got you."
    }

    private var detail: String {
        if case .rehearsal = model.request.mode {
            return String(localized: "That's how your alarm will end. Nothing was saved.")
        }
        guard model.isWake else { return String(localized: "That's the mission. Nothing was saved.") }
        guard !model.isWakeCheck, let seconds = model.secondsToGetUp else {
            return String(localized: "Pebble can go back to sleep now.")
        }
        let time = Duration.seconds(seconds.rounded()).formatted(
            .units(allowed: [.minutes, .seconds], width: .abbreviated, maximumUnitCount: 2)
        )
        return String(localized: "Up in \(time).")
    }

    private var raft: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("One more in the raft").font(Typography.callout).foregroundStyle(Palette.onSeaSecondary)
            Text("You are \(model.raftSize) now")
                .font(Typography.text(42, .semibold, relativeTo: .largeTitle))
                .kerning(-1.4)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            HStack(spacing: 4) {
                let shown = min(model.raftSize, 5)
                ForEach(0..<shown, id: \.self) { index in
                    PebbleHead(face: index == shown - 1 ? .awake : .asleep, delay: Double(index) * 0.9)
                        .frame(width: 66)
                        .offset(y: index.isMultiple(of: 2) ? 0 : 12)
                        .offset(x: hasArrived || reduceMotion ? 0 : 440)
                        .animation(
                            Motion.respecting(reduceMotion, .spring(duration: 1.4, bounce: 0.18).delay(1.7 + Double(index) * 0.2)),
                            value: hasArrived
                        )
                }
            }
            .padding(.top, Spacing.s)
            .padding(.bottom, Spacing.m)
        }
        .accessibilityElement(children: .combine)
    }
}

/// After an emergency stop: no judgement, no celebration.
struct StoppedView: View {
    let waterline: CGFloat
    let onDone: () -> Void

    var body: some View {
        FittingScroll {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Text("The alarm\nis off.")
                        .font(Typography.text(50, .semibold, relativeTo: .largeTitle))
                        .kerning(-1.8)
                        .lineHeight(.multiple(factor: 1.08))
                        .accessibilityAddTraits(.isHeader)
                    Text("It won't ring again now. Your other alarms are unchanged.").font(Typography.body)
                }
                .fixedSize(horizontal: false, vertical: true)
                .reportsHeadlineHeight()
                .frame(minHeight: max(waterline + 56, 0), alignment: .top)
                Text("No otter joins today. The raft stays as it is.").font(Typography.callout)
                Spacer(minLength: Spacing.l)
                Button("Close", action: onDone).buttonStyle(SeaButtonStyle(.amber))
            }
            .foregroundStyle(Palette.onSea)
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.m)
            .padding(.bottom, Spacing.s)
        }
    }
}
