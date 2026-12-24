import SwiftUI
import UIKit
import WakeDashCore
import WakeDashDesignSystem

/// The sea with the next alarm above it and the others below, and the editor, which is the same sea at
/// another level.
public struct AlarmsView: View {
    @State private var model: AlarmsViewModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var now = Date.now
    @State private var layout = HomeLayout()
    @State private var tide = Tide()
    @State private var editorSheet: EditorSheet?
    @State private var nudge = 0.0
    @State private var splash = 0.0
    @State private var haptics = SeaHaptics()

    public init(model: AlarmsViewModel) {
        _model = State(initialValue: model)
    }

    public var body: some View {
        let state = model.state(at: now)
        GeometryReader { proxy in
            let screen = Screen(proxy)
            ZStack(alignment: .top) {
                if dynamicTypeSize.isAccessibilitySize {
                    // Text this large needs the whole screen, so the sea is only a strip.
                    largeText(state)
                } else {
                    SeaScene(look(for: state, on: screen))
                        .animation(Motion.respecting(reduceMotion, Motion.tide), value: scene(state))
                        .ignoresSafeArea()
                    if let editor = model.editor {
                        TideEditor(
                            model: editor, tide: $tide, sheet: $editorSheet, screen: screen, now: now,
                            onPat: pat, onSettle: settle, onSave: save, onDelete: delete, onClose: close
                        )
                        .transition(.opacity)
                    } else {
                        HomeView(
                            model: model, state: state, now: now, layout: $layout,
                            waterline: homeLevel(state, on: screen) - screen.top, screen: screen,
                            onPat: pat, onToggle: toggle
                        )
                        .transition(.opacity)
                    }
                }
            }
            .coordinateSpace(Screen.space)
            .animation(Motion.respecting(reduceMotion, Motion.step), value: model.editor?.id)
        }
        .animation(Motion.respecting(reduceMotion, Motion.tide), value: model.alarms)
        .ignoresSafeArea(.keyboard)
        // Here and not on what was tapped, which leaves the screen as the editor comes.
        .sensoryFeedback(.impact(flexibility: .soft), trigger: model.editor?.id) { _, id in id != nil }
        .task(id: model.nextChange) { await keepTime() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            now = .now
        }
    }

    @ViewBuilder
    private func largeText(_ state: SeaState) -> some View {
        if let editor = model.editor {
            LargeTextEditor(model: editor, sheet: $editorSheet, onSave: save, onDelete: delete, onClose: close)
        } else {
            LargeTextHome(model: model, state: state, now: now, onToggle: toggle)
        }
    }

    // MARK: - Time

    /// Wakes up with every minute, and when a wake-up check starts asking.
    private func keepTime() async {
        while !Task.isCancelled {
            now = .now
            let minute = Calendar.current.nextDate(
                after: now, matching: DateComponents(second: 0), matchingPolicy: .nextTime
            ) ?? now.addingTimeInterval(60)
            let next = min(minute, model.nextChange.flatMap { $0 > now ? $0 : nil } ?? minute)
            do { try await Task.sleep(for: .seconds(next.timeIntervalSinceNow + 0.05)) } catch { return }
        }
    }

    // MARK: - The scene

    /// What makes the sea move to another place. Scrolling follows the finger instead.
    private struct SceneKey: Equatable {
        var state: String
        var isEditing: Bool
        var minutes: Int?
        var sheetIsOpen: Bool
        var rowsHeight: CGFloat
        var headerHeight: CGFloat
        var isDark: Bool
    }

    private func scene(_ state: SeaState) -> SceneKey {
        SceneKey(
            state: state.name, isEditing: model.editor != nil, minutes: model.editor?.minutes,
            sheetIsOpen: editorSheet != nil,
            rowsHeight: layout.rowsHeight, headerHeight: layout.headerHeight, isDark: colorScheme == .dark
        )
    }

    private func look(for state: SeaState, on screen: Screen) -> SeaLook {
        let isDark = colorScheme == .dark
        if let editor = model.editor { return editorLook(editor, on: screen, isDark: isDark) }

        var look = SeaLook(level: homeLevel(state, on: screen), light: isDark ? SeaLight.night : SeaLight.day)
        look.pebble.scale = pebbleScale(state) * screen.scale
        look.pebble.nudge = nudge
        look.splash = splash
        look.pebble.kelp = 1
        look.bed = screen.height - screen.groundHeight
        look.deep = max(layout.rowsHeight + 34 - layout.scrolled, 0)
        if layout.rowsHeight == 0, model.rows(for: state).off.isEmpty { look.deep = 160 }
        switch state {
        case .next:
            look.sun = isDark ? 0 : 0.5
            look.sunX = 0.55
            if pebbleScale(state) < 1 { look.pebble.x = -58 * screen.scale }
        case .checking:
            look.clouds = 1
            look.pebble.peek = 1
            look.pebble.face = .awake
            look.pebble.kelp = 0
        case .frozen:
            look.ice = 1
            look.bed = nil
            look.pebble.face = .grumpy
            look.pebble.kelp = 0
        case .dayOff:
            look.clouds = 1
            look.pebble.hasRing = true
            look.pebble.kelp = 0
        case .empty, .calm:
            break
        }
        return look
    }

