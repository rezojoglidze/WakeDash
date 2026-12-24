import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// The collection of tones. Tapping one selects it and plays it.
struct SoundPickerView: View {
    let model: AlarmEditorViewModel

    var body: some View {
        List {
            ForEach(AlarmSound.Mood.allCases) { mood in
                Section {
                    ForEach(mood.sounds, content: row)
                } header: {
                    Text(mood.title)
                }
            }
            .listRowBackground(Palette.card)
        }
        .scrollContentBackground(.hidden)
        .background(Palette.canvas)
        .navigationTitle("Sound")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { model.stopSound() }
        .sensoryFeedback(.selection, trigger: model.draft.sound)
    }

    private func row(_ sound: AlarmSound) -> some View {
        let isSelected = model.draft.sound == sound
        let isPlaying = model.playingSound == sound
        return Button { model.choose(sound) } label: {
            HStack(spacing: Spacing.s) {
                Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(isPlaying ? Palette.onAccent : Palette.accent)
                    .frame(width: 40, height: 40)
                    .background(isPlaying ? Palette.accent : Palette.raised, in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(sound.title).font(.body.weight(.medium))
                    Text(sound.subtitle).font(.subheadline).foregroundStyle(Palette.textSecondary)
                }
                Spacer()
                Image(systemName: "checkmark")
                    .fontWeight(.semibold)
                    .foregroundStyle(Palette.accent)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, Spacing.xxs)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isPlaying ? "Stops the sound" : "Selects and plays the sound")
    }
}
