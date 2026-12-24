import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// One question of the editor, in front of the sea with the time still in sight.
struct EditorSheetView: View {
    let sheet: EditorSheet
    @Bindable var model: AlarmEditorViewModel
    /// Leaves the time visible above it. `nil` takes what the system gives.
    let height: CGFloat?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Very large text gets the system's wheel, because there the time isn't one itself.
    private var typesTime: Bool { !dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Spacing.s) {
                Text(title)
                    .font(Typography.title)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Done") { dismiss() }.buttonStyle(SeaButtonStyle(.primary, expands: false))
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.m)
            ScrollView {
                content
                    .padding(.horizontal, Spacing.l)
                    .padding(.bottom, Spacing.l)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(Palette.text)
        .presentationDetents(detents)
        .presentationBackground(Palette.canvas)
        .presentationCornerRadius(Radius.sheet)
        .presentationDragIndicator(.hidden)
        .presentationBackgroundInteraction(height == nil ? .disabled : .enabled)
        .sheet(item: $model.registration) { registration in
            BarcodeRegistrationView(model: registration) { model.finishRegistration() }
        }
    }

    private var detents: Set<PresentationDetent> {
        if sheet == .time { return [.height(typesTime ? ClockStyle.hasPeriod ? 484 : 422 : 330)] }
        return height.map { [.height($0), .large] } ?? [.large]
    }

    private var title: LocalizedStringKey {
        switch sheet {
        case .time: typesTime ? "Type the time" : "What time?"
        case .mornings: "Which mornings?"
        case .mission: "Bring Pebble back"
        case .sound: "Morning sound"
        case .after: "And after that?"
        }
    }

    @ViewBuilder
    private var content: some View {
        switch sheet {
        case .time where typesTime: TypeTimeForm(model: model) { dismiss() }
        case .time:
            DatePicker("Time", selection: $model.draft.time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
        case .mornings: MorningsForm(model: model)
        case .mission: MissionForm(model: model)
        case .sound: SoundForm(model: model)
        case .after: AfterForm(model: model)
        }
    }
}

// MARK: - Type the time

/// The exact way to set a time. The one above the sheet changes with every digit.
private struct TypeTimeForm: View {
    @Bindable var model: AlarmEditorViewModel
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var typed = TypedTime(hasPeriod: ClockStyle.hasPeriod)
    /// The time and the half of the day when the first digit was typed.
    @State private var before: Int?
    @State private var isAfternoon = false
    @State private var mistakes = 0

    var body: some View {
        VStack(spacing: Spacing.m) {
            if ClockStyle.hasPeriod {
                ChoiceBar(selection: half, values: [false, true]) {
                    Text($0 ? Calendar.app.pmSymbol : Calendar.app.amSymbol)
                }
            }
            StoneKeys(
                canSubmit: true, submitTitle: "Set", submitLabel: "Set the time",
                onDigit: { digit in if typed.add(digit) { apply() } else { mistakes += 1 } },
                onDelete: {
                    typed.deleteLast()
                    apply()
                },
                onSubmit: onDone
            )
            .modifier(ShakeEffect(count: reduceMotion ? 0 : mistakes))
            .animation(.linear(duration: 0.4), value: mistakes)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onAppear {
            guard before == nil else { return }
            before = model.minutes
            isAfternoon = model.hour >= 12
        }
        .sensoryFeedback(.impact(weight: .light), trigger: typed)
        .sensoryFeedback(.error, trigger: mistakes)
    }

    private var half: Binding<Bool> {
        Binding {
            model.hour >= 12
        } set: {
            isAfternoon = $0
            model.hour = model.hour % 12 + ($0 ? 12 : 0)
        }
    }

    private func apply() {
        guard let minutes = typed.minutes(isAfternoon: isAfternoon) ?? before else { return }
        model.minutes = minutes
    }
}

// MARK: - Which mornings?

private struct MorningsForm: View {
    @Bindable var model: AlarmEditorViewModel

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Comes back when "Every week" is chosen again.
    @State private var lastWeekdays: Set<Int> = [2, 3, 4, 5, 6]
    @State private var now = Date.now

