import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

public struct SettingsView: View {
    @State private var model: SettingsViewModel
    @Environment(\.openURL) private var openURL

    public init(model: SettingsViewModel) {
        _model = State(initialValue: model)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Group {
                    sleepSection
                    challengeSection
                    appearanceSection
                    permissionsSection
                    Section("About") { LabeledContent("Version", value: model.version) }
                }
                .listRowBackground(Palette.card)
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .navigationTitle("Settings")
        }
    }

    private var sleepSection: some View {
        Section {
            Stepper(value: $model.sleepGoal, in: Preferences.sleepGoalRange, step: 0.5) {
                LabeledContent("Sleep goal") {
                    Text("\(model.sleepGoal.formatted()) h").monospacedDigit()
                }
            }
            .sensoryFeedback(.selection, trigger: model.sleepGoal)
            .onChange(of: model.sleepGoal) { Task { await model.sleepGoalChanged() } }

            Toggle("Bedtime reminders", isOn: $model.bedtimeReminders)
                .tint(Palette.accent)
                .onChange(of: model.bedtimeReminders) { Task { await model.bedtimeRemindersChanged() } }
            if model.remindersAreBlocked {
                Label("Notifications are turned off for WakeDash in Settings.", systemImage: "bell.slash.fill")
                    .font(.footnote)
                    .foregroundStyle(Palette.danger)
            }
        } header: {
            Text("Sleep")
        } footer: {
            Text("WakeDash reminds you to wind down 30 minutes before the bedtime that gives you your sleep goal.")
        }
    }

    private var challengeSection: some View {
        Section {
            Picker("Mission", selection: $model.practiceMission) {
                // A barcode belongs to an alarm; its preview is the place to practice it.
                ForEach([Mission.math, .memory]) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .sensoryFeedback(.selection, trigger: model.practiceMission)
            Picker("Level", selection: $model.practiceDifficulty) {
                ForEach(Difficulty.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .sensoryFeedback(.selection, trigger: model.practiceDifficulty)
            Button("Start practicing", systemImage: "play.fill") { model.practice() }
                .foregroundStyle(Palette.accent)
        } header: {
            Text("Practice")
        } footer: {
            Text("Nothing rings and nothing is saved. Each alarm has its own mission and level.")
        }
    }

    private var appearanceSection: some View {
        Section("Appearance") {
            Picker("Theme", selection: $model.appearance) {
                ForEach(AppearanceMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var permissionsSection: some View {
        Section("Permissions") {
            LabeledContent("Alarms") {
                switch model.permission {
                case .authorized:
                    Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(Palette.success)
                case .denied:
                    Label("Denied", systemImage: "xmark.circle.fill").foregroundStyle(Palette.danger)
                case .notDetermined:
                    Text("Not asked yet").foregroundStyle(Palette.textSecondary)
                }
            }
            if model.permission == .notDetermined {
                Button("Allow alarms") { Task { await model.requestAlarmPermission() } }
                    .foregroundStyle(Palette.accent)
            }
            Button("Open system settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .foregroundStyle(Palette.accent)
        }
    }
}
