import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Chooses the mission and sets it up.
struct MissionSection: View {
    @Bindable var model: AlarmEditorViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Section {
            choices
            switch model.draft.mission {
            case .math, .memory:
                difficulty
                Stepper(value: $model.draft.problemCount, in: ChallengeLimits.problems) {
                    LabeledContent(model.draft.mission == .math ? "Questions" : "Rounds") {
                        Text(model.draft.problemCount, format: .number).monospacedDigit()
                    }
                }
                .sensoryFeedback(.selection, trigger: model.draft.problemCount)
            case .barcode:
                barcode
            }
        } header: {
            Text("Mission")
        } footer: {
            Text(footer)
        }
        .sensoryFeedback(.selection, trigger: model.draft.mission)
    }

    private var footer: LocalizedStringKey {
        switch model.draft.mission {
        case .math, .memory: "The alarm only stays off once you finish this."
        case .barcode where model.draft.acceptsAnyCode:
            "Any barcode or QR code stops the alarm, so keep them out of reach of your bed. If the camera fails, you can solve math instead."
        case .barcode where !model.draft.isComplete:
            "Scan the code to save this alarm. Pick something away from your bed, like your toothpaste."
        case .barcode:
            "Pick something away from your bed, like your toothpaste. If the camera fails, you can solve math instead."
        }
    }

    private var choices: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.xs)) : AnyLayout(HStackLayout(spacing: Spacing.xs))
        return layout {
            ForEach(Mission.allCases) { mission in
                let isOn = model.draft.mission == mission
                Button { model.draft.mission = mission } label: {
                    VStack(spacing: Spacing.xs) {
                        Image(systemName: mission.systemImage).font(.title2).frame(minHeight: 28)
                        Text(mission.title).font(.subheadline.weight(.medium))
                    }
                    .foregroundStyle(isOn ? Palette.onAccent : Palette.text)
                    .frame(maxWidth: .infinity, minHeight: 84)
                    .background(isOn ? Palette.accent : Palette.raised, in: .rect(cornerRadius: Radius.control))
                }
                .buttonStyle(KeyButtonStyle())
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(.vertical, Spacing.xxs)
    }

    private var difficulty: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Picker("Difficulty", selection: $model.draft.difficulty) {
                ForEach(Difficulty.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(example)
                .font(model.draft.mission == .math ? Typography.example : .subheadline)
                .foregroundStyle(Palette.textSecondary)
                .contentTransition(.opacity)
                .animation(Motion.step, value: model.difficulty)
        }
        .padding(.vertical, Spacing.xxs)
    }

    private var example: LocalizedStringKey {
        guard model.draft.mission == .memory else { return "\(model.difficulty.example)" }
        return switch model.difficulty {
        case .easy: "Remember 3 of 9 tiles"
        case .medium: "Remember 5 of 16 tiles"
        case .hard: "Remember 5 of 16 tiles, in order"
        }
    }

    @ViewBuilder
    private var barcode: some View {
        Picker("Code to scan", selection: $model.draft.acceptsAnyCode) {
            Text("One item").tag(false)
            Text("Any code").tag(true)
        }
        .pickerStyle(.segmented)
        .padding(.vertical, Spacing.xxs)
        if !model.draft.acceptsAnyCode { registeredCode }
    }

    @ViewBuilder
    private var registeredCode: some View {
        if let code = model.draft.barcode {
            LabeledContent("Item") {
                TextField("Toothpaste", text: Binding(
                    get: { model.draft.barcode?.name ?? "" },
                    set: { model.draft.barcode?.name = $0 }
                ))
                .multilineTextAlignment(.trailing)
                .submitLabel(.done)
                .accessibilityLabel("Name of the item")
            }
            LabeledContent("Code") {
                Text(code.payload)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .monospacedDigit()
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        Button(model.draft.barcode == nil ? "Scan a code" : "Scan another code", systemImage: "barcode.viewfinder") {
            model.registerBarcode()
        }
        .foregroundStyle(Palette.accent)
    }
}

struct BarcodeRegistrationView: View {
    @Bindable var model: BarcodeRegistration
    let onUse: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var attempt = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.l) {
                switch model.status {
                case .starting, .scanning:
                    ScannerFrame(preview: model.preview)
                        .overlay { if model.status == .starting { ProgressView().tint(.white) } }
                        .overlay(alignment: .bottomTrailing) { if model.hasTorch { TorchButton(isOn: $model.isTorchOn) } }
                    Text("Point the camera at a barcode or QR code on something you'll have to get up for.")
                        .foregroundStyle(Palette.textSecondary)
                case .found:
                    message("checkmark.circle.fill", "Got it", "Scan this code again in the morning to stop the alarm.")
                    Button("Use this code", action: onUse).buttonStyle(PrimaryButtonStyle())
                    Button("Scan again") { attempt += 1 }.buttonStyle(SecondaryButtonStyle())
                case .denied:
                    message("camera.badge.ellipsis", "WakeDash can't use the camera", "Allow the camera in Settings to scan codes.")
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                case .unavailable:
                    message("camera.badge.ellipsis", "The camera isn't available", "Another app may be using it.")
                    Button("Try again") { attempt += 1 }.buttonStyle(PrimaryButtonStyle())
                }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Palette.text)
            .padding(Spacing.l)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.canvas)
            .navigationTitle("Scan a code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() } }
            }
        }
        .task(id: attempt) { await model.run() }
        .sensoryFeedback(.success, trigger: model.code) { _, code in code != nil }
    }

    private func message(_ image: String, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        VStack(spacing: Spacing.s) {
            Spacer()
            Image(systemName: image).font(.system(size: 52)).foregroundStyle(Palette.accent)
            Text(title).font(Typography.title)
            Text(detail).foregroundStyle(Palette.textSecondary)
            Spacer()
        }
    }
}
