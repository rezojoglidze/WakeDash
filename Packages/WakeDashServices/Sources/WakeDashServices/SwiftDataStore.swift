import Foundation
import SwiftData
import WakeDashCore

// The class and property names below are the on-disk schema. Renaming one loses user data. New properties need a
// default or have to be optional: that is what lets SwiftData open databases written before they existed.

@Model
final class WakeAlarm {
    var id: UUID = UUID()
    var hour: Int = 7
    var minute: Int = 0
    var label: String = ""
    var weekdays: [Int] = []
    var isEnabled: Bool = true
    var problemCount: Int = 3
    var difficultyRaw: String = "medium"
    var soundRaw: String = "sunrise"
    /// Whether there is a wake-up check. `wakeCheckMinutes` was added later.
    var stayAwakeCheck: Bool = true
    var wakeCheckMinutes: Int = 7
    var toughLove: Bool = false
    var createdAt: Date = Date()
    var missionRaw: String = "math"
    var barcodePayload: String?
    var barcodeName: String?
    var acceptsAnyCode: Bool = false
    var pausedUntil: Date?

    init(id: UUID) { self.id = id }

    func update(from item: AlarmItem) {
        hour = item.hour
        minute = item.minute
        label = item.label
        weekdays = item.weekdays
        isEnabled = item.isEnabled
        problemCount = item.problemCount
        difficultyRaw = item.difficulty.rawValue
        soundRaw = item.sound.rawValue
        stayAwakeCheck = item.wakeCheckMinutes != nil
        wakeCheckMinutes = item.wakeCheckMinutes ?? wakeCheckMinutes
        toughLove = item.toughLove
        missionRaw = item.mission.rawValue
        barcodePayload = item.barcode?.payload
        barcodeName = item.barcode?.name
        acceptsAnyCode = item.acceptsAnyCode
        pausedUntil = item.pausedUntil
    }

    var item: AlarmItem {
        AlarmItem(
            id: id,
            hour: hour,
            minute: minute,
            label: label,
            weekdays: weekdays,
            isEnabled: isEnabled,
            mission: Mission(rawValue: missionRaw) ?? .math,
            barcode: barcodePayload.map { Barcode(payload: $0, name: barcodeName ?? "") },
            acceptsAnyCode: acceptsAnyCode,
            problemCount: problemCount,
            difficulty: Difficulty(rawValue: difficultyRaw) ?? .medium,
            sound: AlarmSound(rawValue: soundRaw) ?? .sunrise,
            wakeCheckMinutes: stayAwakeCheck ? wakeCheckMinutes : nil,
            toughLove: toughLove,
            pausedUntil: pausedUntil
        )
    }
}

@Model
final class WakeEvent {
    var id: UUID = UUID()
    var date: Date = Date()
    var solveSeconds: Double = 0
    var problemCount: Int = 0
    var wrongAnswers: Int = 0
    var difficultyRaw: String = "medium"
    var rangAt: Date?
    var missionRaw: String = "math"
    var reRings: Int = 0
    var outcomeRaw: String = "solved"
    var wakeCheckRaw: String?

    init(id: UUID) { self.id = id }

    func update(from record: WakeRecord) {
        date = record.date
        rangAt = record.rangAt
        solveSeconds = record.solveSeconds
        missionRaw = record.mission.rawValue
        problemCount = record.problemCount
        wrongAnswers = record.wrongAnswers
        difficultyRaw = record.difficulty.rawValue
        reRings = record.reRings
        outcomeRaw = record.outcome.rawValue
        wakeCheckRaw = record.wakeCheck?.rawValue
    }

    var record: WakeRecord {
        WakeRecord(
            id: id,
            date: date,
            rangAt: rangAt,
            solveSeconds: solveSeconds,
            mission: Mission(rawValue: missionRaw) ?? .math,
            problemCount: problemCount,
            wrongAnswers: wrongAnswers,
            difficulty: Difficulty(rawValue: difficultyRaw) ?? .medium,
            reRings: reRings,
            outcome: WakeOutcome(rawValue: outcomeRaw) ?? .solved,
            wakeCheck: wakeCheckRaw.flatMap(WakeCheckResult.init)
        )
    }
}

/// Alarms and wake-up history on disk. Saves explicitly after every change, because autosave can lose
/// the last one if the app is killed right after scheduling.
@MainActor
public final class SwiftDataStore: AlarmRepository, WakeHistoryRepository {
    private let context: ModelContext

    public convenience init(inMemory: Bool = false) throws {
        try self.init(configuration: ModelConfiguration(isStoredInMemoryOnly: inMemory))
    }

    init(configuration: ModelConfiguration) throws {
        context = ModelContext(try ModelContainer(for: WakeAlarm.self, WakeEvent.self, configurations: configuration))
        context.autosaveEnabled = false
    }

    public func alarms() throws -> [AlarmItem] {
        try context.fetch(FetchDescriptor<WakeAlarm>(
            sortBy: [SortDescriptor(\.hour), SortDescriptor(\.minute), SortDescriptor(\.createdAt)]
        )).map(\.item)
    }

    public func save(_ alarm: AlarmItem) throws {
        let model: WakeAlarm
        if let existing = try fetch(alarm.id) {
            model = existing
        } else {
            model = WakeAlarm(id: alarm.id)
            context.insert(model)
        }
        model.update(from: alarm)
        try commit()
    }

    public func delete(id: UUID) throws {
        guard let model = try fetch(id) else { return }
        context.delete(model)
        try commit()
    }

    public func records() throws -> [WakeRecord] {
        try context.fetch(FetchDescriptor<WakeEvent>(sortBy: [SortDescriptor(\.date, order: .reverse)])).map(\.record)
    }

    public func save(_ record: WakeRecord) throws {
        let id = record.id
        let model: WakeEvent
        if let existing = try context.fetch(FetchDescriptor<WakeEvent>(predicate: #Predicate { $0.id == id })).first {
            model = existing
        } else {
            model = WakeEvent(id: id)
            context.insert(model)
        }
        model.update(from: record)
        try commit()
    }

    private func fetch(_ id: UUID) throws -> WakeAlarm? {
        try context.fetch(FetchDescriptor<WakeAlarm>(predicate: #Predicate { $0.id == id })).first
    }

    private func commit() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
