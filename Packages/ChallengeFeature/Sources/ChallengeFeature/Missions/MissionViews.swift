import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

struct MathMissionView: View {
    let model: ChallengeViewModel
    let math: MathMission

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var problemSize = 56
    @ScaledMetric(relativeTo: .largeTitle) private var answerSize = 36

    var body: some View {
        VStack(spacing: Spacing.s) {
            Spacer(minLength: Spacing.xs)
            Text(math.problem.text)
                .font(Typography.numerals(problemSize))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .contentTransition(reduceMotion ? .identity : .numericText())
                .animation(Motion.respecting(reduceMotion, Motion.step), value: math.problem)
                .accessibilityLabel(math.problem.spokenText)
            answer
            Spacer(minLength: Spacing.l)
            NumberPad(
                canSubmit: math.canSubmit,
                onDigit: { digit in
                    math.tap(digit: digit)
                    Task { await model.noteActivity() }
                },
                onDelete: { math.deleteLast() },
                onSubmit: { Task.immediate { await model.submitAnswer() } }
            )
            .sensoryFeedback(.impact(weight: .light), trigger: math.input) { old, new in !new.isEmpty || old.count == 1 }
            Button("Give me a different question") { model.skipQuestion() }.buttonStyle(SecondaryButtonStyle())
        }
    }

    private var answer: some View {
        Text(math.input.isEmpty ? "?" : math.input)
            .font(Typography.numerals(answerSize))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(math.input.isEmpty ? Palette.textSecondary : Palette.text)
            .frame(minWidth: 148, minHeight: 56)
            .padding(.horizontal, Spacing.m)
            .background(Palette.canvas.opacity(0.75), in: .capsule)
            .overlay {
                Capsule()
                    .strokeBorder(Palette.danger, lineWidth: 2)
                    .phaseAnimator([0.0, 1.0, 0.0], trigger: model.mistakeTick) { outline, opacity in
                        outline.opacity(opacity)
                    } animation: { _ in .easeOut(duration: 0.3) }
                    .accessibilityHidden(true)
            }
            .modifier(ShakeEffect(count: reduceMotion ? 0 : model.mistakeTick))
            .animation(.linear(duration: 0.4), value: model.mistakeTick)
            .accessibilityLabel(math.input.isEmpty ? "No answer yet" : "Your answer \(math.input)")
    }
}

struct MemoryMissionView: View {
    let model: ChallengeViewModel
    let memory: MemoryMission

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        VStack(spacing: Spacing.m) {
            Spacer(minLength: Spacing.xs)
            Text(instruction)
                .font(Typography.title)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
                .animation(Motion.respecting(reduceMotion, Motion.step), value: memory.phase)
            Spacer(minLength: Spacing.m)
            grid
                .modifier(ShakeEffect(count: reduceMotion ? 0 : model.mistakeTick))
                .animation(.linear(duration: 0.4), value: model.mistakeTick)
            if memory.waitsForUser, memory.phase == .showing {
                Button("I've got it") { memory.startAnswering() }.buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Show it again") { memory.show() }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(memory.phase != .answering)
                    .opacity(memory.phase == .answering ? 1 : 0)
            }
        }
        .onAppear {
            memory.waitsForUser = voiceOver
            memory.show()
        }
        .onChange(of: memory.lit) { _, lit in
            guard memory.waitsForUser, !lit.isEmpty else { return }
            AccessibilityNotification.Announcement(memory.spokenTiles).post()
        }
        .sensoryFeedback(.selection, trigger: memory.found) { _, new in !new.isEmpty }
    }

    private var instruction: LocalizedStringKey {
        switch (memory.phase, memory.round.inOrder) {
        case (.showing, true): "Watch the order"
        case (.showing, false): "Remember these tiles"
        case (.answering, true): "Tap them in the same order"
        case (.answering, false): "Tap the tiles you saw"
        case (.judged, _): memory.wrongTile == nil ? "That's it" : "Not quite. Here's a new one."
        }
    }

    private var grid: some View {
        let side = memory.round.side
        return Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            ForEach(0..<side, id: \.self) { row in
                GridRow {
                    ForEach(0..<side, id: \.self) { column in tile(row * side + column) }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 340)
    }

    private func tile(_ index: Int) -> some View {
        let isOn = memory.lit.contains(index) || memory.found.contains(index)
        let isWrong = memory.wrongTile == index
        return Button { Task.immediate { await model.tapTile(index) } } label: {
            RoundedRectangle(cornerRadius: Radius.control)
                .fill(isWrong ? Palette.danger : isOn ? Palette.accent : Palette.card)
                .overlay(RoundedRectangle(cornerRadius: Radius.control).strokeBorder(Palette.text.opacity(0.08)))
                .overlay {
                    // Color alone doesn't say which is which.
                    if isWrong {
                        Image(systemName: "xmark")
                    } else if isOn {
                        Image(systemName: memory.phase == .showing ? "sun.max.fill" : "checkmark")
                    }
                }
                .font(.title2.weight(.semibold))
                .foregroundStyle(Palette.onAccent)
        }
        .buttonStyle(KeyButtonStyle())
        .animation(Motion.respecting(reduceMotion, .snappy(duration: 0.2)), value: isOn)
        .allowsHitTesting(memory.phase == .answering)
        .accessibilityLabel(memory.position(index))
        .accessibilityValue(isOn ? "Lit" : "")
    }
}

