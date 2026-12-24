import SwiftUI
import WakeDashCore
import WakeDashDesignSystem

/// Everything from the ring to the morning, in one scene: the sea is rough, calms down, lets the camera dive,
/// and ends in daylight. Only what stands in front of it changes.
public struct ChallengeView: View {
    @State private var model: ChallengeViewModel
    private let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var look = SeaLook(level: 418, light: SeaLight.ringing)
    @State private var size = CGSize.zero
    @State private var topInset: CGFloat = 0
    /// The text above Pebble. Large text pushes the sea down instead of covering Pebble.
    @State private var headlineHeight: CGFloat = 0
    /// How far Pebble has drifted because nothing happened, from 0 to 1.
    @State private var drift = 0.0
    @State private var activity = 0
    @State private var isCarriedAway = false
    @State private var haptics = SeaHaptics()

    public init(model: ChallengeViewModel, onClose: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onClose = onClose
    }

    public var body: some View {
        GeometryReader { proxy in
            let full = CGSize(
                width: proxy.size.width,
                height: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
            )
            ZStack {
                SeaScene(look).ignoresSafeArea()
                switch model.stage {
                case .ringing: RingingView(model: model, waterline: look.level - proxy.safeAreaInsets.top, onClose: onClose).transition(.opacity)
                case .mission:
                    MissionView(model: model, waterline: look.level - proxy.safeAreaInsets.top, onActivity: touch, onClose: onClose)
                        .transition(.opacity)
                case .finished:
                    GoodMorningView(model: model, waterline: look.level - proxy.safeAreaInsets.top, onDone: onClose)
                        .transition(.opacity)
                case .stopped: StoppedView(waterline: look.level - proxy.safeAreaInsets.top, onDone: onClose).transition(.opacity)
                }
            }
            .onChange(of: full, initial: true) { _, full in
                size = full
                topInset = proxy.safeAreaInsets.top
                look = makeLook()
            }
        }
        .onPreferenceChange(HeadlineHeight.self) { height in
            guard height != headlineHeight else { return }
            headlineHeight = height
            move(Motion.tide)
        }
        .animation(Motion.respecting(reduceMotion, Motion.step), value: model.stage)
        .environment(\.colorScheme, isBright ? .light : .dark)
        .preferredColorScheme(isBright ? .light : .dark)
        .onAppear {
            model.appear()
            if model.stage == .finished { celebrate() }
        }
        .onDisappear { model.disappear() }
        .onChange(of: model.keepsScreenOn, initial: true) { _, keepsScreenOn in
            UIApplication.shared.isIdleTimerDisabled = keepsScreenOn
        }
        .onChange(of: model.stage) { _, stage in
            move(stage == .finished ? Motion.dawn : Motion.tide)
            if stage == .finished { celebrate() }
        }
        .onChange(of: model.scene) { move(Motion.tide) }
        .onChange(of: dynamicTypeSize) { look = makeLook() }
        .onChange(of: model.solved) {
            touch()
            haptics.play(.pull)
            splash()
        }
        .onChange(of: model.mistakeTick) { breakOver() }
        .onChange(of: model.stopHint) { carryAway() }
        .task(id: activity) { await driftOff() }
        .sensoryFeedback(.error, trigger: model.mistakeTick)
        .sensoryFeedback(.success, trigger: model.stage) { _, stage in stage == .finished }
    }

    private var isBright: Bool { model.stage == .finished }

    // MARK: - The scene

    /// Where everything rests in the current stage.
    private func makeLook() -> SeaLook {
        var look = SeaLook(level: level(0.495), light: SeaLight.ringing)
        look.bed = nil
        look.deep = 164
        switch model.stage {
        case .ringing:
            look.swell = 2
            look.isRinging = true
            look.pebble.face = .grumpy
            look.pebble.x = isCarriedAway ? -size.width * 1.15 : 0
        case .mission:
            look.light = SeaLight.beforeDawn + 0.7 * model.progress
            look.pebble.face = .during(model.progress)
            switch model.scene {
            case .stones:
                look.level = size.height - 312
                look.pebble.scale = 0.74 * size.width / 390
                look.pebble.x = -90 + 48 * model.progress - 170 * drift
            case .keys:
                look.level = size.height * 0.355
                look.pebble.scale = 0.62 * size.width / 390
                look.pebble.x = -92 + 50 * model.progress - 170 * drift
            case .dive:
                // Only the header stays above the water, and Pebble dives along.
                look.level = topInset + MissionView.headerHeight + 8
                look.deep = 150
                look.bed = size.height * 0.84
                look.bubbles = 1
                look.pebble.x = size.width * 1.2
            }
        case .finished:
            look.level = level(0.502)
            look.light = SeaLight.day
            look.sun = 1
            look.sunX = 0.82
            look.clouds = 1
            look.pebble.face = .awake
            look.pebble.arms = 1
        case .stopped:
            look.pebble.kelp = 1
        }
        return look
    }

    private func level(_ part: CGFloat) -> CGFloat {
        max(size.height * part, topInset + headlineHeight + 126 * size.width / 390)
    }

    private func move(_ animation: Animation) {
        withAnimation(Motion.respecting(reduceMotion, animation)) { look = makeLook() }
    }

    /// The user did something, so Pebble stops drifting and comes back.
    private func touch() {
        activity += 1
        guard drift > 0 else { return }
        drift = 0
        move(Motion.pull)
    }

    /// Doing nothing has a visible price. One second at a time, so a touch never has to undo a long animation.
    private func driftOff() async {
        guard !reduceMotion, model.stage == .mission, model.scene != .dive else { return }
        while !Task.isCancelled, drift < 1 {
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            drift += 1 / 40
            move(.linear(duration: 1))
        }
    }

    private func splash() {
        guard !reduceMotion else { return }
        look.splash = 0
        withAnimation(.easeOut(duration: 0.85)) { look.splash = 1 } completion: { look.splash = 0 }
    }

    /// A wave rolls over Pebble after a wrong answer.
    private func breakOver() {
        touch()
        guard !reduceMotion, model.scene != .dive else { return }
        look.breaker = 0
        withAnimation(.timingCurve(0.4, 0.1, 0.7, 0.9, duration: 1.4)) { look.breaker = 1 } completion: { look.breaker = 0 }
    }

    /// The happy roll: the reward for being up.
    private func celebrate() {
        guard !reduceMotion else { return }
        haptics.play(.roll)
        look.pebble.roll = 0
        withAnimation(.linear(duration: 1.5)) { look.pebble.roll = 1 } completion: { look.pebble.roll = 0 }
        Task {
            try? await Task.sleep(for: .seconds(1.25))
            splash()
        }
    }

    /// A rehearsal shows what Stop does: the tide takes Pebble, and brings it back with the next ring.
    private func carryAway() {
        guard model.stopHint, !reduceMotion else { return }
        isCarriedAway = true
        move(.timingCurve(0.55, 0, 0.8, 0.5, duration: 2.4))
        Task {
            try? await Task.sleep(for: .seconds(3.2))
            isCarriedAway = false
            if model.stage == .ringing { move(Motion.tide) }
        }
    }
}

extension ChallengeViewModel {
    /// Which part of the sea a mission happens in.
    enum MissionScene {
        case stones
        case keys
        /// Under water, with Pebble waiting at the surface.
        case dive
    }

    var scene: MissionScene {
        switch mission {
        case .math: usesNumberKeys ? .keys : .stones
        case .memory, .barcode: .dive
        }
    }
}
