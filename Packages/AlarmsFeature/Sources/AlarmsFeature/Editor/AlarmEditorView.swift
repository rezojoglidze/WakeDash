import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Create or edit an alarm.
struct AlarmEditorView: View {
    @State private var model: AlarmEditorViewModel
    @State private var confirmsDelete = false
    @Environment(\.dismiss) private var dismiss

    init(model: AlarmEditorViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    timeSection
                    repeatSection
                    challengeSection
                    extrasSection
                    soundSection
                    Section("Label") {
                        TextField("Alarm label", text: $model.draft.label).submitLabel(.done)
                    }
                    if !model.isNew { deleteSection }
                }
                .listRowBackground(Palette.card)
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(model.isNew ? "New alarm" : "Edit alarm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", role: .confirm) {
                        Task.immediate { await model.save() }
                        dismiss()
                    }
                }
            }
        }
        // Swiping down would lose edits without a word.
        .interactiveDismissDisabled(model.draft != AlarmDraft(alarm: model.draft.original))
    }

    private var timeSection: some View {
        Section {
            DatePicker("Time", selection: $model.draft.time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
        } footer: {
            Label("Go to bed by \(model.bedtime) for \(model.sleepGoal) hours of sleep.", systemImage: "bed.double.fill")
        }
    }

    private var repeatSection: some View {
        Section {
            HStack(spacing: 6) {
                ForEach(WeekdayFormatting.orderedWeekdays(), id: \.self, content: weekdayButton)
            }
            .padding(.vertical, Spacing.xxs)
        } header: {
            Text("Repeat")
        } footer: {
            Text(WeekdayFormatting.summary(for: model.draft.weekdays.sorted()))
        }
        .sensoryFeedback(.selection, trigger: model.draft.weekdays)
    }

    private func weekdayButton(_ weekday: Int) -> some View {
        let isOn = model.draft.weekdays.contains(weekday)
        return Button { model.draft.toggle(weekday) } label: {
            Text(WeekdayFormatting.veryShortSymbol(for: weekday))
                .font(.subheadline.weight(.semibold))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(isOn ? Palette.onAccent : Color.primary)
                .background(isOn ? Palette.accent : Color.secondary.opacity(0.14), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(WeekdayFormatting.fullSymbol(for: weekday))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var challengeSection: some View {
        Section {
            Picker("Problems to solve", selection: $model.draft.problemCount) {
                ForEach(ChallengeLimits.minProblems...ChallengeLimits.maxProblems, id: \.self) { count in
                    Text("\(count) problems").tag(count)
                }
            }
            .pickerStyle(.segmented)
            Picker("Difficulty", selection: $model.draft.difficulty) {
                ForEach(Difficulty.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            LabeledContent("Example") {
                Text(model.example)
                    .font(Typography.example)
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .animation(Motion.step, value: model.example)
            }
            Button("Try the challenge", systemImage: "brain.head.profile") { model.tryChallenge() }
        } header: {
            Text("Wake-up challenge")
        } footer: {
            Text("The alarm only stays off once you solve these. Dismissing it any other way makes it ring again.")
        }
    }

    private var extrasSection: some View {
        Section {
            toggle(
                "Stay-awake check",
                "One more quick question a few minutes after you wake up.",
                isOn: $model.draft.stayAwakeCheck
            )
            toggle(
                "Tough love",
                "Re-rings every minute and never goes below medium difficulty.",
                isOn: $model.draft.toughLove
            )
        }
    }

    private func toggle(_ title: LocalizedStringKey, _ detail: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .tint(Palette.accent)
    }

    private var soundSection: some View {
        Section("Sound") {
            ForEach(AlarmSound.allCases) { sound in
                let isSelected = model.draft.sound == sound
                Button { model.draft.sound = sound } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(sound.title).foregroundStyle(Color.primary)
                            Text(sound.subtitle).font(.caption).foregroundStyle(Color.secondary)
                        }
                        Spacer()
                        Image(systemName: "checkmark")
                            .fontWeight(.semibold)
                            .foregroundStyle(Palette.accent)
                            .opacity(isSelected ? 1 : 0)
                            .accessibilityHidden(true)
                    }
                    .contentShape(.rect)
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: model.draft.sound)
    }

    private var deleteSection: some View {
        Section {
            Button("Delete alarm", role: .destructive) { confirmsDelete = true }
                .frame(maxWidth: .infinity)
                .confirmationDialog("Delete this alarm?", isPresented: $confirmsDelete, titleVisibility: .visible) {
                    Button("Delete", role: .destructive) {
                        Task.immediate { await model.delete() }
                        dismiss()
                    }
                }
        }
    }
}
