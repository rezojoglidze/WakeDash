import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

public struct OnboardingView: View {
    @State private var model: OnboardingViewModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var headlineSize = 44
    @ScaledMetric(relativeTo: .largeTitle) private var demoSize = 56
    @State private var hasAppeared = false

    public init(model: OnboardingViewModel) {
        _model = State(initialValue: model)
    }

    public var body: some View {
        ZStack {
            SkyScene(sunrise: hasAppeared ? sunrise : 0, dash: hasAppeared ? model.progress : 0, horizon: horizon,
                     daylight: model.isMorning ? 1 : 0)
                .ignoresSafeArea()
                .animation(Motion.respecting(reduceMotion, Motion.sunrise), value: sunrise)
                .animation(Motion.respecting(reduceMotion, Motion.sunrise), value: hasAppeared)

            FittingScroll {
                VStack(spacing: Spacing.l) {
                    headline
                    Spacer(minLength: model.step == .firstAlarm ? Spacing.l : 150)
                    controls
                }
                .padding(.horizontal, Spacing.l)
                .padding(.top, Spacing.xl + Spacing.l)
                .padding(.bottom, Spacing.xs)
            }
        }
        .overlay(alignment: .topTrailing) {
            if model.step != .firstAlarm {
                Button("Skip") { model.skip() }
                    .buttonStyle(SecondaryButtonStyle())
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .padding(.trailing, Spacing.l)
            }
        }
        .foregroundStyle(Palette.text)
        .animation(Motion.respecting(reduceMotion, Motion.step), value: model.step)
        .environment(\.colorScheme, model.isMorning ? .light : .dark)
        .onAppear { hasAppeared = true }
        .sensoryFeedback(.error, trigger: model.wrongTick)
        .sensoryFeedback(trigger: model.step) { _, step in step == .solved ? .success : .selection }
    }

    /// Large text reaches down to the horizon, so the sun stays low enough not to shine through it.
    private var sunrise: Double {
        dynamicTypeSize.isAccessibilitySize ? min(model.sunrise, 0.35) : model.sunrise
    }

    /// Moves up to make room for the time picker, and out of the way of very large text.
    private var horizon: Double {
        if dynamicTypeSize.isAccessibilitySize { return model.step == .firstAlarm ? 0.53 : 0.72 }
        return model.step == .firstAlarm ? 0.42 : 0.5
    }

    // MARK: - Headline

    private var headline: some View {
        VStack(spacing: Spacing.s) {
            Text(title)
                .font(Typography.display(headlineSize))
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(.title3)
                .foregroundStyle(Palette.textSecondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .id(model.step)
        .transition(.opacity)
        .accessibilityElement(children: .combine)
    }

    private var title: LocalizedStringKey {
        switch model.step {
        case .tryIt: "Don't snooze.\nDash."
        case .solved: "You're up."
        case .firstAlarm: "When do you\nget up?"
        }
    }

    private var detail: LocalizedStringKey {
        switch model.step {
        case .tryIt: "The alarm that keeps ringing until you solve it."
        case .solved: "Stop it without solving, and it rings again."
        case .firstAlarm: "Bed by \(model.bedtime) gives you \(model.sleepGoal) hours of sleep."
        }
    }

    // MARK: - Controls

    @ViewBuilder
    private var controls: some View {
        switch model.step {
        case .tryIt: demo.transition(.opacity)
        case .solved: solved.transition(.opacity)
        case .firstAlarm: firstAlarm.transition(.opacity)
        }
    }

    private var demo: some View {
        VStack(spacing: Spacing.m) {
            Text("Try it. Raise the sun.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Palette.textSecondary)
            Text(model.demo.text)
                .font(Typography.numerals(demoSize))
                .accessibilityLabel(model.demo.spokenText)
                .modifier(ShakeEffect(count: reduceMotion ? 0 : model.wrongTick))
                .animation(.linear(duration: 0.4), value: model.wrongTick)
            HStack(spacing: Spacing.s) {
                ForEach(model.choices, id: \.self) { choice in
                    Button { model.answer(choice) } label: {
                        Text(choice, format: .number)
                            .font(Typography.figure)
                            .frame(maxWidth: .infinity, minHeight: 72)
                            .keySurface()
                    }
                    .buttonStyle(KeyButtonStyle())
                }
            }
        }
        .padding(.bottom, Spacing.xl)
    }

    private var solved: some View {
        VStack(spacing: Spacing.m) {
            Text("Solve math, repeat a pattern or scan your toothpaste. You choose for every alarm.")
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("Set my first alarm") { model.chooseTime() }
                .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.bottom, Spacing.xl)
    }

    private var firstAlarm: some View {
        VStack(spacing: Spacing.s) {
            DatePicker("Time", selection: $model.time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(height: 150)
                .clipped()
            Picker("Repeat", selection: $model.rhythm) {
                ForEach(OnboardingViewModel.Rhythm.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Button("Wake me at \(model.formattedTime)") { Task { await model.setAlarm() } }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.isSaving)
                .padding(.top, Spacing.xxs)
            Text("Next, allow alarms so WakeDash can ring even when your phone is on silent.")
                .font(.footnote)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("Not now") { model.skip() }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(model.isSaving)
        }
    }
}
