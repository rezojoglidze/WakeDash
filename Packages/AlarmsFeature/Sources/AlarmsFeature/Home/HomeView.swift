import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Everything in front of the sea on the first screen.
struct HomeView: View {
    let model: AlarmsViewModel
    let state: SeaState
    let now: Date
    @Binding var layout: HomeLayout
    /// The height of the water below the safe area's top edge.
    let waterline: CGFloat
    let screen: Screen
    let onPat: () -> Void
    let onToggle: (AlarmItem, Bool) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var rows
    /// The alarms that lie under the sand, where nothing else says they are.
    @State private var buried: Set<UUID> = []

    var body: some View {
        ScrollViewReader { scroll in
            scene.overlay(alignment: .bottom) { moreBelow(scroll) }
        }
    }

    private var scene: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, Spacing.l)
                .padding(.top, Spacing.m)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { layout.headerHeight = $0 }
            Color.clear
                .frame(height: max(waterline + 18 - layout.headerHeight, 0))
                .contentShape(.rect)
                .onTapGesture(perform: onPat)
                .accessibilityHidden(true)
            water
        }
        .foregroundStyle(Palette.text)
        .overlay(alignment: .bottom) { ground }
    }

    // MARK: - Above the water

    @ViewBuilder
    private var header: some View {
        switch state {
        case .next(let next): NextAlarmHeader(next: next, model: model, onToggle: onToggle)
        case .checking(let check):
            StateHeader(
                title: "Still up?",
                detail: check.ringsAt > check.asksAt
                    ? "Hold Pebble’s paw for a second, or it rings again at \(check.ringsAt.formatted(date: .omitted, time: .shortened))."
                    : "Hold Pebble’s paw for a second, or it rings again."
            )
        case .empty: StateHeader(title: "Nothing but\nsea and sleep.", detail: "No alarm is set.")
        case .calm: StateHeader(title: "All alarms\nhave sunk.", detail: "Sleep in. Nothing will ring.")
        case .dayOff(_, let date):
            StateHeader(
                title: "\(date.formatted(.dateTime.weekday(.wide))) is\na day off.", detail: "Nothing rings. Pebble floats on."
            )
        case .frozen(let reason):
            StateHeader(title: "The sea\nis frozen.", detail: reason == .denied
                ? "Alarms are switched off for WakeDash, so nothing can ring."
                : reason == .notAsked
                    ? "WakeDash isn’t allowed to ring yet."
                    : "iOS didn’t accept your alarms, so nothing will ring.")
        }
    }

    // MARK: - In the water

    private var water: some View {
        let alarms = model.rows(for: state)
        return ScrollView {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    notice
                    // Clear of the fade under the waves, which would smudge the top of the first float.
                    ForEach(alarms.on) { row($0).padding(.top, $0.id == alarms.on.first?.id ? Spacing.s : 0) }
                    if model.offersBedtimeReminders, case .next = state { ReminderOffer(model: model) }
                }
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { layout.rowsHeight = $0 }
                VStack(spacing: 0) {
                    ForEach(alarms.off) { row($0) }
                }
                .padding(.top, 38)
            }
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, screen.groundHeight - screen.bottom + Spacing.m)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: CGFloat.self) { max($0.contentOffset.y + $0.contentInsets.top, 0) } action: { _, y in
            layout.scrolled = y
        }
        .mask {
            // Rows disappear under the waves instead of being cut off.
            LinearGradient(
                stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.045)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
        }
        .foregroundStyle(isFrozen ? Palette.text : Palette.onSea)
    }

    private var isFrozen: Bool {
        if case .frozen = state { true } else { false }
    }

    private func row(_ alarm: AlarmItem) -> some View {
        AlarmRow(
            alarm: alarm, model: model, now: now, isFrozen: isFrozen, onToggle: { onToggle(alarm, $0) }
        )
        // Wider than the text around it, so that what is on the float stays in line with that text.
        .padding(.horizontal, -Spacing.s)
        .matchedGeometryEffect(id: alarm.id, in: rows)
        .transition(.opacity)
        .id(alarm.id)
        // Buried once the sand covers more than half of it.
        .onGeometryChange(for: Bool.self) { [fold] proxy in proxy.frame(in: Screen.space).midY > fold } action: {
            if $0 { buried.insert(alarm.id) } else { buried.remove(alarm.id) }
        }
        .onDisappear { buried.remove(alarm.id) }
    }

    /// Where the sand begins.
    private var fold: CGFloat { screen.height - screen.top - screen.groundHeight }

    /// Says how many alarms are out of sight, and brings them up.
    private func moreBelow(_ scroll: ScrollViewProxy) -> some View {
        let alarms = model.rows(for: state)
        let hidden = (alarms.on + alarms.off).filter { buried.contains($0.id) }
        return ZStack {
            if let first = hidden.first {
                Button {
                    withAnimation(Motion.respecting(reduceMotion, Motion.step)) {
                        // Just below the waves, where the rows are not faded.
                        scroll.scrollTo(first.id, anchor: UnitPoint(x: 0.5, y: 0.08))
                    }
                } label: {
                    Label("^[\(hidden.count) more alarm](inflect: true)", systemImage: "chevron.down")
                        .font(Typography.footnote)
                        .contentTransition(.numericText())
                        .foregroundStyle(Palette.onSea)
                        .padding(.horizontal, Spacing.m)
                        .frame(minHeight: 36)
                        .background(Palette.inTheSea, in: .capsule)
                        .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
                        // As easy to hit as any button, though it looks smaller.
                        .padding(.vertical, Spacing.xxs)
                        .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
                .accessibilityHint("Scrolls to them")
                .transition(.opacity.combined(with: .offset(y: reduceMotion ? 0 : 12)))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.bottom, screen.groundHeight - screen.bottom - Spacing.xs)
        .animation(Motion.respecting(reduceMotion, Motion.step), value: hidden.count)
    }

    /// What the state asks for, right below the surface.
    @ViewBuilder
    private var notice: some View {
        switch state {
        case .checking(let check): PawHold(check: check, now: now) { Task { await model.confirmAwake(check) } }
        case .empty: TimeStones { hour, minute in model.addAlarm(hour: hour, minute: minute) }
        case .dayOff(let alarm, _): SkippedAlarm(alarm: alarm, returns: model.returnDay(of: alarm, after: now)) {
            Task { await model.resume(alarm) }
        }
        case .frozen(let reason): thaw(reason)
        case .next, .calm:
            if let check = model.upcomingCheck(at: now) {
                Text("Pebble looks for you again at \(check.asksAt.formatted(date: .omitted, time: .shortened)).")
                    .font(Typography.callout)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, Spacing.s)
            }
        }
    }

    private func thaw(_ reason: SeaState.Reason) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(reason == .refused ? "Switch an alarm off and on again to try once more." : "Allow alarms and it thaws at once.")
                .font(Typography.headline)
            Text("They ring through Silent mode and Focus, and nobody else sees them.").font(Typography.detail)
            if reason == .notAsked {
                Button("Allow alarms") { Task { await model.requestAlarmPermission() } }.buttonStyle(SeaButtonStyle())
            } else {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(SeaButtonStyle())
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 62)
        .padding(.bottom, Spacing.m)
    }

    // MARK: - On the ground

    private var ground: some View {
        HStack(spacing: 10) {
            Button("New alarm") { model.addAlarm() }.buttonStyle(SeaButtonStyle())
            IconButton("Your raft", systemImage: "circle.hexagongrid.fill", role: .plain) { model.openRaft() }
            IconButton("Settings", systemImage: "slider.horizontal.3", role: .plain) { model.openSettings() }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, screen.bottom > 0 ? 0 : Spacing.m)
        .frame(maxWidth: .infinity)
        .background(alignment: .bottom) {
            Sand(light: colorScheme == .dark ? SeaLight.night : SeaLight.day, isFrozen: isFrozen)
                .frame(height: screen.groundHeight + 6)
                .padding(.bottom, -screen.bottom)
        }
    }
}

