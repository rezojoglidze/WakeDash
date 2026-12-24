import Foundation

/// What has to be done to switch an alarm off.
public enum Mission: String, Codable, CaseIterable, Identifiable, Sendable {
    case math
    case memory
    case barcode

    public var id: String { rawValue }

    public var title: LocalizedStringResource {
        switch self {
        case .math: "Math"
        case .memory: "Memory"
        case .barcode: "Barcode"
        }
    }

    public var systemImage: String {
        switch self {
        case .math: "plus.forwardslash.minus"
        case .memory: "square.grid.3x3.middle.filled"
        case .barcode: "barcode.viewfinder"
        }
    }
}

/// A code the user registered, for example the one on their toothpaste.
public struct Barcode: Codable, Hashable, Sendable {
    public var payload: String
    /// The user's name for the item, shown when it has to be found again.
    public var name: String

    public init(payload: String, name: String = "") {
        self.payload = payload
        self.name = name
    }
}

public enum ChallengeLimits {
    public static let problems = 1...10
    /// Minutes between solving the mission and the wake-up check.
    public static let wakeCheckChoices = [3, 5, 7, 10, 15]
    public static let defaultWakeCheck = 7

    public static func clamp(_ count: Int) -> Int {
        min(max(count, problems.lowerBound), problems.upperBound)
    }
}
