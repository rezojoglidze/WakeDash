import AlarmsFeature
import InsightsFeature
import OnboardingFeature
import SettingsFeature
import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Hosts onboarding or the sea, and keeps the engine in step with the app's lifecycle.
struct RootView: View {
    let environment: AppEnvironment

    @Environment(\.scenePhase) private var scenePhase

    private var engine: WakeEngine { environment.engine }
    private var preferences: Preferences { environment.preferences }
    private var place: SeaPlace { SeaPlace(rawValue: preferences.seaPlace) ?? .bay }

    var body: some View {
        @Bindable var router = environment.router
        let language = preferences.language
        Group {
            if preferences.hasOnboarded {
                AlarmsView(model: environment.alarms).transition(.opacity)
            } else {
                OnboardingView(model: environment.onboarding).transition(.opacity)
            }
        }
        // A new one from scratch, because not every text in it is a `Text` that would notice.
        .id(language)
        .animation(Motion.tide, value: preferences.hasOnboarded)
        .overlay { LaunchReveal() }
        .fullScreenCover(item: $router.place) { screen in
            let close = { router.place = nil }
            switch screen {
            case .raft: RaftView(model: environment.raft, onClose: close)
            case .settings: SettingsView(model: environment.settings, onClose: close)
            }
        }
        .environment(\.seaPlace, place)
        .environment(\.seaRests, router.challenge != nil)
        .speaking(language)
        .preferredColorScheme(preferences.appearance.colorScheme)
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
            DebugLaunch.openScreen(in: environment)
        }
        #endif
    }
}

extension View {
    /// Everything SwiftUI resolves itself, down to the date pickers of the system.
    func speaking(_ language: AppLanguage) -> some View {
        environment(\.locale, language.locale).environment(\.calendar, .current.speaking(language.locale))
    }
}

/// Goes on where the launch screen ends: the sleeping head dives, and the sea is there.
private struct LaunchReveal: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasDived = false
    @State private var isGone = false

    var body: some View {
        if !isGone {
            Color("LaunchBackground")
                .overlay { Image("LaunchPebble").offset(y: hasDived && !reduceMotion ? 220 : 0) }
                .opacity(hasDived ? 0 : 1)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .onAppear {
                    // The system fades its launch screen out first. Moving at once would show two heads.
                    withAnimation(.smooth(duration: 0.55).delay(0.3)) { hasDived = true } completion: { isGone = true }
                }
        }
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
