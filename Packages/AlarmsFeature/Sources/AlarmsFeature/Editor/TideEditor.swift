import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Where the sea stands while a time is being set.
struct Tide: Equatable {
    /// The highest and the lowest waterline that leave room for the time above and the settings below.
    var top: CGFloat = 330
    var bottom: CGFloat = 560
    /// Follow the finger while it drags, `nil` otherwise.
    var level: CGFloat?
    var minutes: Double?
    /// What the pole showed when the editor closed.
    var last = 0.0

    /// Later alarms float higher. The day is longer than the screen, so the level only tells roughly, and
    /// the pole tells the rest.
    func rest(at minutes: Int) -> CGFloat {
        let middle = (top + bottom) / 2, room = max((bottom - top) / 2, 0) * 0.62
        return middle - room * tanh(CGFloat(minutes - 8 * 60) / 180)
    }

    func limited(_ level: CGFloat) -> CGFloat { min(max(level, top), max(bottom, top)) }
}

enum EditorSheet: String, Identifiable {
    case time
    case mornings
    case mission
    case sound
    case after

    var id: String { rawValue }
}

/// Create or change an alarm. The time is set by moving the sea; the rest opens from the four stones below.
struct TideEditor: View {
    @Bindable var model: AlarmEditorViewModel
    @Binding var tide: Tide
    @Binding var sheet: EditorSheet?
    let screen: Screen
    let onSave: () -> Void
    let onDelete: () -> Void
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragStart: (level: CGFloat, minutes: Double)?
    /// The first drag explains the screen, so the hint can go.
    @State private var hasDragged = false

