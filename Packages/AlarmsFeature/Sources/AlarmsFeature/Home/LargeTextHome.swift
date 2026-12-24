import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// The same screen for very large text: the next alarm and what to do with it, as a plain list.
struct LargeTextHome: View {
    let model: AlarmsViewModel
    let state: SeaState
    let now: Date
    let onToggle: (AlarmItem, Bool) -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                LargeTextSky { header }
                VStack(alignment: .leading, spacing: Spacing.s) {
                    actions
                    Button("New alarm") { model.addAlarm() }.buttonStyle(SeaButtonStyle(isNext ? .soft : .primary))
                    let rows = model.rows(for: state)
                    ForEach(rows.on + rows.off) { alarm in
                        Rectangle().fill(Palette.rule).frame(height: 1.5)
                        AlarmRow(alarm: alarm, model: model, now: now, isFrozen: true, onToggle: { onToggle(alarm, $0) })
                    }
                    if model.offersBedtimeReminders, isNext {
                        Button("Call me to bed") { Task { await model.allowBedtimeReminders() } }.buttonStyle(SeaButtonStyle(.soft))
                    }
                    Button("Your raft") { model.openRaft() }.buttonStyle(SeaButtonStyle(.soft))
                    Button("Settings") { model.openSettings() }.buttonStyle(SeaButtonStyle(.soft))
                }
                .padding(Spacing.l)
            }
        }
        .foregroundStyle(Palette.text)
        .background(Palette.canvas)
    }

    private var isNext: Bool {
        if case .next = state { true } else { false }
    }

    @ViewBuilder
    private var header: some View {
        switch state {
        case .next(let next):
            Text("Next alarm").font(Typography.callout)
            BigTime(ClockTime.date(hour: next.alarm.hour, minute: next.alarm.minute), size: 88)
            Text(next.alarm.label.isEmpty ? "In \(next.remaining)" : "\(next.alarm.label), in \(next.remaining)")
                .font(Typography.headline)
        case .checking:
            title("Still up?")
            Text("Without an answer it rings again.").font(Typography.body)
        case .empty: title("No alarm is set")
        case .calm: title("All alarms are off")
        case .dayOff(let alarm, let date):
            title("\(date.formatted(.dateTime.weekday(.wide))) is a day off")
            if let day = model.returnDay(of: alarm, after: now) { Text("Back by itself on \(day)").font(Typography.body) }
        case .frozen: title("Your alarms can’t ring")
        }
    }

    private func title(_ text: LocalizedStringKey) -> some View {
        Text(text).font(Typography.hero).accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private var actions: some View {
        switch state {
        case .next(let next):
            Button("Change") { model.edit(next.alarm) }.buttonStyle(SeaButtonStyle())
            if next.alarm.isRepeating {
                Button("Skip once") { Task { await model.skipNext(next.alarm) } }.buttonStyle(SeaButtonStyle(.soft))
            }
            Button("Switch it off") { onToggle(next.alarm, false) }.buttonStyle(SeaButtonStyle(.soft))
        case .checking(let check):
            Button("I’m awake") { Task { await model.confirmAwake(check) } }.buttonStyle(SeaButtonStyle())
        case .dayOff(let alarm, _):
            Button("Undo") { Task { await model.resume(alarm) } }.buttonStyle(SeaButtonStyle())
        case .frozen(.notAsked):
            Button("Allow alarms") { Task { await model.requestAlarmPermission() } }.buttonStyle(SeaButtonStyle())
        case .frozen:
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(SeaButtonStyle())
        case .empty, .calm: EmptyView()
        }
    }
}

/// A strip of sky that ends in still water.
struct LargeTextSky<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.seaPlace) private var place
    @ViewBuilder let content: Content

    var body: some View {
        let colors = place.swatch(isDark: colorScheme == .dark)
        VStack(alignment: .leading, spacing: Spacing.xxs) { content }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.m)
            .padding(.bottom, 62)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    colors.sky.padding(.top, -400)
                    WaterShape().fill(colors.sea).frame(height: 44)
                }
            }
    }
}