struct BarcodeMissionView: View {
    let model: ChallengeViewModel
    let barcode: BarcodeMission

    @Environment(\.openURL) private var openURL
    @State private var attempt = 0

    var body: some View {
        VStack(spacing: Spacing.m) {
            Spacer(minLength: Spacing.s)
            switch barcode.status {
            case .starting, .scanning, .matched: camera
            case .denied:
                problem("WakeDash can't use the camera", "Allow the camera in Settings, or solve math instead.") {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
            case .unavailable:
                problem(
                    "The camera isn't available",
                    "Another app may be using it. Try again, or solve math instead."
                ) {
                    Button("Try again") { attempt += 1 }
                }
            }
        }
        .task(id: attempt) { await model.scan() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            // The user may be back from allowing the camera in Settings.
            if barcode.status == .denied || barcode.status == .unavailable { attempt += 1 }
        }
        .onChange(of: barcode.wrongTick) { Task { await model.noteActivity() } }
        .sensoryFeedback(.warning, trigger: barcode.wrongTick)
    }

    private var camera: some View {
        VStack(spacing: Spacing.m) {
            ScannerFrame(preview: barcode.preview, isMatched: barcode.status == .matched)
                .frame(minHeight: 240, maxHeight: 360)
                .overlay {
                    if barcode.status == .starting { ProgressView().tint(.white) }
                }
                .overlay(alignment: .bottomTrailing) {
                    if barcode.hasTorch {
                        TorchButton(isOn: Binding(get: { barcode.isTorchOn }, set: { barcode.isTorchOn = $0 }))
                    }
                }
            Text(barcode.wrongTick == 0
                ? (barcode.target == nil
                    ? "Hold any barcode or QR code in front of the camera."
                    : "Hold the code in front of the camera.")
                : "That's a different code. Keep looking.")
                .font(.subheadline)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)
        }
    }

    private func problem(
        _ title: LocalizedStringKey, _ detail: LocalizedStringKey, @ViewBuilder action: () -> some View
    ) -> some View {
        VStack(spacing: Spacing.m) {
            Image(systemName: "camera.badge.ellipsis").font(.largeTitle).foregroundStyle(Palette.accent)
            Text(title).font(Typography.title)
            Text(detail).foregroundStyle(Palette.textSecondary)
            Button("Solve math instead") { Task { await model.useAlternative() } }.buttonStyle(PrimaryButtonStyle())
            action().buttonStyle(SoftButtonStyle())
        }
        .multilineTextAlignment(.center)
        .padding(Spacing.l)
        .cardBackground()
    }
}
