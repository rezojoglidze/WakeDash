import Foundation

/// Which kind of alarm fired.
public enum AlarmKind: String, Codable, Sendable {
    /// The user's scheduled alarm.
    case main
    /// Scheduled in advance, minutes after the main one, in case iOS silenced that without telling us.
    case backup
    /// A "you haven't solved it yet" follow-up alarm.
    case reRing
    /// The alarm that follows an unanswered wake-up check.
    case stayAwake
}

/// Everything an App Intent needs to know about the alarm that fired.
/// It travels as a JSON string because intent parameters only support simple types.
///
/// The coding keys are a persisted format: alarms that are already scheduled carry it across app updates.
/// New keys must have a default for contexts written before they existed.
public struct WakeContext: Codable, Hashable, Sendable {
    public var alarmID: UUID
    public var kind: AlarmKind
    public var label: String
    public var mission: Mission
    /// The code to find. `nil` in a barcode mission that accepts any code.
    public var barcode: Barcode?
    public var acceptsAnyCode: Bool
    public var problemCount: Int
    public var difficulty: Difficulty
    public var sound: AlarmSound
    public var toughLove: Bool
    public var wakeCheckMinutes: Int?

    /// Seconds between "you haven't solved it" re-rings.
    public var reRingInterval: TimeInterval { toughLove ? 60 : 120 }
    /// How many times to re-ring before giving up on pestering.
    public var maxReRings: Int { toughLove ? 20 : 10 }

    public var json: String {
        let encoder = JSONEncoder()
        // Stable output, because it is also compared to notice changes.
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    public init(
        alarmID: UUID,
        kind: AlarmKind,
        label: String = "",
        mission: Mission = .math,
        barcode: Barcode? = nil,
        acceptsAnyCode: Bool = false,
        problemCount: Int,
        difficulty: Difficulty,
        sound: AlarmSound = .sunrise,
        toughLove: Bool = false,
        wakeCheckMinutes: Int? = nil
    ) {
        self.alarmID = alarmID
        self.kind = kind
        self.label = label
        // A barcode mission without a code could never be finished.
        self.mission = mission == .barcode && barcode == nil && !acceptsAnyCode ? .math : mission
        self.barcode = mission == .barcode && !acceptsAnyCode ? barcode : nil
        self.acceptsAnyCode = mission == .barcode && acceptsAnyCode
        self.problemCount = self.mission == .barcode ? 1 : problemCount
        self.difficulty = difficulty
        self.sound = sound
        self.toughLove = toughLove
        self.wakeCheckMinutes = wakeCheckMinutes
    }

    public init(alarm: AlarmItem, kind: AlarmKind = .main) {
        self.init(
            alarmID: alarm.id,
            kind: kind,
            label: alarm.label,
            mission: alarm.mission,
            barcode: alarm.barcode,
            acceptsAnyCode: alarm.acceptsAnyCode,
            problemCount: alarm.problemCount,
            difficulty: alarm.effectiveDifficulty,
            sound: alarm.sound,
            toughLove: alarm.toughLove,
            wakeCheckMinutes: alarm.wakeCheckMinutes
        )
    }

    private enum CodingKeys: String, CodingKey {
        case alarmID, kind, label, mission, barcode, problemCount, difficulty, sound, toughLove, wakeCheckMinutes
        case acceptsAnyCode
        /// Written by 1.0 build 1, when the check always came after seven minutes.
        case stayAwakeCheck
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let legacyCheck = try values.decodeIfPresent(Bool.self, forKey: .stayAwakeCheck) ?? false
        self.init(
            alarmID: try values.decode(UUID.self, forKey: .alarmID),
            kind: try values.decode(AlarmKind.self, forKey: .kind),
            label: try values.decode(String.self, forKey: .label),
            mission: try values.decodeIfPresent(Mission.self, forKey: .mission) ?? .math,
            barcode: try values.decodeIfPresent(Barcode.self, forKey: .barcode),
            acceptsAnyCode: try values.decodeIfPresent(Bool.self, forKey: .acceptsAnyCode) ?? false,
            problemCount: try values.decode(Int.self, forKey: .problemCount),
            difficulty: try values.decode(Difficulty.self, forKey: .difficulty),
            sound: try values.decode(AlarmSound.self, forKey: .sound),
            toughLove: try values.decode(Bool.self, forKey: .toughLove),
            wakeCheckMinutes: try values.decodeIfPresent(Int.self, forKey: .wakeCheckMinutes)
                ?? (legacyCheck ? ChallengeLimits.defaultWakeCheck : nil)
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(alarmID, forKey: .alarmID)
        try values.encode(kind, forKey: .kind)
        try values.encode(label, forKey: .label)
        try values.encode(mission, forKey: .mission)
        try values.encodeIfPresent(barcode, forKey: .barcode)
        // Left out when off: the JSON is part of the fingerprint, and a new key would reschedule every alarm.
        if acceptsAnyCode { try values.encode(true, forKey: .acceptsAnyCode) }
        try values.encode(problemCount, forKey: .problemCount)
        try values.encode(difficulty, forKey: .difficulty)
        try values.encode(sound, forKey: .sound)
        try values.encode(toughLove, forKey: .toughLove)
        try values.encodeIfPresent(wakeCheckMinutes, forKey: .wakeCheckMinutes)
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

    /// The single question of the alarm that follows an unanswered wake-up check. Always math: it can be
    /// answered wherever the user is, without walking to a barcode again.
    public func followUp() -> WakeContext {
        WakeContext(
            alarmID: alarmID,
            kind: .stayAwake,
            label: label,
            problemCount: 1,
            difficulty: mission == .math ? difficulty : .easy,
            sound: sound,
            toughLove: toughLove
        )
    }

    /// The demands of both contexts, for when a second alarm is dismissed before the first is solved:
    /// otherwise an easy alarm a minute later would cancel a hard one.
    func merged(with other: WakeContext) -> WakeContext {
        // A real alarm always outranks a wake-up check.
        if kind == .stayAwake, other.kind != .stayAwake { return other }
        if other.kind == .stayAwake, kind != .stayAwake { return self }
        var result = self
        result.alarmID = other.alarmID
        result.label = other.label
        result.sound = other.sound
        if mission == other.mission {
            result.problemCount = max(problemCount, other.problemCount)
            result.difficulty = max(difficulty, other.difficulty)
            result.barcode = other.barcode ?? barcode
            // Having to find one code is more than scanning any.
            result.acceptsAnyCode = mission == .barcode && result.barcode == nil
        }
        result.toughLove = toughLove || other.toughLove
        result.wakeCheckMinutes = other.wakeCheckMinutes ?? wakeCheckMinutes
        return result
    }
}
