import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// The full-screen "prove you're awake" challenge. Every solved problem extends the dash and
/// lifts the sun.
public struct ChallengeView: View {
    @State private var model: ChallengeViewModel
    private let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var problemSize = 50
    @ScaledMetric(relativeTo: .largeTitle) private var answerSize = 34

    public init(model: ChallengeViewModel, onClose: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onClose = onClose
    }

    public var body: some View {
        ZStack {
            SkyScene(sunrise: model.sunrise, dash: model.progress)
                .ignoresSafeArea()
                .animation(Motion.respecting(reduceMotion, Motion.sunrise), value: model.sunrise)

            if model.isFinished {
                GoodMorningView(model: model, onDone: onClose)
                    .transition(.opacity)
            } else {
                challenge.transition(.opacity)
            }
        }
        .animation(Motion.respecting(reduceMotion, Motion.step), value: model.isFinished)
        .environment(\.colorScheme, .dark)
        .onAppear { model.appear() }
        .onDisappear { model.disappear() }
        .onChange(of: model.keepsScreenOn, initial: true) { _, keepsScreenOn in
            UIApplication.shared.isIdleTimerDisabled = keepsScreenOn
        }
        .sensoryFeedback(.error, trigger: model.wrongTick)
        .sensoryFeedback(.success, trigger: model.solved)
    }

    private var challenge: some View {
        FittingScroll {
            VStack(spacing: Spacing.m) {
                header
                Spacer(minLength: Spacing.s)
                problem
                Spacer(minLength: Spacing.s)
                Spacer(minLength: 0)
                NumberPad(
                    canSubmit: model.canSubmit,
                    onDigit: { model.tap(digit: $0) },
                    onDelete: { model.deleteLast() },
                    onSubmit: { Task.immediate { await model.submit() } }
                )
                .sensoryFeedback(.impact(weight: .light), trigger: model.input) { old, new in !new.isEmpty || old.count == 1 }
                Button("Give me a different question") { model.skipProblem() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.s)
        }
        .overlay(alignment: .topTrailing) {
            if !model.isWake { closeButton }
        }
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
        .padding(.trailing, Spacing.m)
    }

    private var header: some View {
        VStack(spacing: Spacing.xs) {
            Text(title).font(Typography.title)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.78))
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Spacing.xl)
        .accessibilityElement(children: .combine)
    }

    private var title: LocalizedStringKey {
        if !model.isWake { return "Practice run" }
        return model.isStayAwakeCheck ? "Quick check" : "Wake up!"
    }

    private var subtitle: LocalizedStringKey {
        model.isWake
            ? "Solve \(model.remaining) more to switch off your alarm."
            : "Nothing rings and nothing is saved."
    }

    private var problem: some View {
        VStack(spacing: Spacing.xs) {
            Text(model.problem.text)
                .font(Typography.numerals(problemSize))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .contentTransition(reduceMotion ? .identity : .numericText())
                .animation(Motion.respecting(reduceMotion, Motion.step), value: model.problem)
                .accessibilityLabel(model.problem.spokenText)
            Text(model.input.isEmpty ? "?" : model.input)
                .font(Typography.numerals(answerSize))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.white.opacity(model.input.isEmpty ? 0.45 : 1))
                .frame(minWidth: 148, minHeight: 60)
                .padding(.horizontal, Spacing.m)
                .background(.black.opacity(0.55), in: .capsule)
                .overlay { wrongOutline }
                .modifier(ShakeEffect(count: reduceMotion ? 0 : model.wrongTick))
                .animation(.linear(duration: 0.4), value: model.wrongTick)
                .accessibilityLabel(model.input.isEmpty ? "No answer yet" : "Your answer \(model.input)")
        }
        .foregroundStyle(.white)
    }

    /// Flashes on each wrong answer; the phase restarts by itself, however fast answers follow.
    private var wrongOutline: some View {
        Capsule()
            .strokeBorder(Palette.danger, lineWidth: 2)
            .phaseAnimator([0.0, 1.0, 0.0], trigger: model.wrongTick) { outline, opacity in
                outline.opacity(opacity)
            } animation: { _ in .easeOut(duration: 0.3) }
            .accessibilityHidden(true)
    }
}
