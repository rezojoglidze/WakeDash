import Foundation
import SwiftData
import WakeDashCore

// The class and property names below are the on-disk schema. Once released, renaming one loses user data.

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
    var stayAwakeCheck: Bool = true
    var toughLove: Bool = false
    var createdAt: Date = Date()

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
        stayAwakeCheck = item.stayAwakeCheck
        toughLove = item.toughLove
    }

    var item: AlarmItem {
        AlarmItem(
            id: id,
            hour: hour,
            minute: minute,
            label: label,
            weekdays: weekdays,
            isEnabled: isEnabled,
            problemCount: problemCount,
            difficulty: Difficulty(rawValue: difficultyRaw) ?? .medium,
            sound: AlarmSound(rawValue: soundRaw) ?? .sunrise,
            stayAwakeCheck: stayAwakeCheck,
            toughLove: toughLove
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

    init(_ record: WakeRecord) {
        id = record.id
        date = record.date
        solveSeconds = record.solveSeconds
        problemCount = record.problemCount
        wrongAnswers = record.wrongAnswers
        difficultyRaw = record.difficulty.rawValue
    }

    var record: WakeRecord {
        WakeRecord(
            id: id,
            date: date,
            solveSeconds: solveSeconds,
            problemCount: problemCount,
            wrongAnswers: wrongAnswers,
            difficulty: Difficulty(rawValue: difficultyRaw) ?? .medium
        )
    }
}

/// Alarms and wake-up history on disk. Saves explicitly after every change, because autosave can lose
/// the last one if the app is killed right after scheduling.
@MainActor
public final class SwiftDataStore: AlarmRepository, WakeHistoryRepository {
    private let context: ModelContext

    public init(inMemory: Bool = false) throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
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

    public func add(_ record: WakeRecord) throws {
        context.insert(WakeEvent(record))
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
