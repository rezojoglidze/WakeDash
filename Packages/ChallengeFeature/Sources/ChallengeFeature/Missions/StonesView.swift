import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Sums are built from stones of 50, 10 and 1. That can't be guessed, and it wakes the hands as well.
struct StonesView: View {
    let model: ChallengeViewModel
    let math: MathMission
    let waterline: CGFloat
    let onActivity: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The pile on its way to Pebble, after a right answer.
    @State private var given: [Int] = []
    @State private var hasLeft = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 0) {
                    ProblemText(problem: math.problem)
                    total.padding(.top, Spacing.m)
                }
                // Large already, and Pebble needs the room below.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .padding(.horizontal, Spacing.l)
                StonePile(stones: math.pile, height: max(waterline - 110, 120))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 14)
                StonePile(stones: given, height: max(waterline - 110, 120), isMoving: false)
                    .scaleEffect(hasLeft ? 0.2 : 1, anchor: .bottom)
                    .offset(x: hasLeft ? -200 : 0, y: hasLeft ? -20 : 0)
                    .opacity(hasLeft ? 0 : 1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 14)
                    .accessibilityHidden(true)
            }
            .frame(height: max(waterline, 200))
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    choice(50, width: 118, height: 74, color: .gold, feedback: .heavy)
                    choice(10, width: 98, height: 64, color: .coral, feedback: .medium)
                    choice(1, width: 74, height: 54, color: .slate, feedback: .light)
                }
                HStack(spacing: 10) {
                    Button {
                        withAnimation(Motion.press) { math.takeStone() }
                        note()
                    } label: {
                        // A long word shrinks rather than being split in the middle.
                        Text("Take one").lineLimit(1).minimumScaleFactor(0.5)
                    }
                    .buttonStyle(SeaButtonStyle(.sea))
                    .frame(maxWidth: 124)
                    .disabled(math.pile.isEmpty)
                    Button("Give it to Pebble", action: give)
                        .buttonStyle(SeaButtonStyle(.amber))
                        .disabled(!math.canSubmit)
                        .accessibilityHint("Submits the answer")
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, Spacing.l)
            .padding(.top, 34)
            Spacer(minLength: 0)
        }
    }

    private var total: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(math.answer ?? 0, format: .number)
                .font(Typography.numerals(76, .semibold))
                .kerning(-3)
                .contentTransition(reduceMotion ? .identity : .numericText())
                .animation(Motion.respecting(reduceMotion, Motion.press), value: math.pile)
            Text(model.mistakeTick > 0 && math.pile.isEmpty ? "Not a match. The tide pulls." : "stacked")
                .font(Typography.callout)
        }
        .modifier(ShakeEffect(count: reduceMotion ? 0 : model.mistakeTick))
        .animation(.linear(duration: 0.4), value: model.mistakeTick)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stacked: \(math.answer ?? 0)")
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func choice(
        _ value: Int, width: CGFloat, height: CGFloat, color: StoneColor, feedback: SensoryFeedback.Weight
    ) -> some View {
        Button {
            math.add(stone: value)
            note()
        } label: {
            Stone(color) { Text(value, format: .number).font(Typography.fixed(height * 0.44, .semibold)) }
                .frame(maxWidth: width)
                .frame(height: height)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 92)
                .background(Palette.inTheSea, in: .rect(cornerRadius: Radius.card))
                .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Add \(value)")
        .sensoryFeedback(.impact(weight: feedback), trigger: math.pile.count { $0 == value }) { old, new in new > old }
    }

    private func note() {
        onActivity()
        Task { await model.noteActivity() }
    }

    private func give() {
        let pile = math.pile, solved = model.solved
        Task.immediate {
            await model.submitAnswer()
            guard model.solved > solved, !reduceMotion else { return }
            hasLeft = false
            given = pile
            withAnimation(.timingCurve(0.5, -0.3, 0.7, 1, duration: 0.6)) { hasLeft = true } completion: { given = [] }
        }
    }
}

/// The question in large digits.
struct ProblemText: View {
    let problem: MathProblem

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var size = 82

    var body: some View {
        Text(problem.text)
            .font(Typography.numerals(min(size, 100)))
            .kerning(-2.5)
            .lineLimit(1)
            .minimumScaleFactor(0.45)
            .contentTransition(reduceMotion ? .identity : .numericText())
            .animation(Motion.respecting(reduceMotion, Motion.step), value: problem)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(problem.spokenText)
    }
}

