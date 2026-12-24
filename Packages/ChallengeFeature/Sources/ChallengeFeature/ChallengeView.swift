import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// The full-screen mission. It starts at dusk, easy on eyes that have just opened, and ends in the morning.
public struct ChallengeView: View {
    @State private var model: ChallengeViewModel
    private let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(model: ChallengeViewModel, onClose: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onClose = onClose
    }

    private var isMorning: Bool { model.stage == .finished }

    /// The question stands in the sky; keys, tiles and the camera are on the ground.
    private var horizon: Double {
        switch model.stage {
        case .ringing: 0.6
        case .mission:
            switch model.mission {
            case .math: dynamicTypeSize.isAccessibilitySize ? 0.53 : 0.47
            case .memory: dynamicTypeSize.isAccessibilitySize ? 0.41 : 0.32
            case .barcode: 0.25
            }
        case .finished, .stopped: 0.42
        }
    }

    public var body: some View {
        ZStack {
            SkyScene(
                sunrise: model.stage == .ringing ? 0.45 : model.sunrise,
                dash: model.progress, horizon: horizon, daylight: isMorning ? 1 : 0
            )
            .ignoresSafeArea()
            .animation(Motion.respecting(reduceMotion, Motion.sunrise), value: model.sunrise)
            .animation(Motion.respecting(reduceMotion, Motion.sunrise), value: horizon)
            .animation(Motion.respecting(reduceMotion, Motion.sunrise), value: model.stage)

            switch model.stage {
            case .ringing: RingingView(model: model, onClose: onClose).transition(.opacity)
            case .mission: MissionView(model: model, onClose: onClose).transition(.opacity)
            case .finished: GoodMorningView(model: model, onDone: onClose).transition(.opacity)
            case .stopped: StoppedView(onDone: onClose).transition(.opacity)
            }
        }
        .foregroundStyle(Palette.text)
        .animation(Motion.respecting(reduceMotion, Motion.step), value: model.stage)
        .environment(\.colorScheme, isMorning ? .light : .dark)
        .preferredColorScheme(isMorning ? .light : .dark)
        .onAppear { model.appear() }
        .onDisappear { model.disappear() }
        .onChange(of: model.keepsScreenOn, initial: true) { _, keepsScreenOn in
            UIApplication.shared.isIdleTimerDisabled = keepsScreenOn
        }
        .sensoryFeedback(.error, trigger: model.mistakeTick)
        .sensoryFeedback(.success, trigger: model.solved)
    }
}

/// The frame every mission shares: what to do, the mission itself, and the way out.
struct MissionView: View {
    let model: ChallengeViewModel
    let onClose: () -> Void

    @State private var showsHelp = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        FittingScroll {
            VStack(spacing: Spacing.xs) {
                header
                content.frame(maxHeight: .infinity)
                footer
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.s)
        }
        .overlay(alignment: .topTrailing) {
            if !model.isWake { CloseButton(action: onClose) }
        }
        .overlay {
            if let seconds = model.emergencyCountdown {
                EmergencyCountdown(seconds: seconds) { model.cancelEmergency() }
                    .transition(.opacity)
            }
        }
        .animation(Motion.respecting(reduceMotion, Motion.step), value: model.emergencyCountdown == nil)
        .confirmationDialog("Having trouble?", isPresented: $showsHelp, titleVisibility: .visible) {
            if model.offersAlternative {
                Button("Solve math instead") { Task { await model.useAlternative() } }
            }
            Button("Stop in an emergency", role: .destructive) { model.startEmergency() }
        } message: {
            Text("An emergency stop takes 10 seconds and doesn't count as a wake-up.")
        }
    }

    private var header: some View {
        VStack(spacing: Spacing.xxs) {
            Text(title).font(Typography.title).accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Spacing.xl)
        .accessibilityElement(children: .combine)
    }

    private var title: LocalizedStringKey {
        switch model.request.mode {
        case .practice: "Practice"
        case .rehearsal: "Preview"
        case .wake: model.isWakeCheck ? "Quick check" : "Time to get up"
        }
    }

    private var subtitle: LocalizedStringKey {
        if model.request.mode == .practice { return "Nothing rings and nothing is saved." }
        if case .barcode(let barcode) = model.mission {
            guard let target = barcode.target else { return "Scan any barcode or QR code to stop the alarm." }
            return target.name.isEmpty
                ? "Scan your code to stop the alarm."
                : "Scan “\(target.name)” to stop the alarm."
        }
        return model.remaining == 1 ? "One more to go." : "\(model.remaining) to go."
    }

    @ViewBuilder
    private var content: some View {
        switch model.mission {
        case .math(let math): MathMissionView(model: model, math: math)
        case .memory(let memory): MemoryMissionView(model: model, memory: memory)
        case .barcode(let barcode): BarcodeMissionView(model: model, barcode: barcode)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if model.isWake {
            Button("Having trouble?") { showsHelp = true }.buttonStyle(SecondaryButtonStyle())
        } else if model.offersAlternative {
            Button("Solve math instead") { Task { await model.useAlternative() } }.buttonStyle(SecondaryButtonStyle())
        }
    }
}

struct CloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
        .padding(.trailing, Spacing.m)
    }
}

private struct EmergencyCountdown: View {
    let seconds: Int
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: Spacing.l) {
            Spacer()
            Text("Stopping the alarm").font(Typography.title)
            Text(seconds, format: .number)
                .font(Typography.numerals(88))
                .contentTransition(.numericText(countsDown: true))
                .animation(Motion.step, value: seconds)
            Text("If you're only tired, keep going. You're closer than you think.")
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
            Spacer()
            Button("Keep the alarm", action: onCancel).buttonStyle(PrimaryButtonStyle())
        }
        .padding(Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { Palette.canvas.ignoresSafeArea() }
        .accessibilityAddTraits(.isModal)
    }
}