// MARK: - Headers

private struct StateHeader: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title)
                .font(Typography.text(46, .semibold, relativeTo: .largeTitle))
                .kerning(-1.6)
                .lineHeight(.multiple(factor: 1.08))
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Text(detail).font(Typography.body)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, Spacing.xs)
    }
}

private struct NextAlarmHeader: View {
    let next: NextAlarm
    let model: AlarmsViewModel
    let onToggle: (AlarmItem, Bool) -> Void

    var body: some View {
        let alarm = next.alarm
        let time = ClockTime.formatted(hour: alarm.hour, minute: alarm.minute)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Pebble drifts for \(next.remaining)")
                    .font(Typography.callout)
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity, alignment: .leading)
                Toggle("\(time) alarm", isOn: Binding(get: { alarm.isEnabled }, set: { onToggle(alarm, $0) }))
                    .labelsHidden()
                    .tint(Palette.success)
            }
            Button { model.edit(alarm) } label: {
                VStack(alignment: .leading, spacing: 0) {
                    BigTime(ClockTime.date(hour: alarm.hour, minute: alarm.minute), size: 116)
                        .padding(.vertical, -14)
                    Text(AlarmText.sentence(alarm))
                        .font(Typography.callout)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("\(time), \(AlarmText.sentence(alarm)) In \(next.remaining)")
            .accessibilityHint("Opens the alarm editor")
            .modifier(AlarmActions(alarm: alarm, model: model))
        }
    }
}

