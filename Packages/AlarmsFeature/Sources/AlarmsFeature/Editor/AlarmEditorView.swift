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
                    MissionSection(model: model)
                    followUpSection
                    detailSection
                    if !model.isNew { deleteSection }
                }
                .listRowBackground(Palette.card)
            }
            .scrollContentBackground(.hidden)
            .background(Palette.canvas)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { previewButton }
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
                    .disabled(!model.draft.isComplete)
                }
            }
        }
        // Swiping down would lose edits without a word.
        .interactiveDismissDisabled(model.draft != AlarmDraft(alarm: model.draft.original))
        .onDisappear { model.stopSound() }
        .sheet(item: $model.registration) { registration in
            BarcodeRegistrationView(model: registration) { model.finishRegistration() }
        }
    }

    private var previewButton: some View {
        Button { model.preview() } label: {
            Label("Preview this alarm", systemImage: "play.fill")
                .font(.headline)
                .foregroundStyle(Palette.accent)
                .padding(.horizontal, Spacing.l)
                .frame(minHeight: 50)
                .glassEffect(.regular.interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .disabled(!model.draft.isComplete)
        .opacity(model.draft.isComplete ? 1 : 0.5)
        .padding(.bottom, Spacing.xs)
        .accessibilityHint("Rings now, exactly as it is set up here. Nothing is saved.")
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
                .foregroundStyle(isOn ? Palette.onAccent : Palette.text)
                .background(isOn ? Palette.accent : Palette.raised, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(WeekdayFormatting.fullSymbol(for: weekday))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var followUpSection: some View {
        Section {
            Picker("Wake-up check", selection: $model.draft.wakeCheckMinutes) {
                Text("Off").tag(Int?.none)
                ForEach(ChallengeLimits.wakeCheckChoices, id: \.self) { minutes in
                    Text("After \(minutes) min").tag(Int?.some(minutes))
                }
            }
            Toggle(isOn: $model.draft.toughLove) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tough love")
                    Text("Rings again every minute and never goes below medium difficulty.")
                        .font(.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            .tint(Palette.accent)
        } header: {
            Text("After you stop it")
        } footer: {
            Text("The check asks whether you're still up. Without an answer, the alarm rings again.")
        }
    }

    private var detailSection: some View {
        Section {
            NavigationLink {
                SoundPickerView(model: model)
            } label: {
                LabeledContent("Sound") { Text(model.draft.sound.title).foregroundStyle(Palette.textSecondary) }
            }
            LabeledContent("Label") {
                TextField("Alarm", text: $model.draft.label)
                    .multilineTextAlignment(.trailing)
                    .submitLabel(.done)
                    .accessibilityLabel("Alarm label")
            }
        }
    }

    private var deleteSection: some View {
        Section {
            Button("Delete alarm", role: .destructive) { confirmsDelete = true }
                .foregroundStyle(Palette.danger)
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
