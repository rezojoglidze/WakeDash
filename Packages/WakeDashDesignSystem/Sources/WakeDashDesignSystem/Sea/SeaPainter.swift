import SwiftUI

/// Draws the parts of the sea. All positions are in points of the scene.
struct SeaPainter {
    let size: CGSize
    /// Seconds, or `nil` to hold still.
    let time: Double?
    let colors: SeaColors
    let swell: Double

    private static let wavelength: CGFloat = 80

    private func sway(period: Double, delay: Double = 0) -> Double {
        PebblePainter.sway(time, period: period, delay: delay)
    }

    // MARK: - Sky

    func sky(
        in context: GraphicsContext, light: Double, sun: Double, sunX: Double, clouds: Double, level: CGFloat
    ) {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(colors.sky))

        let stars = 1 - min(light / 1.6, 1)
        if stars > 0 {
            for (index, star) in Self.stars.enumerated() {
                var layer = context
                layer.opacity = stars * (0.62 + 0.38 * sway(period: 3.4, delay: Double(index) * 0.7))
                let center = CGPoint(x: star.x * size.width, y: star.y * size.height)
                layer.fill(.circle(center.x, center.y, star.radius), with: .color(Color(hex: 0xFFE9B8)))
            }
            shootingStar(in: context, opacity: stars)
        }

        // The moon leaves upwards while it gets light.
        if light < 1.5 {
            var moon = context
            moon.translateBy(x: size.width * 0.78, y: size.height * 0.285 - light * size.height * 0.36)
            moon.fill(PebbleArt.moon, with: .color(Color(hex: 0xFFE49A)))
        }

        if light > 1.4 || sun > 0 {
            let radius: CGFloat = 76 - 14 * sun
            // It starts under water and climbs out of it.
            let low = level + radius + 24, high = size.height * 0.2
            let center = CGPoint(x: size.width * sunX, y: low + (high - low) * sun)
            context.fill(.circle(center.x, center.y, radius), with: .color(Color(hex: 0xFF955C)))
        }

