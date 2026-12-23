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
    func add(_ record: WakeRecord) throws
}

/// Small bookkeeping that must survive the process being killed between an alarm and the app opening.
@MainActor
public protocol WakeStateStoring: AnyObject {
    var session: WakeSession? { get set }
    /// Pending stay-awake checks, keyed by the alarm that asked for them.
    var stayAwakeChecks: [UUID: StayAwakeCheck] { get set }
    /// When each enabled one-shot alarm is due to ring.
    var oneShotFireDates: [UUID: Date] { get set }
}

public struct StayAwakeCheck: Codable, Equatable, Sendable {
    public var id: UUID
    public var context: WakeContext

    public init(id: UUID, context: WakeContext) {
        self.id = id
        self.context = context
    }
}
