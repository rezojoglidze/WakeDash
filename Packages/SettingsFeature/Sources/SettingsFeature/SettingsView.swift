import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

public struct SettingsView: View {
    @State private var model: SettingsViewModel
    private let onClose: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(model: SettingsViewModel, onClose: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onClose = onClose
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                places
                    .padding(.horizontal, Spacing.l)
                    .padding(.bottom, Spacing.l)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background { sky.padding(.top, -1000) }
                VStack(alignment: .leading, spacing: 0) {
                    sleep
                    morning
                    permissions
                    SheetRow(Text("Appearance")) {
                        Picker("Appearance", selection: $model.appearance) {
                            ForEach(AppearanceMode.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                        .tint(Palette.text)
                    }
                    language
                    practice
                    Text("No account, no ads. It all stays on this iPhone.\nWakeDash \(model.version)")
                        .font(Typography.footnote)
                        .foregroundStyle(Palette.textSecondary)
                        .padding(.vertical, Spacing.l)
                }
                .padding(.horizontal, Spacing.l)
                .padding(.top, Spacing.xs)
            }
        }
        .contentMargins(.top, 74, for: .scrollContent)
        .background(Palette.canvas)
        .overlay(alignment: .top) {
            HStack {
                Text("Settings").font(Typography.hero).accessibilityAddTraits(.isHeader)
                Spacer()
                IconButton("Close", systemImage: "xmark", role: .plain, action: onClose)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.xs)
            .background { sky.ignoresSafeArea() }
        }
        .foregroundStyle(Palette.text)
        .animation(Motion.step, value: model.place)
    }

    private var sky: some View { model.place.swatch(isDark: colorScheme == .dark).sky }

    private var places: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Where does Pebble float?").font(Typography.headline)
            HStack(spacing: 10) {
                ForEach(SeaPlace.allCases) { place in
                    Button { model.place = place } label: {
                        PlaceCard(place: place, isSelected: model.place == place).frame(maxWidth: 160)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel(Text(place.title))
                    .accessibilityAddTraits(model.place == place ? .isSelected : [])
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .sensoryFeedback(.selection, trigger: model.place)
        }
    }

    @ViewBuilder
    private var sleep: some View {
        SheetRow(Text("Sleep goal")) {
            HStack(spacing: Spacing.s) {
                Text("\(model.sleepGoal.formatted(.number.locale(.app))) h")
                    .font(Typography.callout.monospacedDigit())
                    .contentTransition(.numericText())
                    .animation(Motion.press, value: model.sleepGoal)
                    .accessibilityHidden(true)
                Stepper("Sleep goal", value: $model.sleepGoal, in: Preferences.sleepGoalRange, step: 0.5)
                    .labelsHidden()
                    .accessibilityValue("\(model.sleepGoal.formatted(.number.locale(.app))) hours")
            }
        }
        .sensoryFeedback(.selection, trigger: model.sleepGoal)
        .onChange(of: model.sleepGoal) { Task { await model.sleepGoalChanged() } }

        SheetRow(
            Text("Drift-off call"),
            detail: model.remindersAreBlocked
                ? Text("Notifications are switched off for WakeDash.").foregroundStyle(Palette.danger)
                : Text("30 minutes before the bedtime for your sleep goal")
        ) {
            Toggle("Drift-off call", isOn: $model.bedtimeReminders).labelsHidden().tint(Palette.success)
        }
        .onChange(of: model.bedtimeReminders) { Task { await model.bedtimeRemindersChanged() } }
    }

    private var morning: some View {
        SheetRow(Text("Type the sums"), detail: Text("Keys instead of stones")) {
            Toggle("Type the sums", isOn: $model.usesNumberKeys).labelsHidden().tint(Palette.success)
        }
    }

    private var permissions: some View {
        SheetRow(Text("Alarms and camera"), detail: permissionDetail) {
            if model.permission == .notDetermined {
                Button("Allow") { Task { await model.requestAlarmPermission() } }
                    .buttonStyle(QuietButtonStyle(Palette.text))
                    .accessibilityLabel("Allow alarms")
            } else {
                Button("Open") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(QuietButtonStyle(Palette.text))
                .accessibilityLabel("Open system settings")
            }
        }
    }

    private var permissionDetail: Text {
        switch model.permission {
        case .authorized: Text("Alarms are allowed")
        case .denied: Text("Alarms are switched off, so nothing rings").foregroundStyle(Palette.danger)
        case .notDetermined: Text("Not asked yet")
        }
    }

    private var language: some View {
        SheetRow(Text("Language")) {
            Picker("Language", selection: $model.language) {
                ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .tint(Palette.text)
        }
        .onChange(of: model.language) { Task { await model.languageChanged() } }
    }

    private var practice: some View {
        VStack(alignment: .leading, spacing: 10) {
            SheetRow(Text("Practice with Pebble"), detail: Text("Nothing rings and nothing is saved."))
            // A barcode belongs to an alarm; rehearsing that alarm is the place to practice it.
            ChoiceBar(selection: $model.practiceMission, values: [.math, .memory]) { Text($0.title) }
            ChoiceBar(selection: $model.practiceDifficulty, values: Difficulty.allCases) { Text($0.title) }
            Button("Start practicing") { model.practice() }.buttonStyle(SeaButtonStyle(.soft))
        }
    }
}
