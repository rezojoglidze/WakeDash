import Foundation

/// Which kind of alarm fired.
public enum AlarmKind: String, Codable, Sendable {
    /// The user's scheduled alarm.
    case main
    /// A "you haven't solved it yet" follow-up alarm.
    case reRing
    /// A quick check a few minutes after the user woke up.
    case stayAwake
}

/// Everything an App Intent needs to know about the alarm that fired.
/// It travels as a JSON string because intent parameters only support simple types.
///
/// The coding keys are a persisted format: alarms that are already scheduled carry it across app updates.
public struct WakeContext: Codable, Hashable, Sendable {
    public var alarmID: UUID
    public var kind: AlarmKind
    public var label: String
    public var problemCount: Int
    public var difficulty: Difficulty
    public var sound: AlarmSound
    public var toughLove: Bool
    public var stayAwakeCheck: Bool

    /// Seconds between "you haven't solved it" re-rings.
    public var reRingInterval: TimeInterval { toughLove ? 60 : 120 }
    /// How many times to re-ring before giving up on pestering.
    public var maxReRings: Int { toughLove ? 20 : 10 }
    /// Delay before the optional stay-awake check.
    public static let stayAwakeDelay: TimeInterval = 7 * 60

    public var json: String {
        guard let data = try? JSONEncoder().encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    public init(
        alarmID: UUID,
        kind: AlarmKind,
        label: String,
        problemCount: Int,
        difficulty: Difficulty,
        sound: AlarmSound,
        toughLove: Bool,
        stayAwakeCheck: Bool
    ) {
        self.alarmID = alarmID
        self.kind = kind
        self.label = label
        self.problemCount = problemCount
        self.difficulty = difficulty
        self.sound = sound
        self.toughLove = toughLove
        self.stayAwakeCheck = stayAwakeCheck
    }

    public init(alarm: AlarmItem, kind: AlarmKind = .main) {
        self.init(
            alarmID: alarm.id,
            kind: kind,
            label: alarm.label,
            problemCount: alarm.problemCount,
            difficulty: alarm.effectiveDifficulty,
            sound: alarm.sound,
            toughLove: alarm.toughLove,
            stayAwakeCheck: alarm.stayAwakeCheck
        )
    }

    public init?(json: String) {
        guard let value = try? JSONDecoder().decode(WakeContext.self, from: Data(json.utf8)) else { return nil }
        self = value
    }

    public func with(kind: AlarmKind) -> WakeContext {
        var copy = self
        copy.kind = kind
        return copy
    }

    /// The single easy-ish question asked by the stay-awake check.
    public func stayAwakeVariant() -> WakeContext {
        var copy = self
        copy.kind = .stayAwake
        copy.problemCount = 1
        copy.stayAwakeCheck = false
        return copy
    }

    /// The demands of both contexts, for when a second alarm is dismissed before the first is solved:
    /// otherwise an easy alarm a minute later would cancel a hard one.
    func merged(with other: WakeContext) -> WakeContext {
        var result = other.kind == .main || kind != .main ? other : self
        result.problemCount = max(problemCount, other.problemCount)
        result.difficulty = max(difficulty, other.difficulty)
        result.toughLove = toughLove || other.toughLove
        result.stayAwakeCheck = stayAwakeCheck || other.stayAwakeCheck
        return result
    }
}
