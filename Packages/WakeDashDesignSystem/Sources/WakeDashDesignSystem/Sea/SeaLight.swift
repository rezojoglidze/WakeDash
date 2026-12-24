import SwiftUI

/// Where Pebble floats. Only the colors change.
///
/// Raw values are stored in the preferences.
public enum SeaPlace: String, CaseIterable, Identifiable, Sendable {
    case bay
    case arctic
    case bath

    public var id: String { rawValue }

    public var title: LocalizedStringResource {
        switch self {
        case .bay: "Bay"
        case .arctic: "Arctic"
        case .bath: "Bath"
        }
    }
}

/// The time of day in the scene, from 0 (night) to 4 (day).
///
/// Colors change through every hour in between, so night never turns straight into day: it goes through
/// the first blue and the sunrise, as it does outside.
public enum SeaLight {
    public static let night = 0.0
    /// Missions: still dark, but no longer night.
    public static let beforeDawn = 1.0
    public static let ringing = 2.0
    public static let dawn = 3.0
    public static let day = 4.0

    /// Dark text belongs on a bright sky. Halfway to dawn both would still be readable.
    public static func isBright(_ light: Double) -> Bool { light >= 2.6 }

    /// Text and lines on the sky.
    public static func ink(_ light: Double) -> Color { isBright(light) ? Color(hex: 0x0F3440) : Color(hex: 0xF2EFE2) }

    /// The light outside at a time of day, roughly: the scene is a mood, not a forecast.
    public static func at(minutes: Double) -> Double {
        let hours: [(hour: Double, light: Double)] = [
            (0, night), (5, night), (6, beforeDawn), (6.8, ringing), (7.4, dawn), (8.2, day),
            (18, day), (19.2, dawn), (20, ringing), (21, beforeDawn), (22, night), (24, night),
        ]
        let hour = minutes / 60
        guard let next = hours.firstIndex(where: { $0.hour > hour }), next > 0 else { return night }
        let (from, to) = (hours[next - 1], hours[next])
        return from.light + (to.light - from.light) * (hour - from.hour) / (to.hour - from.hour)
    }
}

/// The colors of the scene at one moment.
struct SeaColors {
    var sky: Color
    var foam: Color
    var sea: Color
    var deep: Color
    var sand: Color
    var kelp: Color

    init(light: Double, place: SeaPlace) {
        func color(_ stops: [UInt32]) -> Color {
            let position = min(max(light, 0), Double(stops.count - 1))
            let index = min(Int(position), stops.count - 2)
            return Color(hex: stops[index]).mix(with: Color(hex: stops[index + 1]), by: position - Double(index))
        }
        let day = place.day
        sky = color([0x0C2030, 0x173A4E, 0x2C4F66, 0xF2A283, day.sky])
        foam = color([0x8FC3C0, 0x8FC3C0, 0x8FC3C0, 0xD8F1EA, 0xD8F1EA])
        sea = color([place.nightSea, place.nightSea, place.nightSea, day.sea, day.sea])
        deep = color([place.nightDeep, place.nightDeep, place.nightDeep, day.deep, day.deep])
        sand = color([0x6E6550, 0x6E6550, 0x6E6550, day.sand, day.sand])
        kelp = color([0x3F7F4C, 0x3F7F4C, 0x3F7F4C, 0x5FAE5B, 0x5FAE5B])
    }
}

extension SeaColors {
    static func snow(light: Double) -> Color { Color(hex: SeaLight.isBright(light) ? 0xC6DDE8 : 0x4B7288) }
}

extension SeaPlace {
    /// White text sits on the sea and the deep, so both have to stay dark enough in every place.
    var day: (sky: UInt32, sea: UInt32, deep: UInt32, sand: UInt32) {
        switch self {
        case .bay: (0xFFE49A, 0x177C7E, 0x11636A, 0xF6D9A6)
        case .arctic: (0xDCEAF2, 0x3B6C90, 0x2C5674, 0xE7EEF2)
        case .bath: (0xFFD6DC, 0x2B7A92, 0x216379, 0xF7E9EC)
        }
    }
    var nightSea: UInt32 {
        switch self {
        case .bay: 0x165461
        case .arctic: 0x27506C
        case .bath: 0x23566B
        }
    }
    var nightDeep: UInt32 {
        switch self {
        case .bay: 0x10424F
        case .arctic: 0x1D3F57
        case .bath: 0x1A4456
        }
    }

    /// The place in a few flat colors, for small pictures of it.
    public func swatch(isDark: Bool) -> SeaSwatch {
        isDark
            ? SeaSwatch(sky: Color(hex: 0x173A4E), sea: Color(hex: nightSea), deep: Color(hex: nightDeep))
            : SeaSwatch(sky: Color(hex: day.sky), sea: Color(hex: day.sea), deep: Color(hex: day.deep))
    }
}

public struct SeaSwatch {
    public let sky: Color
    public let sea: Color
    public let deep: Color
}

extension EnvironmentValues {
    /// Chosen in Settings, and the same on every screen.
    @Entry public var seaPlace = SeaPlace.bay
    /// Stands still while something covers it that isn't part of the same window.
    @Entry public var seaRests = false
}
