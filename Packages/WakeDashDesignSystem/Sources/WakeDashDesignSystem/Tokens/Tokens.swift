import CoreText
import SwiftUI

/// Interface colors. They adapt to dark mode and live in the asset catalog (`Scripts/generate_assets.py`).
/// The colors of the sea are in `SeaLight`, because they follow the time of day instead.
public enum Palette {
    /// Actions: ink by day, amber by night.
    public static let accent = Color.accentColor
    public static let onAccent = Color("OnAccent", bundle: .module)
    /// The background of sheets and plain screens.
    public static let canvas = Color("Canvas", bundle: .module)
    /// Fills on the canvas: chips, unselected choices, quiet buttons.
    public static let raised = Color("Raised", bundle: .module)
    public static let rule = Color("Rule", bundle: .module)
    public static let text = Color("TextPrimary", bundle: .module)
    public static let textSecondary = Color("TextSecondary", bundle: .module)
    /// What is switched on, and what went well.
    public static let success = Color("Success", bundle: .module)
    public static let danger = Color("Danger", bundle: .module)

    /// Buttons that float in the sea. The same by day and by night, because the sea stays dark enough for both.
    public static let inTheSea = Color(hex: 0x0A2C39)
    public static let onSea = Color(hex: 0xF7F6EE)
    public static let onSeaSecondary = Color(hex: 0xDDEFEC)
    /// The main action on a dark scene.
    public static let amber = Color(hex: 0xFFB35C)
    public static let onAmber = Color(hex: 0x0F2A35)
    public static let coral = Color(hex: 0xFF9A78)

    /// The accent for the system's alarm alert. A fixed color, because iOS draws the alert in another
    /// process, where the app's asset catalog isn't available and the accent would turn blue.
    public static let alarmAlert = Color(red: 1, green: 0.70, blue: 0.36)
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
    public static let control: CGFloat = 20
    public static let card: CGFloat = 24
    public static let sheet: CGFloat = 36
}

/// Rethink Sans at its natural width. Size sets the hierarchy, not weight: large times stay medium.
public enum Typography {
    public enum Weight: String, CaseIterable, Sendable {
        case regular = "RethinkSans-Regular"
        case medium = "RethinkSans-Regular_Medium"
        case semibold = "RethinkSans-Regular_SemiBold"
    }

    public static let hero = text(34, .semibold, relativeTo: .largeTitle)
    public static let title = text(24, .semibold, relativeTo: .title2)
    public static let headline = text(18, .semibold, relativeTo: .headline)
    public static let body = text(18, .regular, relativeTo: .body)
    public static let callout = text(17, .medium, relativeTo: .callout)
    public static let detail = text(16, .regular, relativeTo: .subheadline)
    public static let footnote = text(15, .regular, relativeTo: .footnote)

    public static func text(_ size: CGFloat, _ weight: Weight, relativeTo style: Font.TextStyle) -> Font {
        BrandFont.register()
        return .custom(weight.rawValue, size: size, relativeTo: style)
    }

    /// A size that doesn't follow Dynamic Type. Pass a `@ScaledMetric` value, or use it for drawings.
    public static func fixed(_ size: CGFloat, _ weight: Weight = .medium) -> Font {
        BrandFont.register()
        return .custom(weight.rawValue, fixedSize: size)
    }

    /// Clock times and equations: digits keep their place while they change. Pass a `@ScaledMetric` size.
    public static func numerals(_ size: CGFloat, _ weight: Weight = .medium) -> Font {
        fixed(size, weight).monospacedDigit()
    }
}

/// Makes the bundled typeface available. Fonts in a package aren't found through Info.plist.
enum BrandFont {
    private static let isRegistered: Bool = {
        guard let url = Bundle.module.url(forResource: "RethinkSans", withExtension: "ttf") else { return false }
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()

    @discardableResult
    static func register() -> Bool { isRegistered }
}

public enum Motion {
    /// The sea moving to another level, and the light changing with it.
    public static let tide = Animation.smooth(duration: 1.3)
    /// Night turning into day.
    public static let dawn = Animation.smooth(duration: 2.2)
    /// Something light coming up.
    public static let rise = Animation.spring(duration: 1.0, bounce: 0.38)
    /// Pebble being pulled back.
    public static let pull = Animation.spring(duration: 0.8, bounce: 0.32)
    public static let step = Animation.smooth(duration: 0.45)
    public static let press = Animation.spring(duration: 0.25, bounce: 0.4)

    /// Movement becomes a short fade-like change when the user asked for less of it.
    public static func respecting(_ reduceMotion: Bool, _ animation: Animation) -> Animation {
        reduceMotion ? .easeOut(duration: 0.2) : animation
    }
}
