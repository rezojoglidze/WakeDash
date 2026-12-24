import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Our own take on the moment an alarm rings, for rehearsals. The real one is drawn by iOS.
struct RingingView: View {
    let model: ChallengeViewModel
    /// The height of the water below the safe area's top edge.
    let waterline: CGFloat
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        FittingScroll {
            VStack(spacing: Spacing.xs) {
                if case .rehearsal(let ring) = model.request.mode {
                    VStack(spacing: Spacing.xs) {
                        Text("Rehearsal").font(Typography.callout)
                        BigTime(ClockTime.date(hour: ring.hour, minute: ring.minute), size: 112).padding(.vertical, -12)
                        Text(ring.label.isEmpty ? "Time to wake up" : ring.label).font(Typography.headline)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .reportsHeadlineHeight()
                    .frame(minHeight: max(waterline + 56, 0), alignment: .top)
                    Spacer(minLength: Spacing.m)
                    Text(model.stopHint
                        ? "Without the mission, it rings again in \(ring.reRingMinutes) min."
                        : "Pebble is drifting off.")
                        .font(Typography.headline)
                        .contentTransition(.opacity)
                        .padding(.bottom, Spacing.xs)
                }
                HStack(spacing: 10) {
                    Button { model.pressStop() } label: {
                        // A long word shrinks rather than being split in the middle.
                        Text("Stop").lineLimit(1).minimumScaleFactor(0.5)
                    }
                    .buttonStyle(SeaButtonStyle(.sea))
                    .frame(maxWidth: 124)
                    Button(model.request.config.mission == .barcode ? "Dive for it" : "Pull it back") {
                        model.startMission()
                    }
                    .buttonStyle(SeaButtonStyle(.amber))
                }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Palette.onSea)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.m)
        }
        .animation(Motion.respecting(reduceMotion, Motion.step), value: model.stopHint)
        .overlay(alignment: .topTrailing) { CloseButton(action: onClose) }
    }
}

struct CloseButton: View {
    let action: () -> Void

    var body: some View {
        IconButton("Close", systemImage: "xmark", role: .sea, action: action)
            .padding(.trailing, Spacing.m)
    }
}
