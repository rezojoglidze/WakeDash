import Foundation

@MainActor
public protocol AlarmRepository: AnyObject {
    func alarms() throws -> [AlarmItem]
    /// Inserts the alarm, or updates the one with the same ID.
    func save(_ alarm: AlarmItem) throws
    func delete(id: UUID) throws
}

@MainActor
public protocol WakeHistoryRepository: AnyObject {
    /// Newest first.
    func records() throws -> [WakeRecord]
    /// Inserts the record, or updates the one with the same ID.
    func save(_ record: WakeRecord) throws
}

/// Small bookkeeping that must survive the process being killed between an alarm and the app opening.
@MainActor
public protocol WakeStateStoring: AnyObject {
    var session: WakeSession? { get set }
    /// Pending wake-up checks, keyed by the alarm that asked for them.
    var wakeChecks: [UUID: WakeCheck] { get set }
    var ledger: [UUID: AlarmLedger] { get set }
    /// The time zone alarms were last planned in.
    var timeZoneID: String? { get set }
}

/// What was handed to the system for one alarm.
public struct AlarmLedger: Codable, Equatable, Sendable {
    /// Describes the scheduled alarm. If it differs from the stored alarm, the system has an old version.
    public var fingerprint: String?
    /// When a one-shot alarm is due.
    public var dueDate: Date?
    /// When the alarm was last answered or changed by the user.
    public var answeredAt: Date?
    /// When its mission was last finished.
    public var finishedAt: Date?
    public var backupIDs: [UUID]
    public var backupFingerprint: String?
    /// Single rings that stand in for a weekday while the alarm is paused. `nil` in ledgers saved before it existed.
    public var standInIDs: [UUID]?

    public init(
        fingerprint: String? = nil,
        dueDate: Date? = nil,
        answeredAt: Date? = nil,
        finishedAt: Date? = nil,
        backupIDs: [UUID] = [],
        backupFingerprint: String? = nil,
        standInIDs: [UUID]? = nil
    ) {
        self.fingerprint = fingerprint
        self.dueDate = dueDate
        self.answeredAt = answeredAt
        self.finishedAt = finishedAt
        self.backupIDs = backupIDs
        self.backupFingerprint = backupFingerprint
        self.standInIDs = standInIDs
    }
}

/// "Are you still up?", some minutes after the mission.
public struct WakeCheck: Codable, Equatable, Sendable {
    /// The alarm that rings if nobody confirms, and its backup.
    public var alarmIDs: [UUID]
    public var context: WakeContext
    /// From when the user can confirm.
    public var asksAt: Date
    public var ringsAt: Date
    /// The wake-up it belongs to.
    public var recordID: UUID

    public init(alarmIDs: [UUID], context: WakeContext, asksAt: Date, ringsAt: Date, recordID: UUID) {
        self.alarmIDs = alarmIDs
        self.context = context
        self.asksAt = asksAt
        self.ringsAt = ringsAt
        self.recordID = recordID
    }

    /// Time to answer the notification before the alarm rings.
    public static let grace: TimeInterval = 2 * 60
}
