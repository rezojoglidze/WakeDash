import SwiftUI

/// Every outline of Pebble, in the coordinates of the design files. `Scripts/generate_icon.sh` compiles this
/// file too, so the icon can't drift away from the character.
enum PebbleArt {
    /// Pebble floating on its back.
    static let size = CGSize(width: 330, height: 170)
    /// Where the water crosses the body.
    static let waterline: CGFloat = 136

    static let fur = Color(hex: 0x8C5B3A)
    static let darkFur = Color(hex: 0x6F452B)
    static let belly = Color(hex: 0xB98B68)
    static let face = Color(hex: 0xF3DDBE)
    static let ink = Color(hex: 0x2A1A12)
    static let stone = Color(hex: 0x8FA3A8)
    static let stoneShine = Color(hex: 0xC5D2D4)

    static let tailBack = Path(outline: "M262 92C282 60 300 48 316 54C322 66 312 84 288 104Z")
    static let tailFront = Path(outline: "M280 100C302 78 320 74 328 84C328 98 310 110 290 114Z")
    static let body = Path(outline: """
        M70 118C84 74 132 62 190 66C244 70 292 88 296 116C298 146 240 160 176 158C112 156 62 146 70 118Z
        """)
    static let bellyPatch = Path(outline: """
        M96 108C116 82 160 76 200 80C236 84 260 96 262 110C240 128 120 130 96 108Z
        """)
    static let kelpBands = Path(outline: "M206 66C222 86 222 128 208 158M232 72C246 92 246 124 236 152")
    static let kelpLeaf = Path(outline: "M216 84C232 72 246 70 256 60C250 82 236 92 218 94Z")
    static let heldStone = Path(outline: """
        M4 26C4 8 20 0 34 2C50 4 58 16 56 28C54 42 40 46 26 44C12 42 4 38 4 26Z
        """)
    static let heldStoneShine = Path(outline: "M14 18C20 8 32 6 40 10")

    // MARK: - Head, 112 by 108

    static let headSize = CGSize(width: 112, height: 108)
    static let headOrigin = CGPoint(x: 6, y: 34)
    static let ears = Path { path in
        path.addPath(.circle(20, 26, 12))
        path.addPath(.circle(92, 26, 12))
    }
    static let innerEars = Path { path in
        path.addPath(.circle(20, 27, 5.5))
        path.addPath(.circle(92, 27, 5.5))
    }
    static let skull = Path.ellipse(56, 58, 50, 46)
    static let muzzle = Path(outline: """
        M56 40C80 34 102 52 98 76C92 98 74 106 56 106C38 106 20 98 14 76C10 52 32 34 56 40Z
        """)
    static let nose = Path(outline: "M46 72Q56 66 66 72Q64 82 56 83Q48 82 46 72Z")
    static let whiskers = Path(outline: "M26 82L8 80M26 88L10 92M86 82L104 80M86 88L102 92")
    static let calmMouth = Path(outline: "M56 83V88M46 92Q52 94 56 88Q60 94 66 92")
    static let smile = Path(outline: "M44 87Q56 101 68 87Z")
    static let eyes: [CGFloat] = [35, 77]
    static let eyeLine: CGFloat = 60

    static func closedEye(_ x: CGFloat) -> Path {
        Path { path in
            path.move(to: CGPoint(x: x - 10, y: eyeLine))
            path.addQuadCurve(to: CGPoint(x: x + 10, y: eyeLine), control: CGPoint(x: x, y: eyeLine + 10))
        }
    }

    static func sleepyEye(_ x: CGFloat) -> Path {
        Path { path in
            path.addArc(
                center: CGPoint(x: x, y: eyeLine - 1), radius: 9,
                startAngle: .zero, endAngle: .degrees(180), clockwise: false
            )
            path.closeSubpath()
        }
    }

    static func eyelid(_ x: CGFloat) -> Path {
        Path { path in
            path.move(to: CGPoint(x: x - 12, y: eyeLine - 2))
            path.addLine(to: CGPoint(x: x + 12, y: eyeLine - 2))
        }
    }

    // MARK: - Things around Pebble

    /// A paw print, 66 by 66.
    static let paw = Path { path in
        path.addPath(Path(outline: "M33 30C46 30 54 40 52 50C50 58 41 55 33 55C25 55 16 58 14 50C12 40 20 30 33 30Z"))
        path.addPath(.ellipse(13, 28, 6, 8))
        path.addPath(.ellipse(26, 16, 6.5, 9))
        path.addPath(.ellipse(41, 16, 6.5, 9))
        path.addPath(.ellipse(54, 28, 6, 8))
    }
    /// A crescent, 64 by 64.
    static let moon = Path.circle(31, 32, 24).subtracting(.circle(42, 22, 20))
    /// A cloud, 110 by 46.
    static let cloud = Path { path in
        path.addPath(.circle(26, 27, 18))
        path.addPath(.circle(48, 24, 23))
        path.addPath(.circle(78, 24, 20))
        path.addRoundedRect(in: CGRect(x: 8, y: 22, width: 90, height: 23), cornerSize: CGSize(width: 11, height: 11))
    }
    /// One half of a shell, 100 by 94. It turns on the hinge at the bottom.
    static let shell = Path(outline: "M50 88L6 46C2 22 22 6 50 6C78 6 98 22 94 46Z")
    static let shellRibs = Path(outline: """
        M50 84L22 18M50 84L38 9M50 84L62 9M50 84L78 18M50 84L8 40M50 84L92 40
        """)
    /// A diving mask, 390 by 280.
    static let mask = Path(outline: """
        M96 20H294C346 20 372 60 372 124C372 208 340 262 284 262C246 262 238 226 195 226C152 226 144 262 106 262\
        C50 262 18 208 18 124C18 60 44 20 96 20Z
        """)
    static let maskGlass = Path(outline: """
        M100 42H290C332 42 350 74 350 126C350 192 326 238 284 238C252 238 240 204 195 204C150 204 138 238 106 238\
        C64 238 40 192 40 126C40 74 58 42 100 42Z
        """)
    static let maskStraps = Path(outline: "M0 130H40V190H0ZM350 130H390V190H350Z")
    static let maskShine = Path(outline: "M66 92C70 70 84 58 104 56")
    /// The wave that rolls over Pebble after a wrong answer, 420 by 400.
    static let breaker = Path(outline: """
        M0 270C90 268 130 120 236 96C306 82 330 140 296 160C276 172 258 160 262 146C214 170 250 262 420 270V900H0Z
        """)
    static let breakerCrest = Path(outline: "M96 220C140 150 180 112 236 96C306 82 330 140 296 160C276 172 258 160 262 146")
    static let iceCracks = Path(outline: "M70 0L96 26L82 44M232 0L214 22L238 40M330 0L322 18")
}

extension Color {
    /// For drawings only. Interface colors live in the asset catalog, where they adapt to dark mode.
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255
        )
    }
}
