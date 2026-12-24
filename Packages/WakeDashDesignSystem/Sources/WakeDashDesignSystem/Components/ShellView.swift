import SwiftUI

/// A shell that opens like a yawn, with or without a pearl in it.
public struct ShellView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public enum Inside: Equatable, Sendable {
        case closed
        case empty
        /// With a number when the order matters.
        case pearl(Int?)
    }

    let inside: Inside
    let color: StoneColor

    public init(_ inside: Inside, color: StoneColor) {
        self.inside = inside
        self.color = color
    }

    private var isOpen: Bool { inside != .closed }
    private var hasPearl: Bool { if case .pearl = inside { true } else { false } }

    public var body: some View {
        ZStack {
            Outline(path: PebbleArt.shell).fill(Color(hex: 0xFFE1D2))
            pearl
            lid
            Outline(path: Path(roundedRect: CGRect(x: 36, y: 82, width: 28, height: 11), cornerRadius: 5)).fill(ribs)
        }
        .aspectRatio(100 / 94, contentMode: .fit)
        .accessibilityHidden(true)
    }

    /// Falls open towards you on the hinge.
    private var lid: some View {
        ZStack {
            Outline(path: PebbleArt.shell).fill(color.color)
            Outline(path: PebbleArt.shellRibs).stroke(ribs, style: .init(lineWidth: 3, lineCap: .round))
        }
        .scaleEffect(y: isOpen ? 0.3 : 1, anchor: UnitPoint(x: 0.5, y: 0.94))
        .animation(Motion.respecting(reduceMotion, .spring(duration: 0.5, bounce: 0.3)), value: isOpen)
    }

    private var pearl: some View {
        GeometryReader { proxy in
            let side = proxy.size.width * 0.36
            ZStack {
                Circle().fill(.white)
                if case .pearl(let number?) = inside {
                    Text(number, format: .number)
                        .font(Typography.fixed(side * 0.6, .semibold))
                        .foregroundStyle(Palette.onAmber)
                } else {
                    Circle().fill(Color(hex: 0xDCEBEE)).frame(width: side * 0.3).offset(x: -side * 0.15, y: -side * 0.15)
                }
            }
            .frame(width: side, height: side)
            .position(x: proxy.size.width / 2, y: proxy.size.height * 0.5)
        }
        .scaleEffect(hasPearl ? 1 : 0.2)
        .opacity(hasPearl ? 1 : 0)
        .animation(Motion.respecting(reduceMotion, .spring(duration: 0.45, bounce: 0.5)), value: hasPearl)
    }

    private var ribs: Color {
        switch color {
        case .gold: Color(hex: 0xD9A543)
        case .coral: Color(hex: 0xD96A49)
        case .slate: Color(hex: 0x7B98A1)
        }
    }

    /// An outline drawn in a 100 by 94 box.
    private struct Outline: Shape {
        let path: Path

        func path(in rect: CGRect) -> Path {
            path.applying(CGAffineTransform(scaleX: rect.width / 100, y: rect.height / 94)).offsetBy(dx: rect.minX, dy: rect.minY)
        }
    }
}
