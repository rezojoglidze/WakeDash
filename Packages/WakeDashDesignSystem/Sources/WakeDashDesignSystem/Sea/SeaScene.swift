import SwiftUI

/// The one scene behind every screen: a sky, a sea and Pebble.
///
/// Screens don't slide over each other. They change this scene inside `withAnimation`, and the same sea
/// rises, falls or lets the camera dive. Everything in it can be animated; what loops (waves, breath, kelp)
/// runs on its own clock.
public struct SeaScene: View {
    @Environment(\.seaPlace) private var place

    /// How far the finger moves the sea for an hour on the tide pole.
    public static let tideHourHeight = SeaPainter.hourHeight

    private let look: SeaLook

    public init(_ look: SeaLook) { self.look = look }

    public var body: some View {
        LivingScene(
            level: look.level, light: look.light, swell: look.swell, sun: look.sun, sunX: look.sunX, clouds: look.clouds,
            deep: look.deep, bed: look.bed ?? 3000, bubbles: look.bubbles, ice: look.ice, breaker: look.breaker,
            splash: look.splash, tideMinutes: look.tide, tideOpacity: look.pole,
            pebbleX: look.pebble.x, pebbleScale: look.pebble.scale, arms: look.pebble.arms, kelp: look.pebble.kelp,
            float: look.pebble.hasRing ? 1 : 0, roll: look.pebble.roll, nudge: look.pebble.nudge,
            peek: look.pebble.peek, face: look.pebble.face, isRinging: look.isRinging, place: place
        )
        .accessibilityHidden(true)
    }
}

/// Describes the scene at rest. Changing a value inside `withAnimation` moves the scene there.
public struct SeaLook: Equatable, Sendable {
    /// The distance from the top to the waterline, in points.
    public var level: CGFloat
    /// See `SeaLight`.
    public var light: Double
    /// 1 is calm, 2 is rough.
    public var swell = 1.0
    /// From below the horizon (0) to high in the sky (1).
    public var sun = 0.0
    /// Where the sun stands, from the left edge (0) to the right one (1).
    public var sunX = 0.5
    /// Only by day.
    public var clouds = 0.0
    /// From the waterline down to where the water gets darker.
    public var deep: CGFloat = 170
    /// The distance from the top to the seabed. `nil` when it is out of sight.
    public var bed: CGFloat?
    public var bubbles = 0.5
    /// 1 freezes the sea.
    public var ice = 0.0
    /// A big wave crossing the screen, from 0 to 1.
    public var breaker = 0.0
    /// Droplets flying up around Pebble, from 0 to 1.
    public var splash = 0.0
    public var isRinging = false
    /// How much of the tide pole can be seen.
    public var pole = 0.0
    /// Minutes after midnight at the waterline.
    public var tide = 0.0
    public var pebble = Pebble()

    public struct Pebble: Equatable, Sendable {
        /// Points to the right of the middle.
        public var x: CGFloat = 0
        /// 1 nearly fills the width of an iPhone.
        public var scale = 1.0
        public var face = PebbleFace.asleep
        /// 1 holds the stone up.
        public var arms = 0.0
        public var kelp = 0.0
        /// Lies on a rubber ring, for days off.
        public var hasRing = false
        /// The happy roll, from 0 to 1. Animate it linearly, then set it back without an animation.
        public var roll = 0.0
        /// Being patted, from 0 to 1, in the same way.
        public var nudge = 0.0
        /// Dives and looks out of the water with only the head, from 0 to 1.
        public var peek = 0.0

        public init(
            x: CGFloat = 0, scale: Double = 1, face: PebbleFace = .asleep, arms: Double = 0, kelp: Double = 0,
            hasRing: Bool = false
        ) {
            self.x = x
            self.scale = scale
            self.face = face
            self.arms = arms
            self.kelp = kelp
            self.hasRing = hasRing
        }
    }

    public init(level: CGFloat, light: Double, pebble: Pebble = Pebble()) {
        self.level = level
        self.light = light
        self.pebble = pebble
    }
}

/// The sand on its own, to stand in front of what scrolls above it.
public struct Sand: View {
    @Environment(\.seaPlace) private var place
    private let light: Double
    private let isFrozen: Bool

    /// - Parameter isFrozen: Covers it with snow.
    public init(light: Double, isFrozen: Bool = false) {
        self.light = light
        self.isFrozen = isFrozen
    }

    public var body: some View {
        LivingCanvas { context, size, time in
            var colors = SeaColors(light: light, place: place)
            if isFrozen { colors.sand = SeaColors.snow(light: light) }
            SeaPainter(size: size, time: time, colors: colors, swell: 1)
                .sand(in: context, at: 6)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

@Animatable
private struct LivingScene: View {
    var level: CGFloat
    var light: Double
    var swell: Double
    var sun: Double
    var sunX: Double
    var clouds: Double
    var deep: CGFloat
    var bed: CGFloat
    var bubbles: Double
    var ice: Double
    var breaker: Double
    var splash: Double
    var tideMinutes: Double
    var tideOpacity: Double
    var pebbleX: CGFloat
    var pebbleScale: Double
    var arms: Double
    var kelp: Double
    var float: Double
    var roll: Double
    var nudge: Double
    var peek: Double
    @AnimatableIgnored var face: PebbleFace
    @AnimatableIgnored var isRinging: Bool
    @AnimatableIgnored var place: SeaPlace

    var body: some View {
        // The swell and the bobbing stop in the ice.
        LivingCanvas(isAlive: ice < 0.99) { context, size, time in
            var colors = SeaColors(light: light, place: place)
            if ice > 0, SeaLight.isBright(light) { colors.sky = colors.sky.mix(with: Color(hex: 0xDCEAF2), by: ice) }
            let painter = SeaPainter(size: size, time: time, colors: colors, swell: swell * (1 - ice))
            painter.sky(in: context, light: light, sun: sun, sunX: sunX, clouds: clouds, level: level)
            if tideOpacity > 0 { painter.tidePole(in: context, minutes: tideMinutes, level: level, opacity: tideOpacity) }
            if isRinging { painter.ringing(in: context, center: CGPoint(x: size.width / 2 + pebbleX, y: level - 62)) }
            painter.water(in: context, at: level - 10, color: colors.foam, isBack: true)
            painter.pebble(
                in: context, at: CGPoint(x: size.width / 2 + pebbleX, y: level), scale: pebbleScale,
                pose: PebblePose(face: face, arms: arms, kelp: kelp, kelpColor: colors.kelp, time: time),
                ring: float, roll: roll, nudge: nudge, dive: peek
            )
            if peek > 0 { painter.peekingHead(in: context, at: CGPoint(x: size.width / 2, y: level), amount: peek, face: face) }
            if splash > 0, splash < 1 {
                painter.splash(in: context, at: CGPoint(x: size.width / 2 + pebbleX, y: level - 10), progress: splash)
            }
            if breaker > 0, breaker < 1 { painter.breaker(in: context, level: level, progress: breaker) }
            painter.water(in: context, at: level, color: colors.sea)
            painter.glints(in: context, level: level)
            painter.water(in: context, at: level + deep, color: colors.deep, amplitude: 5, isBack: true)
            if tideOpacity > 0 { painter.tideLabels(in: context, minutes: tideMinutes, level: level, deep: deep, light: light, opacity: tideOpacity) }
            if ice > 0 { painter.ice(in: context, level: level, amount: ice, light: light) }
            if bubbles > 0 { painter.bubbles(in: context, level: level, amount: bubbles * (1 - ice)) }
            if bed < size.height + 60 { painter.seabed(in: context, at: bed) }
        }
    }
}
