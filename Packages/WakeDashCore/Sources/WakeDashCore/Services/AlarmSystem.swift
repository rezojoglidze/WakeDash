import Foundation

/// Whether the user allowed alarms.
public enum AlarmPermission: Equatable, Sendable {
    case notDetermined
    case denied
    case authorized
}

public enum AlarmTrigger: Hashable, Sendable {
    /// A wall-clock time on the given calendar weekdays. Empty weekdays means once.
    case time(hour: Int, minute: Int, weekdays: [Int])
    case fixed(Date)
}

/// The system accepts no more alarms from this app.
public struct AlarmLimitReached: Error {
    public init() {}
}

/// An alarm the system currently knows about.
public struct SystemAlarm: Equatable, Sendable {
    public var id: UUID
    public var isAlerting: Bool

    public init(id: UUID, isAlerting: Bool = false) {
        self.id = id
        self.isAlerting = isAlerting
    }
}

/// The system alarm service (AlarmKit in the app).
@MainActor
public protocol AlarmSystem: AnyObject {
    var permission: AlarmPermission { get }
    func requestAuthorization() async throws -> AlarmPermission
    func alarms() throws -> [SystemAlarm]
    func schedule(id: UUID, context: WakeContext, trigger: AlarmTrigger) async throws
    func cancel(id: UUID) throws
    func stop(id: UUID) throws
    /// Emits whenever the system's alarms, the permission or the clock change while the app runs.
    func updates() -> AsyncStream<Void>
}
