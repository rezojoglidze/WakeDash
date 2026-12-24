import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// The frame every mission shares: how far it is, the mission itself, and the way out.
struct MissionView: View {
    let model: ChallengeViewModel
    /// The height of the water below the safe area's top edge.
    let waterline: CGFloat
    let onActivity: () -> Void
    let onClose: () -> Void

    @State private var showsHelp = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            header
            switch model.mission {
            case .math(let math):
                if model.usesNumberKeys {
                    KeysView(model: model, math: math, waterline: waterline - Self.headerHeight, onActivity: onActivity)
                } else {
                    StonesView(model: model, math: math, waterline: waterline - Self.headerHeight, onActivity: onActivity)
                }
            case .memory(let memory): PearlsView(model: model, memory: memory)
            case .barcode(let barcode): MaskView(model: model, barcode: barcode)
            }
            footer
        }
        .foregroundStyle(Palette.onSea)
        .overlay {
            if let seconds = model.emergencyCountdown {
                EmergencyCountdown(seconds: seconds) { model.cancelEmergency() }.transition(.opacity)
            }
        }
        .animation(Motion.respecting(reduceMotion, Motion.step), value: model.emergencyCountdown == nil)
        .sheet(isPresented: $showsHelp) { HelpSheet(model: model) }
    }

    static let headerHeight: CGFloat = 52

    private var header: some View {
        HStack(spacing: Spacing.s) {
            StepDots(done: model.solved, total: model.total)
            Spacer(minLength: Spacing.xs)
            Text(note)
                .font(Typography.callout)
                .multilineTextAlignment(.trailing)
                .minimumScaleFactor(0.7)
                .lineLimit(2)
            if !model.isWake {
                Button("Close", systemImage: "xmark", action: onClose)
                    .labelStyle(.iconOnly)
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.leading, Spacing.l)
        .padding(.trailing, model.isWake ? Spacing.l : Spacing.xs)
        .frame(height: Self.headerHeight)
    }

    private var note: LocalizedStringKey {
        switch model.request.mode {
        case .practice: return "Practice"
        case .rehearsal: return "Rehearsal"
        case .wake: break
        }
        if model.isWakeCheck { return "Quick check" }
        if model.remaining == 1, model.total > 1 { return "Almost here" }
        return model.solved == 0 ? "Drifting off" : "Coming closer"
    }

    @ViewBuilder
    private var footer: some View {
        HStack {
            switch model.mission {
            case .math:
                quiet(model.usesNumberKeys ? "Use stones" : "Use keys") {
                    model.switchEntry()
                    onActivity()
                }
                Spacer(minLength: 0)
                quiet("Different sum") { model.skipQuestion() }
            case .memory(let memory):
                Button("Open them again") { memory.show() }
                    .buttonStyle(SeaButtonStyle(.sea, expands: false))
                    .disabled(memory.phase != .answering)
                    .opacity(memory.phase == .answering ? 1 : 0.4)
            case .barcode:
                Button("Solve sums") { Task { await model.useAlternative() } }
                    .buttonStyle(SeaButtonStyle(.sea, expands: false))
            }
            Spacer(minLength: 0)
            if model.isWake { quiet("Having trouble?") { showsHelp = true } }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, Spacing.xxs)
    }

    private func quiet(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(title, action: action).buttonStyle(QuietButtonStyle(Palette.onSea))
    }
}

/// Ways to go on when the mission isn't possible.
private struct HelpSheet: View {
    let model: ChallengeViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("What would help?").font(Typography.title).padding(.bottom, Spacing.xs).accessibilityAddTraits(.isHeader)
                if case .math = model.mission {
                    option("A different sum", "Same level, new numbers") { model.skipQuestion() }
                    option(
                        model.usesNumberKeys ? "Stones instead of keys" : "Keys instead of stones",
                        "Stays on until you switch back"
                    ) { model.switchEntry() }
                }
                if model.offersAlternative {
                    option("Solve sums instead", "You can do them right where you are") {
                        Task { await model.useAlternative() }
                    }
                }
                option("Stop in an emergency", "Takes 10 seconds and is not a wake-up", isDestructive: true) {
                    model.startEmergency()
                }
                Button("Back to the mission") { dismiss() }
                    .buttonStyle(QuietButtonStyle(Palette.text))
                    .frame(maxWidth: .infinity)
            }
            .padding(Spacing.l)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Palette.text)
        .presentationBackground(Palette.canvas)
        .presentationCornerRadius(Radius.sheet)
        .presentationDetents([.height(430), .large])
        .preferredColorScheme(.dark)
    }

    private func option(
        _ title: LocalizedStringKey, _ detail: LocalizedStringKey, isDestructive: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button {
            dismiss()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typography.headline).foregroundStyle(isDestructive ? Palette.danger : Palette.text)
                Text(detail).font(Typography.footnote).foregroundStyle(Palette.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 70, alignment: .leading)
            .padding(.horizontal, 20)
            // A second line of detail, as in Georgian, still clears the edges.
            .padding(.vertical, Spacing.xs)
            .background {
                if isDestructive {
                    RoundedRectangle(cornerRadius: Radius.card).strokeBorder(Palette.danger, lineWidth: 2)
                } else {
                    RoundedRectangle(cornerRadius: Radius.card).fill(Palette.raised)
                }
            }
            .contentShape(.rect(cornerRadius: Radius.card))
        }
        .buttonStyle(PressableStyle())
    }
}

/// Counts down inside a life ring.
private struct EmergencyCountdown: View {
    let seconds: Int
    let onCancel: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var numberSize = 96
    @State private var waterline: CGFloat = 420

    /// The same sea without Pebble: the ring is what floats now.
    private var sea: SeaLook {
        var look = SeaLook(level: waterline, light: SeaLight.beforeDawn)
        look.pebble.x = 2000
        return look
    }

    var body: some View {
        FittingScroll {
            VStack(spacing: Spacing.l) {
                Text("Stopping the alarm")
                    .font(Typography.title)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    LifeRing()
                    Text(seconds, format: .number)
                        .font(Typography.numerals(min(numberSize, 120), .semibold))
                        .contentTransition(.numericText(countsDown: true))
                        .animation(Motion.step, value: seconds)
                }
                .frame(width: 270, height: 270)
                .padding(.top, Spacing.l)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { waterline = $0 - 8 }
                Text("If you’re only tired, hold on.\nYou’re closer than you think.")
                    .font(Typography.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, Spacing.xs)
                Spacer(minLength: 0)
                Button("Keep the alarm", action: onCancel).buttonStyle(SeaButtonStyle(.amber))
            }
            .padding(Spacing.l)
        }
        .foregroundStyle(Palette.onSea)
        .background { SeaScene(sea).ignoresSafeArea() }
        .accessibilityAddTraits(.isModal)
    }

    private struct LifeRing: View {
        var body: some View {
            Circle().inset(by: 32).stroke(Color(red: 1, green: 0.96, blue: 0.87), lineWidth: 64)
                .overlay {
                    ForEach(0..<4, id: \.self) { index in
                        Circle().inset(by: 32)
                            .trim(from: 0, to: 0.125)
                            .stroke(Color(red: 1, green: 0.48, blue: 0.36), lineWidth: 64)
                            .rotationEffect(.degrees(Double(index) * 90 - 22))
                    }
                }
                .accessibilityHidden(true)
        }
    }
}