        let clouds = clouds * min(max(light - 3, 0), 1)
        if clouds > 0 {
            for (index, cloud) in Self.clouds.enumerated() {
                var layer = context
                layer.opacity = clouds
                layer.translateBy(
                    x: cloud.x * size.width + 12 * sway(period: 16, delay: Double(index) * 5) - (1 - clouds) * 30,
                    y: level - cloud.height
                )
                layer.scaleBy(x: cloud.scale, y: cloud.scale)
                layer.fill(PebbleArt.cloud, with: .color(.white))
            }
        }
    }

    private func shootingStar(in context: GraphicsContext, opacity: Double) {
        guard let time else { return }
        let progress = (time.truncatingRemainder(dividingBy: 11) - 9.8) / 0.8
        guard progress > 0, progress < 1 else { return }
        var layer = context
        layer.opacity = opacity * sin(progress * .pi)
        layer.translateBy(x: size.width * (0.86 - 0.4 * progress), y: size.height * (0.25 + 0.09 * progress))
        layer.rotate(by: .degrees(-25))
        layer.fill(
            Path(roundedRect: CGRect(x: 0, y: 0, width: 52, height: 3), cornerRadius: 1.5),
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0xFFE9B8), Color(hex: 0xFFE9B8).opacity(0)]),
                startPoint: .zero, endPoint: CGPoint(x: 52, y: 0)
            )
        )
    }

    private static let stars: [(x: CGFloat, y: CGFloat, radius: CGFloat)] = [
        (0.09, 0.31, 2.6), (0.36, 0.296, 2), (0.64, 0.318, 2.4), (0.53, 0.339, 2), (0.18, 0.377, 2),
        (0.92, 0.355, 2.4), (0.48, 0.047, 2), (0.9, 0.071, 2.4), (0.06, 0.052, 2),
    ]
    private static let clouds: [(x: CGFloat, height: CGFloat, scale: CGFloat)] = [(0.7, 186, 0.85), (-0.04, 150, 1.05)]

    // MARK: - Water

    /// A body of water from its surface down.
    func water(
        in context: GraphicsContext, at y: CGFloat, color: Color, amplitude: CGFloat = 7, isBack: Bool = false
    ) {
        let speed = isBack ? -1 / 8.5 : 1 / 6.0
        let phase = CGFloat((time ?? 0) * speed).truncatingRemainder(dividingBy: 1) * Self.wavelength
        let height = amplitude * CGFloat(swell)
        let path = Path { path in
            path.move(to: CGPoint(x: 0, y: size.height + 60))
            for x in stride(from: CGFloat(0), through: size.width + 6, by: 6) {
                let angle = (x + phase) / Self.wavelength * 2 * .pi
                path.addLine(to: CGPoint(x: x, y: y + sin(angle) * height))
            }
            path.addLine(to: CGPoint(x: size.width + 6, y: size.height + 60))
            path.closeSubpath()
        }
        context.fill(path, with: .color(color))
    }

    /// Light on the surface.
    func glints(in context: GraphicsContext, level: CGFloat) {
        guard time != nil else { return }
        for (index, glint) in Self.glints.enumerated() {
            let shine = max(sway(period: 3.6, delay: Double(index) * 0.9), 0)
            guard shine > 0 else { continue }
            var layer = context
            layer.opacity = 0.5 * shine
            let width = glint.width * (0.4 + 0.6 * shine)
            layer.fill(
                Path(roundedRect: CGRect(x: glint.x * size.width - width / 2, y: level + glint.y, width: width, height: 4), cornerRadius: 2),
                with: .color(.white)
            )
        }
    }

    private static let glints: [(x: CGFloat, y: CGFloat, width: CGFloat)] = [
        (0.14, 22, 34), (0.42, 34, 26), (0.74, 18, 40), (0.88, 44, 22), (0.27, 50, 20),
    ]

    func bubbles(in context: GraphicsContext, level: CGFloat, amount: Double) {
        guard let time else { return }
        for (index, bubble) in Self.bubbles.enumerated() {
            let progress = ((time + bubble.delay) / bubble.duration).truncatingRemainder(dividingBy: 1)
            let bottom = size.height * 0.86, top = max(level + 24, bottom - size.height * 0.36)
            guard bottom > top else { return }
            var layer = context
            layer.opacity = amount * 0.7 * sin(progress * .pi)
            let radius = bubble.radius * (0.5 + 0.6 * progress)
            let x = bubble.x * size.width + 6 * sin(progress * 5 + Double(index))
            layer.stroke(.circle(x, bottom + (top - bottom) * progress, radius), with: .color(Color(hex: 0xBFE3E0)), lineWidth: 2)
        }
    }

    private static let bubbles: [(x: CGFloat, radius: CGFloat, delay: Double, duration: Double)] = [
        (0.15, 5, 0, 5.5), (0.19, 3, 1.8, 4.6), (0.82, 6, 0.9, 6), (0.85, 3.5, 3, 5), (0.52, 4, 2.4, 6.4), (0.38, 3, 4, 5.2),
    ]

    func seabed(in context: GraphicsContext, at y: CGFloat) {
        kelp(in: context, at: y)
        sand(in: context, at: y)
    }

    private func kelp(in context: GraphicsContext, at y: CGFloat) {
        kelpStrand(in: context, root: CGPoint(x: size.width * 0.03, y: y + 30), height: 170, delay: 0)
        kelpStrand(in: context, root: CGPoint(x: size.width * 0.985, y: y + 34), height: 136, delay: 1.9)
    }

    func sand(in context: GraphicsContext, at y: CGFloat) {
        let path = Path { path in
            path.move(to: CGPoint(x: 0, y: size.height + 60))
            for x in stride(from: CGFloat(0), through: size.width + 6, by: 6) {
                path.addLine(to: CGPoint(x: x, y: y + sin((x + 24) / Self.wavelength * 2 * .pi) * 4.5))
            }
            path.addLine(to: CGPoint(x: size.width + 6, y: size.height + 60))
            path.closeSubpath()
        }
        context.fill(path, with: .color(colors.sand))
    }

    private func kelpStrand(in context: GraphicsContext, root: CGPoint, height: CGFloat, delay: Double) {
        /// Bends more towards the tip, like something that holds on at the bottom.
        func point(_ height01: CGFloat, _ offset: CGFloat = 0) -> CGPoint {
            let bend = (6 * sin(height01 * 5) + CGFloat(sway(period: 5, delay: delay + Double(height01))) * 11 * height01)
            return CGPoint(x: root.x + bend + offset, y: root.y - height * height01)
        }
        let stem = Path { path in
            path.move(to: point(0))
            for step in stride(from: CGFloat(0.1), through: 1, by: 0.1) { path.addLine(to: point(step)) }
        }
        context.stroke(stem, with: .color(colors.kelp), style: .init(lineWidth: 9, lineCap: .round, lineJoin: .round))
        for (index, base) in [0.18, 0.4, 0.62, 0.82].enumerated() {
            let side: CGFloat = index.isMultiple(of: 2) ? 1 : -1
            let from = point(base), tip = point(base + 0.17, 30 * side)
            let leaf = Path { path in
                path.move(to: from)
                path.addQuadCurve(to: tip, control: CGPoint(x: from.x + 28 * side, y: from.y - 2))
                path.addQuadCurve(to: from, control: CGPoint(x: from.x + 6 * side, y: tip.y + 6))
            }
            context.fill(leaf, with: .color(colors.kelp))
        }
    }

    // MARK: - Pebble

    /// How Pebble moves through its happy roll: down, over, and back with a splash.
    static func rollPosition(_ progress: Double) -> (lift: CGFloat, angle: Double) {
        func ease(_ value: Double) -> Double { value * value * (3 - 2 * value) }
        switch progress {
        case ...0, 1...: return (0, 0)
        case ..<0.14: return (22 * ease(progress / 0.14), 0)
        case ..<0.52:
            let part = ease((progress - 0.14) / 0.38)
            return (22 - 150 * part, 190 * part)
        case ..<0.84:
            let part = ease((progress - 0.52) / 0.32)
            return (-128 + 148 * part, 190 + 170 * part)
        default:
            return (20 * (1 - ease((progress - 0.84) / 0.16)), 360)
        }
    }

    func pebble(
        in context: GraphicsContext, at waterline: CGPoint, scale: Double, pose: PebblePose, ring: Double,
        roll: Double, nudge: Double, dive: Double = 0
    ) {
        let width = 336 * scale
        let unit = width / PebbleArt.size.width
        let rough = max(swell - 1, 0)
        let period = 4.6 - 3.5 * min(rough, 1)
        let (lift, rollAngle) = Self.rollPosition(roll)
        let wobble = sin(nudge * .pi * 3) * (1 - nudge) * 9
        let bob = (4 + 9 * rough) * sway(period: period) + lift + abs(wobble) * 0.8
        let tilt = (1.4 + 7 * rough) * sway(period: period, delay: 0.25) + wobble

        var layer = context
        layer.translateBy(x: waterline.x, y: waterline.y + CGFloat(bob) * unit + 220 * dive - 24 * unit * ring)
        layer.rotate(by: .degrees(tilt + rollAngle))
        if ring > 0 {
            var rubber = layer
            rubber.opacity = ring
            rubber.fill(.ellipse(0, 0, 146 * unit, 42 * unit), with: .color(Color(hex: 0xFF7A5C)))
        }
        var body = layer
        body.scaleBy(x: unit, y: unit)
        body.translateBy(x: -165, y: -PebbleArt.waterline - 22 * ring)
        PebblePainter.draw(pose, in: body)
        if ring > 0 {
            var rubber = layer
            rubber.opacity = ring
            rubber.scaleBy(x: unit, y: unit)
            rubber.fill(
                Path(outline: "M-146 0C-136 46 136 46 146 0C136 26 -136 26 -146 0Z"), with: .color(Color(hex: 0xE5613F))
            )
        }
    }

    func peekingHead(in context: GraphicsContext, at waterline: CGPoint, amount: Double, face: PebbleFace) {
        let width: CGFloat = 236
        var layer = context
        layer.translateBy(
            x: waterline.x - width / 2, y: waterline.y - 178 + 270 * (1 - amount) + 5 * CGFloat(sway(period: 4.6))
        )
        layer.scaleBy(x: width / PebbleArt.headSize.width, y: width / PebbleArt.headSize.width)
        PebblePainter.drawHead(face, time: time, in: layer)
    }

    func splash(in context: GraphicsContext, at center: CGPoint, progress: Double) {
        let out = 1 - pow(1 - progress, 2.2)
        for drop in Self.drops {
            var layer = context
            layer.opacity = 1 - pow(progress, 3)
            let position = CGPoint(
                x: center.x + drop.start + drop.x * out, y: center.y - drop.y * out + 60 * progress * progress
            )
            layer.fill(.circle(position.x, position.y, drop.radius * (1 - 0.55 * progress)), with: .color(Color(hex: 0xD8F1EA)))
        }
    }

    private static let drops: [(start: CGFloat, x: CGFloat, y: CGFloat, radius: CGFloat)] = [
        (-50, -86, 92, 5), (-30, -46, 142, 8), (-8, -14, 172, 6), (12, 18, 160, 9), (34, 52, 134, 6), (56, 90, 96, 7),
    ]

    func ringing(in context: GraphicsContext, center: CGPoint) {
        for index in 0..<3 {
            let progress = time.map { (($0 + Double(index) * 0.53) / 1.6).truncatingRemainder(dividingBy: 1) }
                ?? Double(index + 1) / 4
            var layer = context
            layer.opacity = 0.9 * (1 - progress)
            layer.stroke(.circle(center.x, center.y, 34 + 118 * progress), with: .color(Color(hex: 0xFFB35C)), lineWidth: 5)
        }
    }

    func breaker(in context: GraphicsContext, level: CGFloat, progress: Double) {
        var layer = context
        layer.translateBy(x: size.width - (size.width + 470) * progress, y: level - 262)
        layer.fill(PebbleArt.breaker, with: .color(colors.sea))
        layer.stroke(PebbleArt.breakerCrest, with: .color(colors.foam), style: .init(lineWidth: 12, lineCap: .round))
    }

    // MARK: - Ice

    func ice(in context: GraphicsContext, level: CGFloat, amount: Double, light: Double) {
        var layer = context
        layer.opacity = amount
        let isBright = SeaLight.isBright(light)
        layer.fill(
            Path(CGRect(x: 0, y: level, width: size.width, height: size.height)),
            with: .color(Color(hex: isBright ? 0x8FBFD6 : 0x2F5C74))
        )
        let edge: [CGFloat] = [56, 46, 66, 58, 48, 70, 46, 66, 42, 60, 44]
        let slab = Path { path in
            path.move(to: CGPoint(x: 0, y: level))
            path.addLine(to: CGPoint(x: size.width, y: level))
            for (index, depth) in edge.reversed().enumerated() {
                path.addLine(to: CGPoint(x: size.width * (1 - CGFloat(index) / CGFloat(edge.count - 1)), y: level + depth))
            }
            path.closeSubpath()
        }
        layer.fill(slab, with: .color(Color(hex: isBright ? 0xF4FBFE : 0xA9CBDA)))
        layer.translateBy(x: 0, y: level)
        layer.stroke(
            PebbleArt.iceCracks, with: .color(Color(hex: isBright ? 0xA9CFE0 : 0x6F9DB2)),
            style: .init(lineWidth: 4, lineCap: .round, lineJoin: .round)
        )
    }

    // MARK: - Tide pole

    /// The height of an hour on the tide pole.
    static let hourHeight: CGFloat = 70

    func tidePole(in context: GraphicsContext, minutes: Double, level: CGFloat, opacity: Double) {
        let x = size.width - 64
        var layer = context
        layer.opacity = opacity
        layer.clip(to: Path(roundedRect: CGRect(x: x, y: level - 206, width: 26, height: size.height), cornerRadius: 13))
        layer.fill(Path(CGRect(x: x, y: 0, width: 26, height: size.height)), with: .color(Color(hex: 0xFFF4DF)))
        // Stripes move with the hours, so the pole rolls when the sea has reached its highest or lowest point.
        let half = Self.hourHeight / 2
        let offset = CGFloat(minutes / 60).truncatingRemainder(dividingBy: 1) * Self.hourHeight
        for y in stride(from: level + offset - 30 * half, through: size.height + half, by: Self.hourHeight) {
            layer.fill(Path(CGRect(x: x, y: y, width: 26, height: half)), with: .color(Color(hex: 0xFF7A5C)))
        }
    }

    func tideLabels(in context: GraphicsContext, minutes: Double, level: CGFloat, deep: CGFloat, light: Double, opacity: Double) {
        let nearest = Int((minutes / 60).rounded())
        for hour in (nearest - 4)...(nearest + 4) {
            // Later hours are higher up.
            let y = level - (CGFloat(hour) - CGFloat(minutes / 60)) * Self.hourHeight
            // Not on the waves, where nobody could read it, and not behind what stands in the deep.
            guard y > level - 196, y < level + min(150, deep - 8), abs(y - level) > 16 else { continue }
            var layer = context
            layer.opacity = opacity
            let isUnderWater = y > level + 4
            layer.draw(
                Text(Self.label(hour: (hour % 24 + 24) % 24))
                    .font(Typography.fixed(17, .semibold))
                    .foregroundStyle(isUnderWater ? Color(hex: 0xE2F5F1) : SeaLight.ink(light)),
                at: CGPoint(x: size.width - 78, y: y), anchor: .trailing
            )
        }
    }

    private static func label(hour: Int) -> String {
        let date = Calendar.current.date(from: DateComponents(year: 2001, month: 1, day: 15, hour: hour)) ?? .now
        return date.formatted(.dateTime.hour())
    }
}
