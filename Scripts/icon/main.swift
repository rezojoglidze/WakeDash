// Draws the app icon variants and the launch image from Pebble's own outlines. Run `Scripts/generate_icon.sh`.
import AppKit
import SwiftUI

struct Look {
    var face = PebbleFace.awake
    var sky: UInt32, foam: UInt32, sea: UInt32
    var isNight = false
    var isGray = false

    static let light = Look(sky: 0xFFE49A, foam: 0xD8F1EA, sea: 0x177C7E)
    static let dark = Look(face: .asleep, sky: 0x0C2030, foam: 0x8FC3C0, sea: 0x165461, isNight: true)
    /// iOS colors it by brightness, so only the grays matter.
    static let tinted = Look(sky: 0x050505, foam: 0x8C8C8C, sea: 0x3A3A3A, isGray: true)
}

/// Pebble's head above the water, in a square of 1024 points.
struct Icon: View {
    let look: Look

    var body: some View {
        Canvas { context, size in
            let side = size.width
            func wave(_ y: CGFloat, _ phase: CGFloat, _ color: UInt32) {
                let path = Path { path in
                    path.move(to: CGPoint(x: 0, y: side))
                    for x in stride(from: CGFloat(0), through: side, by: 4) {
                        path.addLine(to: CGPoint(x: x, y: side * (y + 0.044 * sin((x / side / 0.52 + phase) * 2 * .pi))))
                    }
                    path.addLine(to: CGPoint(x: side, y: side))
                    path.closeSubpath()
                }
                context.fill(path, with: .color(Color(hex: color)))
            }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: look.sky)))
            if look.isNight {
                var moon = context
                moon.translateBy(x: side * 0.63, y: side * 0.1)
                moon.scaleBy(x: side * 0.0044, y: side * 0.0044)
                moon.fill(PebbleArt.moon, with: .color(Color(hex: 0xFFE49A)))
            } else {
                context.fill(.circle(side * 0.765, side * 0.235, side * 0.112), with: .color(Color(hex: look.isGray ? 0xD0D0D0 : 0xFF955C)))
            }
            wave(0.735, 0.6, look.foam)
            var head = context
            let scale = side * 0.7 / PebbleArt.headSize.width
            head.translateBy(x: side * 0.15, y: side * 0.235)
            head.scaleBy(x: scale, y: scale)
            if look.isGray { head.addFilter(.grayscale(1)) }
            PebblePainter.drawHead(look.face, time: nil, in: head)
            wave(0.835, 0.5, look.sea)
        }
        .frame(width: 1024, height: 1024)
    }
}

/// Only the head, for the launch screen.
struct LaunchPebble: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / PebbleArt.headSize.width, y: size.width / PebbleArt.headSize.width)
            PebblePainter.drawHead(.asleep, time: nil, in: context)
        }
        .frame(width: 132, height: 132 * PebbleArt.headSize.height / PebbleArt.headSize.width)
    }
}

@MainActor
func write(_ view: some View, scale: CGFloat = 1, isOpaque: Bool = false, to path: String) throws {
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    renderer.isOpaque = isOpaque
    guard let image = renderer.cgImage,
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { throw CocoaError(.fileWriteUnknown) }
    try data.write(to: URL(filePath: path))
}

let assets = CommandLine.arguments[1]
try MainActor.assumeIsolated {
    try write(Icon(look: .light), isOpaque: true, to: "\(assets)/AppIcon.appiconset/icon-light.png")
    try write(Icon(look: .dark), isOpaque: true, to: "\(assets)/AppIcon.appiconset/icon-dark.png")
    try write(Icon(look: .tinted), isOpaque: true, to: "\(assets)/AppIcon.appiconset/icon-tinted.png")
    for scale in [2, 3] {
        try write(LaunchPebble(), scale: CGFloat(scale), to: "\(assets)/LaunchPebble.imageset/launch-pebble@\(scale)x.png")
    }
}
