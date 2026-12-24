import AlarmsFeature
import InsightsFeature
import OnboardingFeature
import SettingsFeature
import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

enum AppTab: Hashable {
    case alarms
    case insights
    case settings
}

/// Hosts onboarding or the main tabs, and keeps the engine in step with the app's lifecycle.
struct RootView: View {
    let environment: AppEnvironment

    @Environment(\.scenePhase) private var scenePhase
    @State private var selection = AppTab.alarms

    private var engine: WakeEngine { environment.engine }
    private var preferences: Preferences { environment.preferences }

    var body: some View {
        Group {
            if preferences.hasOnboarded {
                tabs.transition(.opacity)
            } else {
                OnboardingView(model: environment.onboarding).transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.5), value: preferences.hasOnboarded)
        .overlay { LaunchReveal() }
        .preferredColorScheme(colorScheme)
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { engine.issue != nil }, set: { if !$0 { engine.issue = nil } }),
            presenting: engine.issue
        ) { _ in
            Button("OK") {}
        } message: { issue in
            Text(issue.message)
        }
        .onChange(of: environment.router.challenge, initial: true) { _, challenge in
            environment.challengeWindow.show(challenge)
        }
        .onChange(of: scenePhase, initial: true) {
            guard scenePhase == .active else { return }
            Task { await engine.refresh() }
        }
        .task { await engine.observeSystem() }
        #if DEBUG
        .onAppear {
            if let tab = DebugLaunch.startTab { selection = tab }
            DebugLaunch.openScreen(in: environment)
        }
        #endif
    }

    private var colorScheme: ColorScheme? {
        if preferences.hasOnboarded { return preferences.appearance.colorScheme }
        return environment.onboarding.isMorning ? .light : .dark
    }

    private var tabs: some View {
        TabView(selection: $selection) {
            Tab("Alarms", systemImage: "alarm", value: AppTab.alarms) {
                AlarmListView(model: environment.alarms)
            }
            Tab("Insights", systemImage: "chart.bar.xaxis", value: AppTab.insights) {
                InsightsView(model: environment.insights)
            }
            Tab("Settings", systemImage: "gearshape", value: AppTab.settings) {
                SettingsView(model: environment.settings)
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}

private extension AppearanceMode {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

private extension EngineIssue {
    var message: LocalizedStringKey {
        switch self {
        case .scheduling: "iOS didn't accept the alarm, so it may not ring. Check that alarms are allowed for WakeDash in Settings, then switch it off and on again."
        case .tooManyAlarms: "iOS doesn't accept any more alarms from one app. Delete or switch off an alarm you don't need, then try again."
        case .saving: "Your change couldn't be saved. Please try again."
        case .loading: "Your saved alarms couldn't be loaded. Restart WakeDash before relying on an alarm."
        }
    }
}
