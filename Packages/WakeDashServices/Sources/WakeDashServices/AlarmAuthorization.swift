import WakeDashCore

/// Remembers whether alarms are allowed, so the app never has to ask AlarmKit synchronously while it is running.
///
/// `AlarmManager.authorizationState` blocks the caller until the alarm daemon replies. When the answer to the
/// permission prompt has just changed the state, the daemon is itself waiting for this process to take the
/// news, on the queue that the read is blocking. Neither ever continues and the app freezes. So the state is read
/// once at launch, before anything can change it, and after that only arrives through asynchronous calls.
@MainActor
final class AlarmAuthorization {
    private(set) var permission: AlarmPermission
    private let ask: @MainActor () async throws -> AlarmPermission

    /// - Parameters:
    ///   - initial: The state at launch.
    ///   - ask: Requests authorization. Shows a prompt only while nothing has been decided.
    init(initial: AlarmPermission, ask: @escaping @MainActor () async throws -> AlarmPermission) {
        permission = initial
        self.ask = ask
    }

    func request() async throws -> AlarmPermission {
        permission = try await ask()
        return permission
    }

    /// The system reported a change.
    func update(to new: AlarmPermission) { permission = new }

    /// Catches a change made in Settings that wasn't reported. Returns whether there was one.
    func recheck() async throws -> Bool {
        // Asking now would show the prompt out of nowhere.
        guard permission != .notDetermined else { return false }
        let previous = permission
        return try await request() != previous
    }
}
