import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Our own take on the moment an alarm rings, for rehearsals. The real one is drawn by iOS.
struct RingingView: View {
    let model: ChallengeViewModel
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var timeSize = 76

    var body: some View {
        FittingScroll {
            VStack(spacing: Spacing.s) {
                Text("Preview")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.top, Spacing.s)
                Spacer(minLength: Spacing.l).frame(maxHeight: 110)
                if case .rehearsal(let ring) = model.request.mode {
                    Text(ClockTime.formatted(hour: ring.hour, minute: ring.minute))
                        .font(Typography.numerals(timeSize))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(ring.label.isEmpty ? "Time to wake up" : ring.label)
                        .font(.title3)
                        .foregroundStyle(Palette.textSecondary)
                    Spacer(minLength: 200)
                    if model.stopHint {
                        Text("Without the mission, it rings again in \(ring.reRingMinutes) min.")
                            .font(.subheadline)
                            .foregroundStyle(Palette.textSecondary)
                            .transition(.opacity)
                    }
                }
                Button(model.request.config.mission == .barcode ? "Scan to wake up" : "Solve to wake up") {
                    model.startMission()
                }
                .buttonStyle(PrimaryButtonStyle())
                Button("Stop") { model.pressStop() }.buttonStyle(SoftButtonStyle())
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.m)
        }
        .animation(Motion.respecting(reduceMotion, Motion.step), value: model.stopHint)
        .overlay(alignment: .topTrailing) { CloseButton(action: onClose) }
    }
}
