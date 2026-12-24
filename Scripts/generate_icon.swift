#!/usr/bin/env swift
// Draws the WakeDash mark (a sun rising behind a dash) as the app icon variants and the launch image.
// Usage: xcrun --sdk macosx swift Scripts/generate_icon.swift [output-dir]
//
// The geometry is the same as `BrandMark` in WakeDashDesignSystem. Change them together.
import AppKit

struct Style {
    var background: (top: UInt32, bottom: UInt32)?
    var sun: (top: UInt32, bottom: UInt32)
    var dash: UInt32
}

func color(_ value: UInt32) -> CGColor {
    CGColor(
        srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
        green: CGFloat((value >> 8) & 0xFF) / 255,
        blue: CGFloat(value & 0xFF) / 255,
        alpha: 1
    )
}

/// `inset` is the empty margin around the mark, as a fraction of the size.
func render(_ style: Style, size: Int, inset: CGFloat, to url: URL) throws {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let alpha: CGImageAlphaInfo = style.background == nil ? .premultipliedLast : .noneSkipLast
    let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: alpha.rawValue
    )!
    let side = CGFloat(size)
    // Same orientation as SwiftUI: origin at the top left.
    context.translateBy(x: 0, y: side)
    context.scaleBy(x: 1, y: -1)

    func fill(_ colors: (top: UInt32, bottom: UInt32), from top: CGFloat, to bottom: CGFloat) {
        let gradient = CGGradient(
            colorsSpace: space, colors: [color(colors.top), color(colors.bottom)] as CFArray, locations: [0, 1]
        )!
        context.drawLinearGradient(
            gradient, start: CGPoint(x: 0, y: top), end: CGPoint(x: 0, y: bottom),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    if let background = style.background { fill(background, from: 0, to: side) }

    let unit = side * (1 - 2 * inset)
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: side * inset + x * unit, y: side * inset + y * unit) }

    // Sun: a half disc resting just above the dash.
    context.saveGState()
    context.addArc(center: point(0.63, 0.5), radius: 0.31 * unit, startAngle: .pi, endAngle: 0, clockwise: false)
    context.closePath()
    context.clip()
    fill(style.sun, from: point(0, 0.19).y, to: point(0, 0.5).y)
    context.restoreGState()

    // The dash, and a shorter one trailing it.
    context.setFillColor(color(style.dash))
    for (y, length) in [(0.56, 1.0), (0.715, 0.42)] as [(CGFloat, CGFloat)] {
        let rect = CGRect(origin: point(0, y), size: CGSize(width: length * unit, height: 0.10 * unit))
        context.addPath(CGPath(roundedRect: rect, cornerWidth: rect.height / 2, cornerHeight: rect.height / 2, transform: nil))
        context.fillPath()
    }

    let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try rep.representation(using: .png, properties: [:])!.write(to: url)
    print("wrote \(url.lastPathComponent)")
}

let assets = CommandLine.arguments.count > 1
    ? URL(fileURLWithPath: CommandLine.arguments[1])
    : URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../WakeDashApp/Resources/Assets.xcassets").standardized

let dawn = Style(background: (0xF8CB9C, 0xE8976A), sun: (0xFFFDF8, 0xFFEFD2), dash: 0x5B3324)
let dusk = Style(background: (0x33262A, 0x1A1412), sun: (0xFFDDA6, 0xEE9558), dash: 0xFBE9D3)
let tinted = Style(background: (0x000000, 0x000000), sun: (0xFFFFFF, 0xA8A8A8), dash: 0xFFFFFF)
let lightLaunch = Style(background: nil, sun: (0xF9C78B, 0xE9925A), dash: 0x5B3324)
let darkLaunch = Style(background: nil, sun: dusk.sun, dash: dusk.dash)

let icon = assets.appendingPathComponent("AppIcon.appiconset")
try render(dawn, size: 1024, inset: 0.17, to: icon.appendingPathComponent("icon-light.png"))
try render(dusk, size: 1024, inset: 0.17, to: icon.appendingPathComponent("icon-dark.png"))
try render(tinted, size: 1024, inset: 0.17, to: icon.appendingPathComponent("icon-tinted.png"))
for scale in [2, 3] {
    let folder = assets.appendingPathComponent("LaunchMark.imageset")
    try render(lightLaunch, size: 112 * scale, inset: 0, to: folder.appendingPathComponent("launch-mark@\(scale)x.png"))
    try render(darkLaunch, size: 112 * scale, inset: 0, to: folder.appendingPathComponent("launch-mark-dark@\(scale)x.png"))
}
