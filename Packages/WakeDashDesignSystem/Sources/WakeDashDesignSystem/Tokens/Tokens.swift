import SwiftUI

/// Adaptive colors live in the asset catalog. The sky colors don't adapt: the scene is always night to dawn.
public enum Palette {
    public static let accent = Color.accentColor
    public static let onAccent = Color("OnAccent", bundle: .module)
    public static let canvas = Color("Canvas", bundle: .module)
    public static let card = Color("Card", bundle: .module)
    public static let success = Color("Success", bundle: .module)
    public static let danger = Color("Danger", bundle: .module)

    /// The accent for the system's alarm alert. A fixed color, because iOS draws the alert in another
    /// process, where the app's asset catalog isn't available and the accent would turn blue.
    public static let alarmAlert = Color(red: 1, green: 0.478, blue: 0.278)

    /// The brand's fixed colors: ink, first light and the cream of the dash.
    enum Sky {
        static let ink = Color(red: 0.043, green: 0.067, blue: 0.133)
        static let nightZenith = Color(red: 0.031, green: 0.047, blue: 0.094)
        static let nightHorizon = Color(red: 0.106, green: 0.169, blue: 0.318)
        static let dawnZenith = Color(red: 0.078, green: 0.137, blue: 0.298)
        static let dawnMiddle = Color(red: 0.47, green: 0.22, blue: 0.35)
        static let dawnHorizon = Color(red: 1, green: 0.50, blue: 0.26)
        static let sunTop = Color(red: 1, green: 0.835, blue: 0.541)
        static let sunBottom = Color(red: 1, green: 0.353, blue: 0.169)
        static let dash = Color(red: 1, green: 0.953, blue: 0.878)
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

/// SF Pro Expanded for moments and numerals: wide and forward-leaning, like the dash.
/// Regular San Francisco for everything you read or operate.
public enum Typography {
    public static let hero = Font.system(.title, weight: .bold).width(.expanded)
    public static let title = Font.system(.title3, weight: .bold).width(.expanded)
    public static let figure = Font.system(.title2, weight: .semibold).width(.expanded)
    public static let example = Font.system(.body, weight: .semibold).width(.expanded)

    /// The large headline of the first launch. Pass a `@ScaledMetric` size.
    public static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy).width(.expanded)
    }

    /// Clock times and equations. Pass a `@ScaledMetric` size.
    public static func numerals(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold).width(.expanded).monospacedDigit()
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
