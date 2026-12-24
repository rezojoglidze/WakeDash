import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Where the sea stands while a time is being set. It only follows the time; it isn't what sets it.
struct Tide: Equatable {
    /// The highest and the lowest waterline that leave room for the time above and the settings below.
    var top: CGFloat = 400
    var bottom: CGFloat = 520
    /// How far the settings are scrolled. The water goes with them.
    var scrolled: CGFloat = 0

    /// Later alarms float higher. The day is longer than the screen, so the level only hints at it.
    func rest(at minutes: Int) -> CGFloat {
        let middle = (top + bottom) / 2, room = max((bottom - top) / 2, 0) * 0.62
        return middle - room * tanh(CGFloat(minutes - 8 * 60) / 180)
    }

    /// Pebble needs this much room above the water at full size.
    static let pebbleHeight: CGFloat = 78
}

enum EditorSheet: String, Identifiable {
    case time
    case mornings
    case mission
    case sound
    case after

    var id: String { rawValue }
}

/// Create or change an alarm: the time in the sky, everything else in the sea.
///
/// Each part of the screen has one meaning for a finger. The digits turn, the rest scrolls, and nothing but
/// the digits can change the time.
struct TideEditor: View {
    @Bindable var model: AlarmEditorViewModel
    @Binding var tide: Tide
    @Binding var sheet: EditorSheet?
    let screen: Screen
    let now: Date
    let onPat: () -> Void
    let onSettle: () -> Void
    let onSave: () -> Void
    let onDelete: () -> Void
    let onClose: () -> Void

    @State private var headerHeight: CGFloat = 320
    @State private var panelHeight: CGFloat = 200
    @State private var hasRolledIn = false

    /// Between the time and the settings, at least. Pebble gets smaller first.
    private static let minGap: CGFloat = 72

    var body: some View {
        VStack(spacing: 0) {
            if sheet == nil {
                VStack(spacing: Spacing.xs) {
                    EditorBar(model: model, onSave: onSave, onDelete: onDelete, onClose: onClose)
                    TimeWheel(
                        hour: $model.hour, minute: $model.minute, rollsIn: !hasRolledIn, onSettle: onSettle,
                        onTapTime: { sheet = .time }
                    )
                    .onDisappear { hasRolledIn = true }
                    consequence
                }
                .padding(.horizontal, Spacing.l)
                .padding(.top, Spacing.xs)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { headerHeight = $0 }
                settings
            } else {
                // A question is open. The time stays in sight above it.
                BigTime(model.draft.time, size: 74)
                    .padding(.vertical, -12)
                    .animation(Motion.press, value: model.minutes)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Spacing.l)
                    .padding(.top, Spacing.xs)
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(Palette.text)
        .sheet(item: $sheet) { EditorSheetView(sheet: $0, model: model, height: screen.height - screen.top - 172) }
    }

    /// What the chosen time means. Seeing "in 23 hr" is how a wrong AM or PM gets noticed.
    private var consequence: some View {
        HStack(spacing: Spacing.s) {
            VStack(alignment: .leading, spacing: 1) {
                if let remaining = model.remaining(after: now) {
                    Text("Rings in \(remaining)").font(Typography.headline)
                }
                Text("Drift off at \(model.bedtime) for \(model.sleepGoal) h").font(Typography.detail)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .contentTransition(.numericText())
            .animation(Motion.press, value: model.minutes)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button { sheet = .time } label: {
                Label("Type", systemImage: "keyboard")
                    .font(Typography.callout)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(.primary.opacity(0.09), in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Type the time")
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// Pebble, the waves and the settings scroll together, also when everything fits: a swipe up gives way like
    /// on any other page instead of doing something else.
    private var settings: some View {
        GeometryReader { proxy in
            let bottomPadding = screen.bottom > 0 ? 0 : Spacing.m
            let gap = max(proxy.size.height - panelHeight - bottomPadding, Self.minGap)
            ScrollView {
                VStack(spacing: 0) {
                    Color.clear
                        .frame(height: gap)
                        .contentShape(.rect)
                        .onTapGesture(perform: onPat)
                        .accessibilityHidden(true)
                    EditorPanel(model: model, sheet: $sheet)
                        .padding(.horizontal, Spacing.l)
                        .onGeometryChange(for: CGFloat.self, of: \.size.height) { panelHeight = $0 }
                        .padding(.bottom, bottomPadding)
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.always)
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
                tide.scrolled = y
            }
            .onChange(of: gap, initial: true) { place(gap) }
            .onChange(of: headerHeight) { place(gap) }
        }
    }

    private func place(_ gap: CGFloat) {
        let top = screen.top + headerHeight
        tide.bottom = top + gap - 26
        tide.top = min(top + Tide.pebbleHeight * screen.scale, tide.bottom)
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
                stone("Mornings", mornings, icon: "calendar") { sheet = .mornings }
                stone("To stop it", mission, icon: model.draft.mission.systemImage, isMissing: !model.draft.isComplete) { sheet = .mission }
            }
            row {
                stone("Sound", String(localized: model.draft.sound.title), icon: "speaker.wave.2.fill") { sheet = .sound }
                stone("After that", after, icon: "bell.badge.fill") { sheet = .after }
            }
            row {
                stone("Name", model.draft.label.isEmpty ? String(localized: "Add one") : model.draft.label, icon: "pencil") {
                    name = model.draft.label
                    editsName = true
                }
                stone("Try it", String(localized: "Rehearse"), icon: "play.fill") {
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
        _ title: LocalizedStringKey, _ value: String, icon: String, isMissing: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Spacing.xs) {
                    Text(title).font(Typography.footnote).frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: icon)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.onSeaSecondary)
                        .accessibilityHidden(true)
                }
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
