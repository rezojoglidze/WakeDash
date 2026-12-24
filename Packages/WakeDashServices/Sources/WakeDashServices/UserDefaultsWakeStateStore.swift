import Foundation
import OSLog
import WakeDashCore

@MainActor
public final class UserDefaultsWakeStateStore: WakeStateStoring {
    private enum Key {
        static let session = "wakedash.activeSession"
        static let checks = "wakedash.wakeChecks"
        static let ledger = "wakedash.ledger"
        static let timeZone = "wakedash.timeZone"
    }

    private let defaults: UserDefaults
    private let logger = Logger.wakedash("Storage")

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var session: WakeSession? {
        get { load(Key.session) }
        set { save(newValue, Key.session) }
    }

    public var wakeChecks: [UUID: WakeCheck] {
        get { load(Key.checks) ?? [:] }
        set { save(newValue, Key.checks) }
    }

    public var ledger: [UUID: AlarmLedger] {
        get { load(Key.ledger) ?? [:] }
        set { save(newValue, Key.ledger) }
    }

    public var timeZoneID: String? {
        get { defaults.string(forKey: Key.timeZone) }
        set { defaults.set(newValue, forKey: Key.timeZone) }
    }

    private func load<Value: Decodable>(_ key: String) -> Value? {
        guard let data = defaults.data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(Value.self, from: data)
        } catch {
            logger.error("Could not read \(key): \(error.localizedDescription)")
            return nil
        }
    }

    private func save<Value: Encodable>(_ value: Value?, _ key: String) {
        guard let value else { return defaults.removeObject(forKey: key) }
        do {
            defaults.set(try JSONEncoder().encode(value), forKey: key)
        } catch {
            logger.error("Could not write \(key): \(error.localizedDescription)")
        }
    }
}
