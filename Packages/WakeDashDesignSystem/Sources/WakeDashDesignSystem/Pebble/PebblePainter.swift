import SwiftUI

/// How awake Pebble is.
public enum PebbleFace: Int, CaseIterable, Sendable {
    case asleep
    /// One eye open, and not happy about it.
    case oneEye
    case grumpy
    case awake

    /// Wakes up with the mission: one eye for the first step, both when it is nearly done.
    public static func during(_ progress: Double) -> PebbleFace { progress > 0 ? .grumpy : .oneEye }
}

/// What Pebble's joints are doing at one moment.
struct PebblePose {
    var face = PebbleFace.asleep
    /// 0 rests the stone on the belly, 1 holds it up high.
    var arms = 0.0
    /// The kelp Pebble wraps itself in to sleep.
    var kelp = 0.0
    var kelpColor = Color(hex: 0x4C9258)
    /// Seconds, or `nil` to hold still.
    var time: Double?
}

/// Draws Pebble into a canvas, joint by joint.
enum PebblePainter {
    /// A slow wave between -1 and 1.
    static func sway(_ time: Double?, period: Double, delay: Double = 0) -> Double {
        time.map { sin(($0 - delay) / period * 2 * .pi) } ?? 0
    }

    /// Draws in Pebble's own coordinates: 330 by 170, with the water at 112.
    static func draw(_ pose: PebblePose, in context: GraphicsContext) {
        let breath = (sway(pose.time, period: 4.6) + 1) / 2

        var tail = context
        tail.rotate(by: .degrees(2.5 + 5.5 * sway(pose.time, period: 3.8)), around: CGPoint(x: 272, y: 104))
        tail.fill(PebbleArt.tailBack, with: .color(PebbleArt.darkFur))
        tail.fill(PebbleArt.tailFront, with: .color(PebbleArt.fur))

        var body = context
        body.scale(x: 1 + 0.015 * breath, y: 1 + 0.05 * breath, around: CGPoint(x: 180, y: 158))
        body.fill(PebbleArt.body, with: .color(PebbleArt.fur))
        body.fill(PebbleArt.bellyPatch, with: .color(PebbleArt.belly))

        if pose.kelp > 0 {
            var kelp = context
            kelp.opacity = pose.kelp
            kelp.stroke(PebbleArt.kelpBands, with: .color(pose.kelpColor), style: .init(lineWidth: 11, lineCap: .round))
            kelp.fill(PebbleArt.kelpLeaf, with: .color(pose.kelpColor))
        }

        var arms = context
        arms.translateBy(x: 0, y: -4 * breath)
        drawArms(raised: pose.arms, in: arms)

        var head = context
        head.translateBy(x: PebbleArt.headOrigin.x, y: PebbleArt.headOrigin.y)
        head.rotate(by: .degrees(2 * sway(pose.time, period: 4.6, delay: 0.4)), around: CGPoint(x: 56, y: 92))
        drawHead(pose.face, time: pose.time, in: head)
    }

    private static func drawArms(raised: Double, in context: GraphicsContext) {
        func mix(_ low: CGFloat, _ high: CGFloat) -> CGFloat { low + (high - low) * raised }
        var stone = context
        stone.translateBy(x: mix(142, 150), y: mix(46, 6))
        stone.fill(PebbleArt.heldStone, with: .color(PebbleArt.stone))
        stone.stroke(PebbleArt.heldStoneShine, with: .color(PebbleArt.stoneShine), style: .init(lineWidth: 5, lineCap: .round))

        let arms = Path { path in
            path.move(to: CGPoint(x: mix(126, 136), y: mix(104, 92)))
            path.addCurve(
                to: CGPoint(x: mix(150, 160), y: mix(74, 46)),
                control1: CGPoint(x: mix(132, 140), y: mix(86, 66)), control2: CGPoint(x: mix(140, 148), y: mix(78, 54))
            )
            path.move(to: CGPoint(x: mix(222, 218), y: mix(104, 92)))
            path.addCurve(
                to: CGPoint(x: mix(198, 200), y: mix(74, 46)),
                control1: CGPoint(x: mix(216, 214), y: mix(86, 66)), control2: CGPoint(x: mix(208, 208), y: mix(78, 54))
            )
        }
        context.stroke(arms, with: .color(PebbleArt.darkFur), style: .init(lineWidth: 18, lineCap: .round))
    }

    /// Draws in the head's own coordinates: 112 by 108.
    static func drawHead(_ face: PebbleFace, time: Double?, in context: GraphicsContext) {
        let ink = GraphicsContext.Shading.color(PebbleArt.ink)
        context.fill(PebbleArt.ears, with: .color(PebbleArt.darkFur))
        context.fill(PebbleArt.innerEars, with: .color(PebbleArt.belly))
        context.fill(PebbleArt.skull, with: .color(PebbleArt.fur))
        context.fill(PebbleArt.muzzle, with: .color(PebbleArt.face))
        context.stroke(PebbleArt.whiskers, with: .color(PebbleArt.darkFur), style: .init(lineWidth: 2.4, lineCap: .round))
        context.fill(PebbleArt.nose, with: ink)

        if face == .awake {
            context.fill(PebbleArt.smile, with: ink)
            context.stroke(PebbleArt.smile, with: ink, style: .init(lineWidth: 3, lineJoin: .round))
        } else {
            context.stroke(PebbleArt.calmMouth, with: ink, style: .init(lineWidth: 3, lineCap: .round))
        }

        var eyes = context
        if face == .awake || face == .grumpy, isBlinking(time) {
            eyes.scale(x: 1, y: 0.1, around: CGPoint(x: 56, y: PebbleArt.eyeLine))
        }
        for (index, x) in PebbleArt.eyes.enumerated() {
            switch (face, index) {
            case (.asleep, _), (.oneEye, 1):
                eyes.stroke(PebbleArt.closedEye(x), with: ink, style: .init(lineWidth: 4.5, lineCap: .round))
            case (.awake, _):
                eyes.fill(.circle(x, PebbleArt.eyeLine, 8), with: ink)
                eyes.fill(.circle(x + 2.5, PebbleArt.eyeLine - 3, 2.8), with: .color(.white))
            default:
                eyes.fill(PebbleArt.sleepyEye(x), with: ink)
                eyes.stroke(PebbleArt.eyelid(x), with: ink, style: .init(lineWidth: 4, lineCap: .round))
            }
        }
    }

    private static func isBlinking(_ time: Double?) -> Bool {
        time.map { $0.truncatingRemainder(dividingBy: 4.4) > 4.24 } ?? false
    }
}

private extension GraphicsContext {
    mutating func rotate(by angle: Angle, around anchor: CGPoint) {
        translateBy(x: anchor.x, y: anchor.y)
        rotate(by: angle)
        translateBy(x: -anchor.x, y: -anchor.y)
    }

    mutating func scale(x: CGFloat, y: CGFloat, around anchor: CGPoint) {
        translateBy(x: anchor.x, y: anchor.y)
        scaleBy(x: x, y: y)
        translateBy(x: -anchor.x, y: -anchor.y)
    }
}
