import SwiftUI

/// The otters seen from above, holding on to each other. Pebble is the last to have joined and awake.
public struct RaftScene: View {
    @Environment(\.seaPlace) private var place
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let size: Int
    @State private var arrival = 0.0

    public init(size: Int) { self.size = size }

    public var body: some View {
        let colors = place.swatch(isDark: colorScheme == .dark)
        DrawnRaft(places: RaftArrangement.places(min(size, RaftArrangement.maximum)), arrival: arrival, water: colors.sea, waves: colors.deep)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(Motion.respecting(reduceMotion, .spring(duration: 1.6, bounce: 0.15).delay(0.35))) { arrival = 1 }
            }
    }
}

/// Where the otters lie: a hexagon that grows from the middle, in units of one otter.
enum RaftArrangement {
    /// Three full rings. More would be too small to recognize, and the number is written next to it.
    static let maximum = 37

    static func places(_ count: Int) -> [CGPoint] {
        var cells = [(q: 0, r: 0)]
        let directions = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)]
        var ring = 1
        while cells.count < count {
            // From the last corner of the ring, once around it.
            var cell = (q: ring * directions[4].0, r: ring * directions[4].1)
            for direction in directions {
                for _ in 0..<ring {
                    cells.append(cell)
                    cell = (cell.q + direction.0, cell.r + direction.1)
                }
            }
            ring += 1
        }
        let places = cells.prefix(max(count, 1)).map { cell in
            CGPoint(x: CGFloat(cell.q) + CGFloat(cell.r) / 2, y: CGFloat(cell.r) * 0.88)
        }
        // An unfinished ring would hang to one side.
        let xs = places.map(\.x), ys = places.map(\.y)
        let x = ((xs.min() ?? 0) + (xs.max() ?? 0)) / 2, y = ((ys.min() ?? 0) + (ys.max() ?? 0)) / 2
        return places.map { CGPoint(x: $0.x - x, y: $0.y - y) }
    }
}

@Animatable
private struct DrawnRaft: View {
    @AnimatableIgnored var places: [CGPoint]
    var arrival: Double
    @AnimatableIgnored var water: Color
    @AnimatableIgnored var waves: Color

    var body: some View {
        LivingCanvas { context, size, time in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(water))
            drawWaves(in: context, size: size, time: time)

            // As large as fits, but a few otters don't fill the screen.
            let halfWidth = (places.map { abs($0.x) }.max() ?? 0) + 0.62
            let halfHeight = (places.map { abs($0.y) }.max() ?? 0) + 0.58
            let unit = min(size.width / 2 / halfWidth, size.height / 2 / halfHeight, 112)
            let drift = CGPoint(
                x: 5 * PebblePainter.sway(time, period: 9), y: 4 * PebblePainter.sway(time, period: 7, delay: 1)
            )
            let points = places.enumerated().map { index, place in
                let isLast = index == places.count - 1 && places.count > 1
                let away = isLast ? CGFloat(1 - arrival) * size.width : 0
                return CGPoint(
                    x: size.width / 2 + place.x * unit + drift.x + away
                        + 3 * PebblePainter.sway(time, period: 6, delay: Double(index) * 0.7),
                    y: size.height / 2 + place.y * unit + drift.y
                        + 3 * PebblePainter.sway(time, period: 5, delay: Double(index) * 1.1)
                )
            }
            drawArms(between: points, unit: unit, in: context)
            for (index, point) in points.enumerated() {
                let scale = unit * 0.92 / PebbleArt.headSize.width
                var head = context
                head.translateBy(x: point.x, y: point.y)
                head.rotate(by: .degrees(4 * PebblePainter.sway(time, period: 5.4, delay: Double(index) * 0.9)))
                head.scaleBy(x: scale, y: scale)
                head.translateBy(x: -PebbleArt.headSize.width / 2, y: -PebbleArt.headSize.height / 2)
                PebblePainter.drawHead(
                    index == points.count - 1 ? .awake : .asleep, time: time.map { $0 + Double(index) * 0.9 }, in: head
                )
            }
        }
    }

    /// Neighbors hold on to each other. The last one takes hold when it has arrived.
    private func drawArms(between points: [CGPoint], unit: CGFloat, in context: GraphicsContext) {
        for (index, point) in points.enumerated() {
            for other in points[(index + 1)...] where hypot(other.x - point.x, other.y - point.y) < unit * 1.12 {
                let path = Path { path in
                    path.move(to: point)
                    path.addLine(to: other)
                }
                context.stroke(path, with: .color(Color(hex: 0x70452A)), style: .init(lineWidth: unit * 0.16, lineCap: .round))
            }
        }
    }

    private static let waves: [(x: CGFloat, y: CGFloat)] = [
        (0.05, 0.08), (0.62, 0.05), (0.8, 0.3), (0.02, 0.42), (0.86, 0.62), (0.08, 0.78), (0.52, 0.93), (0.3, 0.2),
    ]

    private func drawWaves(in context: GraphicsContext, size: CGSize, time: Double?) {
        for (index, wave) in Self.waves.enumerated() {
            let x = wave.x * size.width + 8 * PebblePainter.sway(time, period: 7, delay: Double(index))
            let y = wave.y * size.height
            let path = Path { path in
                path.move(to: CGPoint(x: x, y: y))
                path.addCurve(
                    to: CGPoint(x: x + 84, y: y), control1: CGPoint(x: x + 28, y: y - 16), control2: CGPoint(x: x + 56, y: y + 16)
                )
            }
            context.stroke(path, with: .color(waves), style: .init(lineWidth: 4, lineCap: .round))
        }
    }
}