/// Stones on top of each other, standing on the water.
private struct StonePile: View {
    let stones: [Int]
    let height: CGFloat
    var isMoving = true

    /// The n-th stone of a value keeps its identity when heavier ones are put under it.
    private var items: [(id: String, value: Int, index: Int)] {
        var counts: [Int: Int] = [:]
        return stones.enumerated().map { index, value in
            counts[value, default: 0] += 1
            return ("\(value)-\(counts[value, default: 0])", value, index)
        }
    }

    private static func size(_ value: Int) -> CGSize {
        switch value {
        case 50: CGSize(width: 138, height: 46)
        case 10: CGSize(width: 112, height: 32)
        default: CGSize(width: 66, height: 22)
        }
    }

    var body: some View {
        let full = stones.reduce(0) { $0 + Self.size($1).height - 3 }
        let scale = min(1, height / max(full, 1))
        VStack(spacing: -3 * scale) {
            ForEach(items.reversed(), id: \.id) { item in
                let size = Self.size(item.value)
                Stone(item.value == 50 ? .gold : item.value == 10 ? .coral : .slate) {
                    Text(item.value, format: .number).font(Typography.fixed(max(size.height * scale * 0.52, 9), .semibold))
                }
                .frame(width: size.width, height: size.height * scale)
                .offset(x: item.index.isMultiple(of: 2) ? -4 : 4)
                .modifier(Dropping(isOn: isMoving))
                .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
        }
        .frame(width: 146)
        .animation(Motion.press, value: scale)
        .accessibilityHidden(true)
    }
}

/// Falls in from above and lands with its weight.
private struct Dropping: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasAppeared = false
    let isOn: Bool

    private struct Frame {
        var y = -340.0
        var width = 0.92
        var height = 1.1
    }

    func body(content: Content) -> some View {
        if isOn, !reduceMotion {
            content
                .keyframeAnimator(initialValue: Frame(), trigger: hasAppeared) { stone, frame in
                    stone.scaleEffect(x: frame.width, y: frame.height, anchor: .bottom).offset(y: frame.y)
                } keyframes: { _ in
                    KeyframeTrack(\.y) {
                        LinearKeyframe(0, duration: 0.3, timingCurve: .easeIn)
                        CubicKeyframe(-14, duration: 0.1)
                        CubicKeyframe(0, duration: 0.1)
                    }
                    KeyframeTrack(\.width) {
                        LinearKeyframe(0.94, duration: 0.28)
                        LinearKeyframe(1.14, duration: 0.05)
                        CubicKeyframe(0.97, duration: 0.09)
                        CubicKeyframe(1.04, duration: 0.09)
                        CubicKeyframe(1, duration: 0.08)
                    }
                    KeyframeTrack(\.height) {
                        LinearKeyframe(1.08, duration: 0.28)
                        LinearKeyframe(0.76, duration: 0.05)
                        CubicKeyframe(1.05, duration: 0.09)
                        CubicKeyframe(0.95, duration: 0.09)
                        CubicKeyframe(1, duration: 0.08)
                    }
                }
                .onAppear { hasAppeared = true }
        } else {
            content
        }
    }
}

/// The same sums, typed.
struct KeysView: View {
    let model: ChallengeViewModel
    let math: MathMission
    let waterline: CGFloat
    let onActivity: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .trailing, spacing: 0) {
                ProblemText(problem: math.problem)
                Text(math.input.isEmpty ? "?" : math.input)
                    .font(Typography.numerals(72, .semibold))
                    .kerning(-2.5)
                    .foregroundStyle(math.input.isEmpty ? Palette.onSeaSecondary : Palette.amber)
                    .modifier(ShakeEffect(count: reduceMotion ? 0 : model.mistakeTick))
                    .animation(.linear(duration: 0.4), value: model.mistakeTick)
                    .accessibilityLabel(math.input.isEmpty ? "No answer yet" : "Your answer \(math.input)")
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.l)
            .frame(height: max(waterline, 150))
            StoneKeys(
                canSubmit: math.canSubmit,
                onDigit: { digit in
                    math.tap(digit: digit)
                    onActivity()
                    Task { await model.noteActivity() }
                },
                onDelete: { math.deleteLast() },
                onSubmit: { Task.immediate { await model.submitAnswer() } }
            )
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, Spacing.l)
            .padding(.top, 40)
            .sensoryFeedback(.impact(weight: .light), trigger: math.input) { old, new in !new.isEmpty || old.count == 1 }
            Spacer(minLength: 0)
        }
    }
}
