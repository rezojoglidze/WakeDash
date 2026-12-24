import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

public struct AlarmListView: View {
    @State private var model: AlarmsViewModel
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(model: AlarmsViewModel) {
        _model = State(initialValue: model)
    }

    public var body: some View {
        NavigationStack {
            Group {
                if model.alarms.isEmpty { emptyState } else { list }
            }
            .background(Palette.canvas)
            .navigationTitle("Alarms")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add alarm", systemImage: "plus") { model.addAlarm() }
                }
            }
        }
        .sheet(item: $model.editor) { AlarmEditorView(model: $0) }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No alarms yet", systemImage: "sunrise.fill")
        } description: {
            Text("Create an alarm that only turns off after you prove you're awake.")
        } actions: {
            Button("Add your first alarm") { model.addAlarm() }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Palette.onAccent)
        }
    }

    private var list: some View {
        List {
            if model.permission != .authorized {
                Section { permissionBanner }
                    .listRowBackground(Palette.card)
            }
            if let check = model.wakeCheck {
                Section {
                    TimelineView(.periodic(from: check.asksAt, by: 60)) { context in
                        WakeCheckCard(check: check, isAsking: context.date >= check.asksAt) {
                            Task { await model.confirmAwake(check) }
                        }
                    }
                }
                .listRowBackground(Palette.card)
            }
            if model.showsNextAlarm {
                Section {
                    TimelineView(.everyMinute) { context in
                        NextAlarmCard(next: model.nextAlarm(after: context.date), sleepGoal: model.sleepGoal)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            if model.offersBedtimeReminders {
                Section { reminderOffer }
                    .listRowBackground(Palette.card)
            }
            Section {
                ForEach(model.alarms) { alarm in
                    AlarmRow(
                        alarm: alarm,
                        willNotRing: model.willNotRing(alarm),
                        onTap: { model.edit(alarm) },
                        onToggle: { enabled in Task.immediate { await model.setEnabled(enabled, alarm) } }
                    )
                    .contextMenu {
                        Button("Edit", systemImage: "pencil") { model.edit(alarm) }
                        Button("Preview", systemImage: "play") { model.preview(alarm) }
                        Button("Delete", systemImage: "trash", role: .destructive) { delete(alarm) }
                    }
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) { delete(alarm) }
                    }
                }
            }
            .listRowBackground(Palette.card)
        }
        .listSectionSpacing(Spacing.m)
        .scrollContentBackground(.hidden)
        .contentMargins(.top, Spacing.xs, for: .scrollContent)
        .animation(Motion.respecting(reduceMotion, Motion.step), value: model.alarms)
    }

    private func delete(_ alarm: AlarmItem) {
        Task.immediate { await model.delete(alarm) }
    }

    private var permissionBanner: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Label("Your alarms can't ring yet", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(Palette.danger)
            Text(
                model.permission == .denied
                    ? "Alarms are turned off for WakeDash. Allow them in Settings so you don't oversleep."
                    : "Allow alarms so WakeDash can wake you, even when your phone is on silent."
            )
            .font(.subheadline)
            .foregroundStyle(Palette.textSecondary)
            if model.permission == .denied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Allow alarms") { Task { await model.requestAlarmPermission() } }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(.vertical, Spacing.xs)
    }

    private var reminderOffer: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Label {
                Text("A nudge before bed?")
            } icon: {
                Image(systemName: "moon.stars.fill").foregroundStyle(Palette.accent)
            }
            .font(.headline)
            Text("Get a reminder 30 minutes before the bedtime that gives you \(model.sleepGoal) hours.")
                .font(.subheadline)
                .foregroundStyle(Palette.textSecondary)
            HStack(spacing: Spacing.l) {
                Button("Remind me") { Task { await model.allowBedtimeReminders() } }
                    .fontWeight(.semibold)
                    .foregroundStyle(Palette.accent)
                Button("No thanks") { model.declineBedtimeReminders() }
                    .foregroundStyle(Palette.textSecondary)
            }
            .buttonStyle(.borderless)
            .frame(minHeight: 44)
        }
        .padding(.top, Spacing.xxs)
    }
}

/// The wake-up check as it stands: announced, or waiting for an answer.
private struct WakeCheckCard: View {
    let check: WakeCheck
    let isAsking: Bool
    let onConfirm: () -> Void

    var body: some View {
        if isAsking {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Still up?").font(Typography.title)
                Text("Confirm, or your alarm rings again shortly.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.textSecondary)
                Button("I'm awake", action: onConfirm).buttonStyle(PrimaryButtonStyle())
            }
            .padding(.vertical, Spacing.xs)
        } else {
            Label("Wake-up check at \(check.asksAt.formatted(date: .omitted, time: .shortened))", systemImage: "bell.badge")
                .font(.subheadline)
        }
    }
}