    private func editorLook(_ editor: AlarmEditorViewModel, on screen: Screen, isDark: Bool) -> SeaLook {
        // Bright as it will be outside, but a dark screen never becomes a lamp.
        let light = SeaLight.at(minutes: Double(editor.minutes))
        var look = SeaLook(
            level: tide.rest(at: editor.minutes) - tide.scrolled,
            light: isDark ? min(light, SeaLight.ringing) : max(light, SeaLight.dawn)
        )
        look.deep = max(tide.bottom - tide.rest(at: editor.minutes), 24)
        // As large as the room between the time and the settings allows.
        let room = (tide.bottom - tide.top + Tide.pebbleHeight) / (Tide.pebbleHeight + 26)
        look.pebble.scale = min(max(room, 0.4), 1) * 0.72 * screen.scale
        look.pebble.kelp = 1
        look.splash = splash
        look.pebble.nudge = nudge
        if editorSheet != nil {
            look.level = screen.top + 118
            look.pebble.scale = 0.36 * screen.scale
            look.pebble.x = 112 * screen.scale
        }
        return look
    }

    private func pebbleScale(_ state: SeaState) -> Double {
        if case .checking = state { return 1 }
        let rows = model.rows(for: state)
        return rows.on.count + rows.off.count > 2 ? 0.68 : 1
    }

    private func homeLevel(_ state: SeaState, on screen: Screen) -> CGFloat {
        let scale = pebbleScale(state)
        // Pebble never covers the text, however tall it is.
        let lowest = screen.top + layout.headerHeight + 124 * scale * screen.scale
        return max(screen.height * (scale < 1 ? 0.41 : 0.476), lowest)
    }

    // MARK: - Touch

    private func pat() {
        haptics.play(.rise)
        guard !reduceMotion else { return }
        nudge = 0
        withAnimation(.linear(duration: 0.9)) { nudge = 1 } completion: { nudge = 0 }
        makeSplash()
    }

    /// A wheel has come to rest: Pebble feels it too.
    private func settle() {
        haptics.play(.land)
        guard !reduceMotion, nudge == 0 else { return }
        withAnimation(.linear(duration: 0.7)) { nudge = 1 } completion: { nudge = 0 }
    }

    private func makeSplash() {
        guard !reduceMotion else { return }
        splash = 0
        withAnimation(.easeOut(duration: 0.85)) { splash = 1 } completion: { splash = 0 }
    }

    private func toggle(_ alarm: AlarmItem, _ isOn: Bool) {
        haptics.play(isOn ? .rise : .sink)
        Task.immediate { await model.setEnabled(isOn, alarm) }
    }

    // MARK: - The editor

    private func save() {
        guard let editor = model.editor else { return }
        // A barcode alarm without a code: go to where it is missing instead of a button that does nothing.
        guard editor.draft.isComplete else { return editorSheet = .mission }
        haptics.play(.rise)
        makeSplash()
        Task.immediate { await editor.save() }
        close()
    }

    private func delete() {
        guard let editor = model.editor else { return }
        haptics.play(.sink)
        Task.immediate { await editor.delete() }
        close()
    }

    private func close() {
        editorSheet = nil
        tide.scrolled = 0
        model.closeEditor()
    }
}

/// The measures every part of the scene is placed by.
struct Screen: Equatable {
    /// Starts below the clock. Add `top` for a distance from the top of the screen.
    static var space: NamedCoordinateSpace { .named("screen") }

    var top: CGFloat
    var bottom: CGFloat
    var width: CGFloat
    /// The whole screen, with the areas under the clock and the home indicator.
    var height: CGFloat

    init(_ proxy: GeometryProxy) {
        top = proxy.safeAreaInsets.top
        bottom = proxy.safeAreaInsets.bottom
        width = proxy.size.width
        height = proxy.size.height + top + bottom
    }

    /// Drawings were made for a width of 390 points.
    var scale: CGFloat { width / 390 }

    /// The sand with the buttons on the home screen.
    var groundHeight: CGFloat { 56 + 44 + max(bottom, Spacing.m) }
}

/// What the home screen measures for the sea to follow.
struct HomeLayout: Equatable {
    var headerHeight: CGFloat = 190
    /// The rows of alarms that are on. Where they end, the water gets darker.
    var rowsHeight: CGFloat = 0
    var scrolled: CGFloat = 0
}

extension SeaState {
    /// Tells the scenes apart without what changes every minute.
    var name: String {
        switch self {
        case .checking: "checking"
        case .frozen: "frozen"
        case .empty: "empty"
        case .dayOff: "dayOff"
        case .next: "next"
        case .calm: "calm"
        }
    }
}
