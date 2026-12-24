import SwiftUI

extension Path {
    /// Reads an outline in the notation of the design files, so the two can be compared line by line.
    ///
    /// Supports the absolute commands M, L, H, V, C, Q and Z, which is all the drawings use.
    init(outline: String) {
        self.init()
        var current = CGPoint.zero
        var command: Character = "M"
        var numbers: [CGFloat] = []

        func isComplete() -> Bool {
            switch command {
            case "M", "L": numbers.count == 2
            case "H", "V": numbers.count == 1
            case "C": numbers.count == 6
            case "Q": numbers.count == 4
            default: false
            }
        }
        func point(_ index: Int) -> CGPoint { CGPoint(x: numbers[index], y: numbers[index + 1]) }

        let scanner = Scanner(string: outline)
        scanner.charactersToBeSkipped = CharacterSet(charactersIn: " ,\n")
        while !scanner.isAtEnd {
            if let letters = scanner.scanCharacters(from: .letters) {
                for letter in letters {
                    command = letter
                    numbers = []
                    if letter == "Z" { closeSubpath() }
                }
                continue
            }
            guard let number = scanner.scanDouble() else {
                assertionFailure("Unreadable outline: \(outline)")
                return
            }
            numbers.append(number)
            guard isComplete() else { continue }
            switch command {
            case "M":
                current = point(0)
                move(to: current)
                // Further pairs after a move are lines.
                command = "L"
            case "L":
                current = point(0)
                addLine(to: current)
            case "H":
                current.x = numbers[0]
                addLine(to: current)
            case "V":
                current.y = numbers[0]
                addLine(to: current)
            case "C":
                current = point(4)
                addCurve(to: current, control1: point(0), control2: point(2))
            default:
                current = point(2)
                addQuadCurve(to: current, control: point(0))
            }
            numbers = []
        }
    }

    static func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    static func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }
}