/// What an alarm can do without opening it.
struct AlarmActions: ViewModifier {
    let alarm: AlarmItem
    let model: AlarmsViewModel

    func body(content: Content) -> some View {
        content
            .contextMenu { actions }
            .accessibilityActions { actions }
    }

    @ViewBuilder
    private var actions: some View {
        if alarm.isRepeating, alarm.isEnabled {
            if alarm.pausedUntil.map({ $0 > .now }) ?? false {
                Button("Don’t skip", systemImage: "arrow.uturn.backward") { Task { await model.resume(alarm) } }
            } else {
                Button("Skip once", systemImage: "moon.zzz") { Task { await model.skipNext(alarm) } }
            }
        }
        Button("Change", systemImage: "slider.horizontal.3") { model.edit(alarm) }
        Button("Rehearse", systemImage: "play") { model.rehearse(alarm) }
        Button("Delete", systemImage: "trash", role: .destructive) { Task { await model.delete(alarm) } }
    }
}

// MARK: - Notices

/// Pebble's paw. Holding it answers "Still up?".
private struct PawHold: View {
    let check: WakeCheck
    let now: Date
    let onConfirm: () -> Void

    var body: some View {
        VStack(spacing: Spacing.m) {
            HoldButton(action: onConfirm) {
                PawPrint()
                    .fill(Color(red: 0.72, green: 0.53, blue: 0.4))
                    .frame(width: 66, height: 66)
                    .frame(width: 112, height: 112)
                    .background(Color(red: 0.44, green: 0.27, blue: 0.16), in: .circle)
            }
            .accessibilityLabel("Yes, I’m awake")
            if check.ringsAt > now {
                Text("\(Text(timerInterval: now...check.ringsAt, countsDown: true)) left")
                    .font(Typography.headline.monospacedDigit())
            }
            Text("The same question comes as a notification.").font(Typography.detail).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 34)
        .padding(.bottom, Spacing.l)
    }
}

/// Three times to start with.
private struct TimeStones: View {
    let onPick: (Int, Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text("Pick a stone to wake up to").font(Typography.headline)
            HStack(spacing: Spacing.m) {
                stone(6, 30, .slate)
                stone(7, 0, .gold)
                stone(7, 30, .coral)
            }
        }
        .padding(.top, 34)
        .padding(.bottom, Spacing.l)
    }

    private func stone(_ hour: Int, _ minute: Int, _ color: StoneColor) -> some View {
        let date = ClockTime.date(hour: hour, minute: minute)
        return Button { onPick(hour, minute) } label: {
            Stone(color) {
                Text(date.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute()))
                    .font(Typography.fixed(34, .semibold))
                    .minimumScaleFactor(0.6)
            }
            .frame(height: 78)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(date.formatted(date: .omitted, time: .shortened))
    }
}

private struct SkippedAlarm: View {
    let alarm: AlarmItem
    let returns: String?
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: Spacing.s) {
            VStack(alignment: .leading, spacing: 2) {
                BigTime(ClockTime.date(hour: alarm.hour, minute: alarm.minute), size: 38).strikethrough()
                Text(alarm.label.isEmpty ? "Skipped once" : "\(alarm.label) is skipped").font(Typography.headline)
                if let returns { Text("Back by itself on \(returns)").font(Typography.detail) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button("Undo", action: onUndo).buttonStyle(SeaButtonStyle(.light, expands: false))
        }
        .padding(.top, 28)
        .padding(.bottom, Spacing.m)
    }
}

private struct ReminderOffer: View {
    let model: AlarmsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Should Pebble call you to bed?").font(Typography.headline)
            Text("Half an hour before the bedtime that gives you \(model.sleepGoal) hours of sleep.")
                .font(Typography.detail)
            HStack(spacing: 10) {
                Button("Call me") { Task { await model.allowBedtimeReminders() } }.buttonStyle(SeaButtonStyle(.light))
                Button("No, thanks") { model.declineBedtimeReminders() }.buttonStyle(SeaButtonStyle(.sea))
            }
            .padding(.top, Spacing.xxs)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, Spacing.m)
    }
}
