import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

public struct OnboardingView: View {
    @State private var model: OnboardingViewModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var headlineHeight: CGFloat = 220
    @State private var hasAppeared = false
    @State private var choosesTime = false

    public init(model: OnboardingViewModel) {
        _model = State(initialValue: model)
    }

    public var body: some View {
        GeometryReader { proxy in
            let top = proxy.safeAreaInsets.top
            let height = proxy.size.height + top + proxy.safeAreaInsets.bottom
            let scale = proxy.size.width / 390
            // Very large text goes through the whole sea, so Pebble makes room for it.
            let showsPebble = !dynamicTypeSize.isAccessibilitySize
            let level = max(height * 0.5, top + headlineHeight + (showsPebble ? 124 * scale : 24))
            ZStack(alignment: .top) {
                SeaScene(look(level: hasAppeared ? level : height * 0.8, scale: showsPebble ? scale : nil))
                    .ignoresSafeArea()
                    .animation(Motion.respecting(reduceMotion, Motion.tide), value: hasAppeared)
                    .animation(Motion.respecting(reduceMotion, Motion.tide), value: headlineHeight)
                FittingScroll {
                    VStack(alignment: .leading, spacing: 0) {
                        headline
                        Color.clear.frame(height: max(level - top - headlineHeight + 34, 0))
                        Text("Pebble holds on to you. When the alarm rings, pull Pebble back before the tide does the rest.")
                            .font(Typography.text(20, .semibold, relativeTo: .title3))
                            .foregroundStyle(Palette.onSea)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: Spacing.l)
                        controls
                    }
                    .padding(.horizontal, Spacing.l)
                    .padding(.bottom, Spacing.xs)
                }
            }
        }
        .onAppear { hasAppeared = true }
        .sheet(isPresented: $choosesTime) { timePicker }
    }

    /// - Parameter scale: `nil` leaves Pebble and the sun out.
    private func look(level: CGFloat, scale: CGFloat?) -> SeaLook {
        let isDark = colorScheme == .dark
        var look = SeaLook(level: level, light: isDark ? SeaLight.night : SeaLight.day)
        look.pebble.scale = scale ?? 0.001
        look.pebble.face = .oneEye
        look.pebble.kelp = model.isSaving ? 1 : 0.6
        look.sun = isDark || scale == nil ? 0 : 0.56
        look.sunX = 0.82
        return look
    }

    private var headline: some View {
        Text("Otters hold on\nso they do not\ndrift apart.")
            .font(Typography.text(46, .semibold, relativeTo: .largeTitle))
            .kerning(-1.6)
            .lineHeight(.multiple(factor: 1.08))
            .minimumScaleFactor(0.7)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(Palette.text)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, Spacing.l)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { headlineHeight = $0 }
    }

    private var controls: some View {
        let pair = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return VStack(spacing: 10) {
            pair {
                Button { choosesTime = true } label: { choice(Text(model.formattedTime)) }
                    .buttonStyle(SeaButtonStyle(.sea))
                    .accessibilityLabel("Time")
                    .accessibilityValue(model.formattedTime)
                Menu {
                    Picker("Repeat", selection: $model.rhythm) {
                        ForEach(OnboardingViewModel.Rhythm.allCases) { Text($0.title).tag($0) }
                    }
                } label: { choice(Text(model.rhythm.title)) }
                    .buttonStyle(SeaButtonStyle(.sea))
                    .accessibilityLabel("Repeat")
                    .accessibilityValue(Text(model.rhythm.title))
            }
            Button("Hold on until \(model.formattedTime)") { Task { await model.setAlarm() } }
                .buttonStyle(SeaButtonStyle(.light))
            Text("Next, allow alarms, so WakeDash can ring even when your iPhone is silent.")
                .font(Typography.footnote)
                .foregroundStyle(Palette.onSea)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("Look around first") { model.skip() }.buttonStyle(QuietButtonStyle(Palette.onSea))
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .disabled(model.isSaving)
    }

    private func choice(_ text: Text) -> some View {
        HStack(spacing: Spacing.xs) {
            text.lineLimit(1).minimumScaleFactor(0.7)
            Image(systemName: "chevron.up.chevron.down").font(.footnote.weight(.semibold))
        }
    }

    private var timePicker: some View {
        VStack(spacing: Spacing.xs) {
            HStack {
                Text("When do you get up?").font(Typography.title).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Done") { choosesTime = false }.buttonStyle(SeaButtonStyle(.primary, expands: false))
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            DatePicker("Time", selection: $model.time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
            Text("Drift off at \(model.bedtime) for \(model.sleepGoal) hours of sleep.")
                .font(Typography.detail)
                .foregroundStyle(Palette.textSecondary)
        }
        .foregroundStyle(Palette.text)
        .padding(Spacing.l)
        .presentationDetents([.height(390)])
        .presentationBackground(Palette.canvas)
        .presentationCornerRadius(Radius.sheet)
    }
}