    /// The height of an hour, the same as on the drawn tide pole.
    private static let hourHeight = SeaScene.tideHourHeight
    private static let step = 5

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if sheet == nil { EditorBar(model: model, onSave: onSave, onDelete: onDelete, onClose: onClose) }
                time
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.xs)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height in
                guard sheet == nil else { return }
                tide.top = screen.top + height + 96 * screen.scale
            }
            sea
            if sheet == nil {
                EditorPanel(model: model, sheet: $sheet)
                    .padding(.horizontal, Spacing.l)
                    .padding(.bottom, screen.bottom > 0 ? 0 : Spacing.m)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: Screen.space).minY } action: { tide.bottom = screen.top + $0 - 26 }
                    .transition(.opacity)
            }
        }
        .foregroundStyle(Palette.text)
        .sheet(item: $sheet) { EditorSheetView(sheet: $0, model: model, height: screen.height - screen.top - 172) }
        .sensoryFeedback(.selection, trigger: model.minutes)
        .sensoryFeedback(.impact(weight: .medium), trigger: model.minutes / 60)
    }

    private var time: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { sheet = .time } label: {
                BigTime(model.draft.time, size: sheet == nil ? 112 : 74).padding(.vertical, -12)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Time")
            .accessibilityValue(model.draft.time.formatted(date: .omitted, time: .shortened))
            .accessibilityHint("Opens a time picker")
            .accessibilityAdjustableAction { direction in
                shift(direction == .increment ? Self.step : -Self.step)
            }
            if sheet == nil {
                Text(hasDragged ? "Drift off at \(model.bedtime) for \(model.sleepGoal) h." : "Drag the sea. Drift off at \(model.bedtime).")
                    .font(Typography.callout)
                    .contentTransition(.opacity)
            }
        }
        .animation(Motion.press, value: model.minutes)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The part of the screen that can be dragged: Pebble, the waves and the water.
    private var sea: some View {
        ZStack(alignment: .top) {
            Color.clear.contentShape(.rect).gesture(drag).accessibilityHidden(true)
            if sheet == nil {
                HStack(spacing: Spacing.m) {
                    nudgeButton(-Self.step, "minus", "Earlier")
                    Image(systemName: "arrow.up.and.down")
                        .font(.title2.weight(.bold))
                        .accessibilityHidden(true)
                    nudgeButton(Self.step, "plus", "Later")
                }
                .foregroundStyle(Palette.onSea)
                .padding(.trailing, 96)
                .offset(y: buttonsOffset)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: Screen.space).minY } action: { seaTop = screen.top + $0 }
    }

    @State private var seaTop: CGFloat = 300

    /// Right below the waterline, wherever that is.
    private var buttonsOffset: CGFloat { (tide.level ?? tide.rest(at: model.minutes)) - seaTop + 16 }

    private func nudgeButton(_ minutes: Int, _ icon: String, _ label: LocalizedStringKey) -> some View {
        Button { shift(minutes) } label: {
            Image(systemName: icon)
                .font(.headline.weight(.bold))
                .frame(width: 46, height: 46)
                .background(Palette.inTheSea.opacity(0.45), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(PressableStyle())
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
        .accessibilityHint("By five minutes")
    }

    private func shift(_ minutes: Int) {
        withAnimation(Motion.respecting(reduceMotion, Motion.pull)) { model.minutes += minutes }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { value in
                let start = dragStart ?? (tide.rest(at: model.minutes), Double(model.minutes))
                dragStart = start
                hasDragged = true
                let minutes = start.minutes - Double(value.translation.height / Self.hourHeight) * 60
                tide.level = tide.limited(start.level + value.translation.height)
                tide.minutes = minutes
                model.minutes = Int((minutes / Double(Self.step)).rounded()) * Self.step
            }
            .onEnded { _ in
                dragStart = nil
                // First to where the finger left it, but in the range of one day, so the pole doesn't spin back.
                tide.minutes = tide.minutes.map { minutes in
                    minutes - ((minutes - Double(model.minutes)) / 1440).rounded() * 1440
                }
                withAnimation(Motion.respecting(reduceMotion, Motion.pull)) {
                    tide.level = nil
                    tide.minutes = nil
                }
            }
    }
}

/// Ways out of the editor.
struct EditorBar: View {
    let model: AlarmEditorViewModel
    let onSave: () -> Void
    let onDelete: () -> Void
    let onClose: () -> Void

    @State private var confirmsDelete = false

    var body: some View {
        HStack(spacing: 10) {
            IconButton("Cancel", systemImage: "xmark", role: .plain, action: onClose)
            Spacer(minLength: 0)
            if !model.isNew {
                IconButton("Delete alarm", systemImage: "trash", role: .plain) { confirmsDelete = true }
                    .confirmationDialog("Delete this alarm?", isPresented: $confirmsDelete, titleVisibility: .visible) {
                        Button("Delete", role: .destructive, action: onDelete)
                    }
            }
            Button("Save", action: onSave)
                .buttonStyle(SeaButtonStyle(.primary, expands: false))
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// What the alarm does besides ringing at a time.
struct EditorPanel: View {
    let model: AlarmEditorViewModel
    @Binding var sheet: EditorSheet?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var editsName = false
    @State private var name = ""

    var body: some View {
        VStack(spacing: 10) {
            row {
                stone("Mornings", mornings) { sheet = .mornings }
                stone("To stop it", mission, isMissing: !model.draft.isComplete) { sheet = .mission }
            }
            row {
                stone("Sound", String(localized: model.draft.sound.title)) { sheet = .sound }
                stone("After that", after) { sheet = .after }
            }
            row {
                stone("Name", model.draft.label.isEmpty ? String(localized: "Add one") : model.draft.label) {
                    name = model.draft.label
                    editsName = true
                }
                stone("Try it", String(localized: "Rehearse")) {
                    // Without a code there is nothing to rehearse yet.
                    if model.draft.isComplete { model.preview() } else { sheet = .mission }
                }
                .accessibilityHint("Rings now, exactly as it is set up here. Nothing is saved.")
            }
        }
        .foregroundStyle(Palette.onSea)
        .alert("Name of the alarm", isPresented: $editsName) {
            TextField("Gym", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Done") { model.draft.label = name }
        }
    }

    private var mornings: String {
        if let end = model.stretchEnd(at: .now) {
            return String(localized: "From \(end.formatted(.dateTime.month(.abbreviated).day()))")
        }
        return WeekdayFormatting.summary(for: model.draft.weekdays.sorted())
    }

    private var mission: String {
        model.draft.isComplete ? AlarmText.mission(model.draft.alarm) : String(localized: "Scan a code")
    }

    private var after: String {
        model.draft.wakeCheckMinutes.map { String(localized: "Check in \($0) min") } ?? String(localized: "No check")
    }

    private func row(@ViewBuilder _ content: () -> some View) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout { content() }
    }

    private func stone(
        _ title: LocalizedStringKey, _ value: String, isMissing: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(Typography.footnote)
                Text(value)
                    .font(Typography.headline)
                    .foregroundStyle(isMissing ? Palette.amber : Palette.onSea)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.horizontal, Spacing.m)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .background(Palette.inTheSea.opacity(0.45), in: .rect(cornerRadius: Radius.control))
            .contentShape(.rect(cornerRadius: Radius.control))
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
    }
}

/// The editor for very large text: a plain list with the system's time picker.
struct LargeTextEditor: View {
    @Bindable var model: AlarmEditorViewModel
    @Binding var sheet: EditorSheet?
    let onSave: () -> Void
    let onDelete: () -> Void
    let onClose: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.seaPlace) private var place

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                LargeTextSky {
                    EditorBar(model: model, onSave: onSave, onDelete: onDelete, onClose: onClose)
                    BigTime(model.draft.time, size: 80)
                    Text("Drift off at \(model.bedtime)").font(Typography.body)
                    Button("Change the time") { sheet = .time }.buttonStyle(SeaButtonStyle(.plain))
                }
                EditorPanel(model: model, sheet: $sheet).padding(Spacing.l)
            }
        }
        .foregroundStyle(Palette.text)
        .background(place.swatch(isDark: colorScheme == .dark).sea)
        .sheet(item: $sheet) { EditorSheetView(sheet: $0, model: model, height: nil) }
    }
}