    var body: some View {
        VStack(spacing: Spacing.m) {
            HStack(spacing: 5) {
                ForEach(WeekdayFormatting.orderedWeekdays(), id: \.self, content: column)
            }
            .frame(height: 210)
            .sensoryFeedback(.selection, trigger: model.draft.weekdays)
            ChoiceBar(selection: repeats, values: [true, false]) { Text($0 ? "Every week" : "Just once") }
            if model.draft.weekdays.isEmpty {
                Text(once).font(Typography.detail).foregroundStyle(Palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                skipping
            }
        }
    }

    private var repeats: Binding<Bool> {
        Binding {
            !model.draft.weekdays.isEmpty
        } set: { repeats in
            if !model.draft.weekdays.isEmpty { lastWeekdays = model.draft.weekdays }
            model.draft.weekdays = repeats ? lastWeekdays : []
        }
    }

    private var once: String {
        guard let date = model.nextRing(after: now) else { return "" }
        return String(app: "Rings on \(date.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(.app))), and then never again.")
    }

    private func column(_ weekday: Int) -> some View {
        let isOn = model.draft.weekdays.contains(weekday)
        return Button { model.draft.toggle(weekday) } label: {
            TideColumn(
                isOn ? model.isSkipped(weekday, now: now) ? .low : .high : .none,
                label: WeekdayFormatting.veryShortSymbol(for: weekday)
            )
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(WeekdayFormatting.fullSymbol(for: weekday))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder
    private var skipping: some View {
        VStack(spacing: 0) {
            if let next = model.nextRing(after: now) {
                let day = next.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(.app))
                SheetRow(Text("Skip \(day)"), detail: Text("Low tide for one day, then back by itself")) {
                    Toggle("Skip \(day)", isOn: Binding(
                        get: { model.isSkippingNext(at: now) }, set: { model.skipNext($0, now: now) }
                    ))
                    .labelsHidden()
                    .tint(Palette.success)
                }
            }
            SheetRow(Text("Skip a longer stretch"), detail: Text("For holidays, until a date you pick")) {
                Toggle("Skip a longer stretch", isOn: Binding(
                    get: { model.stretchEnd(at: now) != nil },
                    set: { model.skip(until: $0 ? now.addingTimeInterval(7 * 86_400) : nil) }
                ))
                .labelsHidden()
                .tint(Palette.success)
            }
            if let end = model.stretchEnd(at: now) {
                DatePicker(
                    "First morning back", selection: Binding(get: { end }, set: { model.skip(until: $0) }),
                    in: now.addingTimeInterval(86_400)..., displayedComponents: .date
                )
                .font(Typography.callout)
                .tint(Palette.success)
                .padding(.vertical, Spacing.xs)
            }
        }
    }
}

// MARK: - Bring Pebble back

private struct MissionForm: View {
    @Bindable var model: AlarmEditorViewModel

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            cards
            switch model.draft.mission {
            case .math, .memory:
                ChoiceBar(selection: $model.draft.difficulty, values: Difficulty.allCases) { Text($0.title) }
                Text(example)
                    .font(Typography.callout)
                    .foregroundStyle(Palette.textSecondary)
                    .contentTransition(.opacity)
                    .animation(Motion.step, value: model.difficulty)
            case .barcode: barcode
            }
            VStack(spacing: 0) {
                if model.draft.mission != .barcode {
                    SheetRow(Text(model.draft.mission == .math ? "How many sums" : "How many rounds")) {
                        HStack(spacing: Spacing.s) {
                            Text(model.draft.problemCount, format: .number)
                                .font(Typography.numerals(28, .semibold))
                                .contentTransition(.numericText())
                                .animation(Motion.press, value: model.draft.problemCount)
                                .accessibilityHidden(true)
                            Stepper("How many", value: $model.draft.problemCount, in: ChallengeLimits.problems)
                                .labelsHidden()
                                .accessibilityValue("\(model.draft.problemCount)")
                        }
                    }
                    .sensoryFeedback(.selection, trigger: model.draft.problemCount)
                }
                SheetRow(
                    Text("Strong current"), detail: Text("Rings again every minute and never goes below medium.")
                ) {
                    Toggle("Strong current", isOn: $model.draft.toughLove).labelsHidden().tint(Palette.success)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.draft.mission)
    }

    private var cards: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            ForEach(Mission.allCases) { mission in
                let isOn = model.draft.mission == mission
                Button { model.draft.mission = mission } label: {
                    VStack(spacing: Spacing.xs) {
                        MissionPicture(mission: mission).frame(height: 62)
                        Text(mission.title).font(Typography.headline).lineLimit(1).minimumScaleFactor(0.7)
                        Text(summary(mission))
                            .font(Typography.footnote)
                            .foregroundStyle(Palette.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, Spacing.xs)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(Palette.raised, in: .rect(cornerRadius: Radius.card))
                    .overlay {
                        if isOn { RoundedRectangle(cornerRadius: Radius.card).strokeBorder(Palette.accent, lineWidth: 3) }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func summary(_ mission: Mission) -> LocalizedStringKey {
        switch mission {
        case .math: "Build sums from stones"
        case .memory: "Remember the shells"
        case .barcode: "Find a barcode"
        }
    }

    private var example: LocalizedStringKey {
        guard model.draft.mission == .memory else { return "Like \(model.difficulty.example)" }
        return switch model.difficulty {
        case .easy: "3 pearls in 9 shells"
        case .medium: "5 pearls in 16 shells"
        case .hard: "5 pearls in 16 shells, in order"
        }
    }

    @ViewBuilder
    private var barcode: some View {
        ChoiceBar(selection: $model.draft.acceptsAnyCode, values: [false, true]) { Text($0 ? "Any code" : "One item") }
        if model.draft.acceptsAnyCode {
            Text("Any barcode or QR code stops the alarm, so keep them out of reach of your bed. If the camera fails, you can solve sums instead.")
                .font(Typography.detail)
                .foregroundStyle(Palette.textSecondary)
        } else {
            if let code = model.draft.barcode {
                VStack(spacing: 0) {
                    SheetRow(Text("Item")) {
                        TextField("Toothpaste", text: Binding(
                            get: { model.draft.barcode?.name ?? "" },
                            set: { model.draft.barcode?.name = $0 }
                        ))
                        .font(Typography.callout)
                        .multilineTextAlignment(.trailing)
                        .submitLabel(.done)
                        .accessibilityLabel("Name of the item")
                    }
                    SheetRow(Text("Code")) {
                        Text(code.payload)
                            .font(Typography.detail.monospacedDigit())
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
            }
            Text("Pick something away from your bed, like your toothpaste. If the camera fails, you can solve sums instead.")
                .font(Typography.detail)
                .foregroundStyle(Palette.textSecondary)
            Button(model.draft.barcode == nil ? "Scan a code" : "Scan another code") { model.registerBarcode() }
                .buttonStyle(SeaButtonStyle(model.draft.barcode == nil ? .primary : .soft))
        }
    }
}

/// A small drawing of what has to be done.
private struct MissionPicture: View {
    let mission: Mission

    var body: some View {
        Group {
            switch mission {
            case .math:
                VStack(spacing: -2) {
                    Stone(.slate) { Color.clear }.frame(width: 30, height: 14)
                    Stone(.coral) { Color.clear }.frame(width: 50, height: 20)
                    Stone(.gold) { Color.clear }.frame(width: 68, height: 28)
                }
            case .memory: ShellView(.pearl(nil), color: .coral).frame(width: 64)
            case .barcode: MaskFrame(preview: nil).frame(width: 84)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Morning sound

private struct SoundForm: View {
    let model: AlarmEditorViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            ForEach(AlarmSound.Mood.allCases) { mood in
                VStack(alignment: .leading, spacing: 6) {
                    Text(mood.title).font(Typography.callout).foregroundStyle(Palette.success).accessibilityAddTraits(.isHeader)
                    VStack(spacing: 0) { ForEach(mood.sounds, content: row) }
                }
            }
        }
        .onDisappear { model.stopSound() }
        .sensoryFeedback(.selection, trigger: model.draft.sound)
    }

    private func row(_ sound: AlarmSound) -> some View {
        let isSelected = model.draft.sound == sound
        let isPlaying = model.playingSound == sound
        return Button { model.choose(sound) } label: {
            VStack(spacing: 0) {
                Rectangle().fill(Palette.rule).frame(height: 1.5)
                HStack(spacing: Spacing.s) {
                    Image(systemName: isPlaying ? "stop.fill" : isSelected ? "checkmark" : "play.fill")
                        .contentTransition(.symbolEffect(.replace))
                        .font(.headline)
                        .frame(width: 26)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(sound.title).font(Typography.headline)
                        Text(sound.subtitle).font(Typography.footnote).foregroundStyle(Palette.textSecondary)
                    }
                    Spacer(minLength: Spacing.xs)
                    SoundBars(sound: sound, isSelected: isSelected, isPlaying: isPlaying)
                }
                .padding(.vertical, 9)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isPlaying ? "Stops the sound" : "Selects and plays the sound")
    }
}

/// The shape of a tone: how loud it is over time. It moves while the tone plays.
private struct SoundBars: View {
    let sound: AlarmSound
    let isSelected: Bool
    let isPlaying: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.08, paused: !isPlaying || reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 3) {
                ForEach(Array(sound.shape.enumerated()), id: \.offset) { index, height in
                    let wave = isPlaying && !reduceMotion ? 0.72 + 0.28 * sin(time * 9 + Double(index) * 0.9) : 1
                    Capsule().frame(width: 4, height: max(34 * height * wave, 4))
                }
            }
            .animation(.linear(duration: 0.08), value: time)
        }
        .foregroundStyle(isSelected ? Palette.coral : Palette.textSecondary.opacity(0.6))
        .frame(height: 36)
        .dynamicTypeSize(.large)
        .accessibilityHidden(true)
    }
}

private extension AlarmSound {
    var shape: [Double] {
        switch self {
        case .sunrise: (0..<13).map { 0.2 + 0.8 * Double($0) / 12 }
        case .dewdrop: [0.2, 0.5, 0.2, 0.2, 0.6, 0.2, 0.2, 0.7, 0.2, 0.8, 0.2, 0.9, 0.3]
        case .harbor: [0.3, 0.3, 0.3, 0.3, 0.4, 0.4, 1, 0.8, 0.6, 0.4, 0.3, 0.2, 0.2]
        case .songbird: [0.4, 0.8, 0.5, 0.2, 0.6, 1, 0.5, 0.2, 0.5, 0.9, 0.6, 0.3, 0.7]
        case .lantern: [0.9, 0.6, 0.4, 0.8, 0.6, 0.4, 1, 0.7, 0.4, 0.8, 0.6, 0.5, 0.9]
        case .carousel: [0.6, 0.8, 1, 0.8, 0.6, 0.8, 1, 0.8, 0.6, 0.8, 1, 0.8, 0.6]
        case .pulse: [1, 1, 0.2, 1, 1, 0.2, 1, 1, 0.2, 1, 1, 0.2, 1]
        case .classic: Array(repeating: 1, count: 13)
        case .beacon: [1, 1, 1, 0.5, 0.5, 1, 1, 1, 0.5, 0.5, 1, 1, 1]
        }
    }
}

// MARK: - And after that?

private struct AfterForm: View {
    @Bindable var model: AlarmEditorViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            MorningTimeline(alarm: model.draft.alarm)
            VStack(alignment: .leading, spacing: 10) {
                Text("Check on me").font(Typography.headline)
                Text("Minutes after you finish").font(Typography.footnote).foregroundStyle(Palette.textSecondary)
                choices
            }
            let context = WakeContext(alarm: model.draft.alarm)
            VStack(spacing: 0) {
                SheetRow(
                    Text("Stop without solving"),
                    detail: Text(context.toughLove
                        ? "It’s back every minute, because the current is strong."
                        : "It’s back every two minutes. In a strong current, every minute.")
                )
                SheetRow(
                    Text("It lets go after \(context.maxReRings) tries"), detail: Text("You can always stop in an emergency.")
                )
            }
        }
    }

    private var choices: some View {
        HStack(spacing: 6) {
            ForEach([nil] + ChallengeLimits.wakeCheckChoices.map(Optional.some), id: \.self) { minutes in
                let isOn = model.draft.wakeCheckMinutes == minutes
                Button { model.draft.wakeCheckMinutes = minutes } label: {
                    Text(minutes.map { $0.formatted() } ?? String(app: LocalizedStringResource("wakeCheck.off", defaultValue: "Off")))
                        .font(Typography.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(isOn ? Palette.onAccent : Palette.text)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(isOn ? Palette.accent : Palette.raised, in: .rect(cornerRadius: 17))
                        .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(minutes.map { Text("\($0) minutes") } ?? Text("Off"))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .animation(Motion.press, value: model.draft.wakeCheckMinutes)
        .sensoryFeedback(.selection, trigger: model.draft.wakeCheckMinutes)
    }
}

/// The morning as it will go, from the ring down into the deep if nobody answers.
private struct MorningTimeline: View {
    let alarm: AlarmItem

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.seaPlace) private var place
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// About how long a mission takes. Only for the example.
    private static let missionMinutes = 2

    var body: some View {
        let colors = place.swatch(isDark: colorScheme == .dark)
        VStack(spacing: 0) {
            step(0, "It rings").foregroundStyle(Palette.text)
                .background(colors.sky)
            VStack(spacing: 0) {
                step(Self.missionMinutes, "You finish: \(AlarmText.mission(alarm))")
                if let check = alarm.wakeCheckMinutes {
                    step(Self.missionMinutes + check, "“Still up?”")
                    step(
                        Self.missionMinutes + check + Int(WakeCheck.grace / 60), "No answer, it rings again",
                        detail: "A single easy sum, wherever you are."
                    )
                    .background { WaterShape(wavelength: 90, amplitude: 4).fill(colors.deep).padding(.top, -6) }
                } else {
                    step(nil, "It stays off")
                }
            }
            .foregroundStyle(Palette.onSea)
            .background { WaterShape(wavelength: 90, amplitude: 5).fill(colors.sea).padding(.top, -8) }
        }
        .background(colors.sky)
        .background(alignment: .leading) { colors.deep }
        .clipShape(.rect(cornerRadius: Radius.card))
        .animation(Motion.respecting(reduceMotion, Motion.step), value: alarm.wakeCheckMinutes)
    }

    private func step(_ offset: Int?, _ title: LocalizedStringKey, detail: LocalizedStringKey? = nil) -> some View {
        HStack(spacing: Spacing.s) {
            Text(offset.map(time) ?? "")
                .font(Typography.callout.monospacedDigit())
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 78, alignment: .leading)
            Circle()
                .fill(Palette.amber)
                .frame(width: 22, height: 22)
                .background { Rectangle().fill(Color(red: 0.96, green: 0.85, blue: 0.65)).frame(width: 5, height: 90) }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Typography.callout)
                if let detail { Text(detail).font(Typography.footnote) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, 14)
        .frame(minHeight: 56)
        .clipped()
        .accessibilityElement(children: .combine)
    }

    private func time(_ offset: Int) -> String {
        let minutes = (alarm.hour * 60 + alarm.minute + offset) % 1440
        return ClockTime.formatted(hour: minutes / 60, minute: minutes % 60)
    }
}

// MARK: - Registering a code

struct BarcodeRegistrationView: View {
    @Bindable var model: BarcodeRegistration
    let onUse: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var attempt = 0

    var body: some View {
        FittingScroll {
            VStack(spacing: Spacing.m) {
                HStack {
                    Text("Scan a code").font(Typography.title).accessibilityAddTraits(.isHeader)
                    Spacer()
                    IconButton("Cancel", systemImage: "xmark") { dismiss() }
                }
                MaskFrame(
                    preview: model.preview, isMatched: model.status == .found,
                    isFogged: model.status == .denied || model.status == .unavailable
                )
                .overlay { if model.status == .starting { ProgressView().tint(.white) } }
                message
                Spacer(minLength: 0)
                buttons
            }
            .foregroundStyle(Palette.text)
            .padding(Spacing.l)
        }
        .presentationBackground(Palette.canvas)
        .presentationCornerRadius(Radius.sheet)
        .task(id: attempt) { await model.run() }
        .sensoryFeedback(.success, trigger: model.code) { _, code in code != nil }
    }

    private var message: some View {
        let (title, detail): (LocalizedStringKey, LocalizedStringKey) = switch model.status {
        case .starting, .scanning:
            ("Look through the mask", "Point it at a barcode or QR code on something you’ll have to get up for.")
        case .found: ("Got it", "Scan this code again in the morning to stop the alarm.")
        case .denied: ("WakeDash can’t use the camera", "Allow the camera in Settings to scan codes.")
        case .unavailable: ("The camera isn’t available", "Another app may be using it.")
        }
        return VStack(spacing: Spacing.xxs) {
            Text(title).font(Typography.title)
            Text(detail).font(Typography.body).foregroundStyle(Palette.textSecondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var buttons: some View {
        switch model.status {
        case .starting: EmptyView()
        case .scanning:
            if model.hasTorch { TorchButton(isOn: $model.isTorchOn) }
        case .found:
            Button("Use this code", action: onUse).buttonStyle(SeaButtonStyle())
            Button("Scan again") { attempt += 1 }.buttonStyle(SeaButtonStyle(.soft))
        case .denied:
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(SeaButtonStyle())
        case .unavailable:
            Button("Try again") { attempt += 1 }.buttonStyle(SeaButtonStyle())
        }
    }
}
