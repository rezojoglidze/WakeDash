import SwiftUI

/// Warm neutrals with terracotta and peach. Adaptive colors live in the asset catalog
/// (`Scripts/generate_assets.py`).
public enum Palette {
    public static let accent = Color.accentColor
    public static let onAccent = Color("OnAccent", bundle: .module)
    public static let canvas = Color("Canvas", bundle: .module)
    public static let card = Color("Card", bundle: .module)
    /// Fills on top of a card: chips, tiles, unselected choices.
    public static let raised = Color("Raised", bundle: .module)
    public static let text = Color("TextPrimary", bundle: .module)
    public static let textSecondary = Color("TextSecondary", bundle: .module)
    public static let success = Color("Success", bundle: .module)
    public static let danger = Color("Danger", bundle: .module)

    /// The accent for the system's alarm alert. A fixed color, because iOS draws the alert in another
    /// process, where the app's asset catalog isn't available and the accent would turn blue.
    public static let alarmAlert = Color(red: 0.94, green: 0.64, blue: 0.42)

    /// The sky of `SkyScene`: each color before (`from`) and at (`to`) sunrise.
    struct Sky {
        var zenith: (from: Color, to: Color)
        var middle: (from: Color, to: Color)
        var horizon: (from: Color, to: Color)
        var ground: Color
        var sunTop: Color
        var sunBottom: Color
        var dash: Color

        static let dusk = Sky(
            zenith: (hex(0x1C1519), hex(0x3D2A36)),
            middle: (hex(0x33252A), hex(0x7E4B52)),
            horizon: (hex(0x553A34), hex(0xE79C69)),
            ground: hex(0x1A1412),
            sunTop: hex(0xFFDDA6),
            sunBottom: hex(0xEE9558),
            dash: hex(0xFBE9D3)
        )
        static let morning = Sky(
            zenith: (hex(0xFBEEDC), hex(0xFBE3C6)),
            middle: (hex(0xFAE6CF), hex(0xF9D7B4)),
            horizon: (hex(0xF8DABB), hex(0xF5BE8E)),
            ground: hex(0xFBF4EA),
            sunTop: hex(0xFFE2AE),
            sunBottom: hex(0xEE9458),
            dash: hex(0xB9592F)
        )

        private static func hex(_ value: UInt32) -> Color {
            Color(
                red: Double((value >> 16) & 0xFF) / 255,
                green: Double((value >> 8) & 0xFF) / 255,
                blue: Double(value & 0xFF) / 255
            )
        }
    }
}

public enum Spacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let s: CGFloat = 12
    public static let m: CGFloat = 16
    public static let l: CGFloat = 24
    public static let xl: CGFloat = 32
}

public enum Radius {
    public static let control: CGFloat = 18
    public static let card: CGFloat = 26
}

/// San Francisco at its natural width throughout. Size sets the hierarchy, not weight: large text stays light.
public enum Typography {
    public static let hero = Font.system(.title, weight: .semibold)
    public static let title = Font.system(.title3, weight: .semibold)
    public static let figure = Font.system(.title2, weight: .medium)
    public static let example = Font.system(.body, weight: .medium)

    /// The large headline of the first launch. Pass a `@ScaledMetric` size.
    public static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold)
    }

    /// Clock times and equations. Pass a `@ScaledMetric` size.
    public static func numerals(_ size: CGFloat) -> Font {
        .system(size: size, weight: .regular).monospacedDigit()
    }
}

public enum Motion {
    public static let sunrise = Animation.smooth(duration: 1.4)
    public static let step = Animation.smooth(duration: 0.45)
    public static let press = Animation.snappy(duration: 0.14)

    /// Movement becomes a short fade-like change when the user asked for less of it.
    public static func respecting(_ reduceMotion: Bool, _ animation: Animation) -> Animation {
        reduceMotion ? .easeOut(duration: 0.2) : animation
    }
}
