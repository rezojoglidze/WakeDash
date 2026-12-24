import SwiftUI

/// Pebble on its own, for places without a sea.
public struct PebbleView: View {
    let face: PebbleFace
    let isAlive: Bool

    public init(face: PebbleFace = .asleep, isAlive: Bool = true) {
        self.face = face
        self.isAlive = isAlive
    }

    public var body: some View {
        LivingCanvas(isAlive: isAlive) { context, size, time in
            context.scaleBy(x: size.width / PebbleArt.size.width, y: size.width / PebbleArt.size.width)
            PebblePainter.draw(PebblePose(face: face, time: time), in: context)
        }
        .aspectRatio(PebbleArt.size, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Only the head: the raft, the wake-up check, the mask.
public struct PebbleHead: View {
    let face: PebbleFace
    let isAlive: Bool
    /// Keeps a group from nodding in step.
    let delay: Double

    public init(face: PebbleFace = .asleep, isAlive: Bool = true, delay: Double = 0) {
        self.face = face
        self.isAlive = isAlive
        self.delay = delay
    }

    public var body: some View {
        LivingCanvas(isAlive: isAlive) { context, size, time in
            context.scaleBy(x: size.width / PebbleArt.headSize.width, y: size.width / PebbleArt.headSize.width)
            let time = time.map { $0 + delay }
            context.translateBy(x: 56, y: 92 + 3 * PebblePainter.sway(time, period: 4.6))
            context.rotate(by: .degrees(2.5 * PebblePainter.sway(time, period: 5.2)))
            context.translateBy(x: -56, y: -92)
            PebblePainter.drawHead(face, time: time, in: context)
        }
        .aspectRatio(PebbleArt.headSize, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Pebble in still water, for widgets.
public struct SeaPicture: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.seaPlace) private var place

    let face: PebbleFace
    /// The width of Pebble, as a part of the picture's.
    let pebble: CGFloat
    /// Where the middle of Pebble is, from the left edge (0) to the right one (1).
    let x: CGFloat
    /// The height of the water, as a part of the picture's.
    let water: CGFloat
    /// Black, as in the Dynamic Island.
    let isOnBlack: Bool

    public init(face: PebbleFace = .asleep, pebble: CGFloat, x: CGFloat, water: CGFloat, isOnBlack: Bool = false) {
        self.face = face
        self.pebble = pebble
        self.x = x
        self.water = water
        self.isOnBlack = isOnBlack
    }

    public var body: some View {
        let isDark = colorScheme == .dark || isOnBlack
        let colors = SeaColors(light: isDark ? SeaLight.night : SeaLight.day, place: place)
        GeometryReader { proxy in
            let width = proxy.size.width * pebble, height = proxy.size.height * water
            let pebbleHeight = width * PebbleArt.size.height / PebbleArt.size.width
            let above = width * PebbleArt.waterline / PebbleArt.size.width
            ZStack(alignment: .bottomLeading) {
                isOnBlack ? Color.black : colors.sky
                WaterShape(wavelength: 74, amplitude: 4).fill(colors.foam).frame(height: height + 7).offset(x: -30)
                    .frame(width: proxy.size.width + 40, alignment: .leading)
                PebbleView(face: face, isAlive: false)
                    .frame(width: width)
                    .position(x: proxy.size.width * x, y: proxy.size.height - height + pebbleHeight / 2 - above + 3)
                WaterShape(wavelength: 74, amplitude: 4).fill(colors.sea).frame(height: height)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottomLeading)
            .clipped()
        }
        .accessibilityHidden(true)
    }
}

/// The paw to hold when Pebble asks whether you are still up.
public struct PawPrint: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        PebbleArt.paw.applying(CGAffineTransform(scaleX: rect.width / 66, y: rect.width / 66))
            .offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// A canvas that is redrawn while something in it moves, and rests when nothing should.
///
/// It stands still with Reduce Motion and in Low Power Mode, and off screen the system stops the timeline itself.
struct LivingCanvas: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.seaRests) private var seaRests
    @State private var savesPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var isAlive = true
    /// Draws one frame. The time is `nil` while the picture stands still.
    let draw: (inout GraphicsContext, CGSize, Double?) -> Void

    private var moves: Bool { isAlive && !reduceMotion && !savesPower && !seaRests }

    var body: some View {
        Group {
            if moves {
                // Water this slow gains nothing from 120 frames, and the battery does.
                TimelineView(.animation(minimumInterval: 1 / 60)) { timeline in
                    Canvas { context, size in draw(&context, size, SeaClock.time(at: timeline.date)) }
                }
            } else {
                // Widgets can't have a timeline at all, not even a paused one.
                Canvas { context, size in draw(&context, size, nil) }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)) { _ in
            savesPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }
}

/// One clock for everything that floats, so the sea and what is in it move together.
enum SeaClock {
    private static let start = Date.now

    static func time(at date: Date) -> Double { date.timeIntervalSince(start) }
}
