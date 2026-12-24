import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Finds the code with the camera, seen through a diving mask.
struct MaskView: View {
    let model: ChallengeViewModel
    let barcode: BarcodeMission

    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var attempt = 0

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(title)
                .font(Typography.hero)
                .kerning(-0.8)
                .lineHeight(.multiple(factor: 1.1))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, Spacing.l)
            MaskFrame(preview: barcode.preview, isMatched: barcode.status == .matched, isFogged: isFogged)
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity)
                .overlay { if barcode.status == .starting { ProgressView().tint(.white) } }
            Group {
                if isFogged { problem } else { hint }
            }
            .padding(.horizontal, Spacing.l)
            Spacer(minLength: 0)
        }
        .padding(.top, 40)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .task(id: attempt) { await model.scan() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            // The user may be back from allowing the camera in Settings.
            if isFogged { attempt += 1 }
        }
        .onChange(of: barcode.wrongTick) { Task { await model.noteActivity() } }
        .sensoryFeedback(.warning, trigger: barcode.wrongTick)
    }

    private var isFogged: Bool { barcode.status == .denied || barcode.status == .unavailable }

    private var title: LocalizedStringKey {
        if isFogged { return "The mask\nhas fogged up." }
        guard let target = barcode.target else { return "Pebble needs\nany barcode." }
        return target.name.isEmpty ? "Pebble dropped\nyour code." : "Pebble dropped\n“\(target.name)”."
    }

    private var hint: some View {
        HStack(alignment: .top, spacing: Spacing.s) {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text(barcode.wrongTick == 0
                    ? "Hold the barcode or QR code in front of the mask."
                    : "That’s a different code. Keep looking.")
                    .font(Typography.headline)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if barcode.hasTorch {
                    TorchButton(isOn: Binding(get: { barcode.isTorchOn }, set: { barcode.isTorchOn = $0 }))
                }
            }
            if !dynamicTypeSize.isAccessibilitySize { PebbleHead(face: .awake).frame(width: 104) }
        }
    }

    private var problem: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(barcode.status == .denied
                ? "WakeDash can't use the camera. Solve a few sums instead, nothing is lost."
                : "The camera isn't available. Another app may be using it.")
                .font(Typography.body)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, Spacing.xs)
            Button("Solve sums instead") { Task { await model.useAlternative() } }.buttonStyle(SeaButtonStyle(.amber))
            if barcode.status == .denied {
                Button("Allow the camera") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(SeaButtonStyle(.sea))
            } else {
                Button("Try again") { attempt += 1 }.buttonStyle(SeaButtonStyle(.sea))
            }
        }
    }
}
