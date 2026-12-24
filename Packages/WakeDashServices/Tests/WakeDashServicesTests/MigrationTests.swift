import Foundation
import SwiftData
import Testing
import WakeDashCore
@testable import WakeDashServices

/// The database as version 1.0 build 1 wrote it.
private enum FirstBuild {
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

        init() {}
    }

    @Model
    final class WakeEvent {
        var id: UUID = UUID()
        var date: Date = Date()
        var solveSeconds: Double = 0
        var problemCount: Int = 0
        var wrongAnswers: Int = 0
        var difficultyRaw: String = "medium"

        init() {}
    }
}

/// The alarms as they were before one could accept any code.
private enum BeforeAnyCode {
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
        var wakeCheckMinutes: Int = 7
        var toughLove: Bool = false
        var createdAt: Date = Date()
        var missionRaw: String = "math"
        var barcodePayload: String?
        var barcodeName: String?

        init() {}
    }
}

/// The alarms as they were before one could skip a morning.
private enum BeforePauses {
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
        var wakeCheckMinutes: Int = 7
        var toughLove: Bool = false
        var createdAt: Date = Date()
        var missionRaw: String = "math"
        var barcodePayload: String?
        var barcodeName: String?
        var acceptsAnyCode: Bool = false

        init() {}
    }
}

@MainActor
struct MigrationTests {
    @Test
    func alarmsFromBeforePausesRingEveryWeek() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "default.store")
        do {
            let container = try ModelContainer(
                for: BeforePauses.WakeAlarm.self, configurations: ModelConfiguration(url: url)
            )
            let context = ModelContext(container)
            let alarm = BeforePauses.WakeAlarm()
            alarm.weekdays = [2, 6]
            alarm.acceptsAnyCode = true
            context.insert(alarm)
            try context.save()
        }
        let store = try SwiftDataStore(configuration: ModelConfiguration(url: url))
        var alarm = try #require(try store.alarms().first)
        #expect(alarm.weekdays == [2, 6])
        #expect(alarm.acceptsAnyCode)
        #expect(alarm.pausedUntil == nil)

        let end = Date(timeIntervalSince1970: 1_800_000_000)
        alarm.pausedUntil = end
        try store.save(alarm)
        #expect(try store.alarms().first?.pausedUntil == end)
    }

    @Test
    func aRegisteredCodeIsStillTheOnlyOneAfterTheUpdate() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "default.store")
        do {
            let container = try ModelContainer(
                for: BeforeAnyCode.WakeAlarm.self, configurations: ModelConfiguration(url: url)
            )
            let context = ModelContext(container)
            let alarm = BeforeAnyCode.WakeAlarm()
            alarm.missionRaw = "barcode"
            alarm.barcodePayload = "123"
            alarm.barcodeName = "Tea"
            context.insert(alarm)
            try context.save()
        }
        let alarm = try #require(try SwiftDataStore(configuration: ModelConfiguration(url: url)).alarms().first)
        #expect(alarm.mission == .barcode)
        #expect(alarm.barcode == Barcode(payload: "123", name: "Tea"))
        #expect(!alarm.acceptsAnyCode)
    }

    @Test
    func alarmsAndHistoryOfTheFirstBuildSurviveTheUpdate() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "default.store")

        let alarmID = UUID()
        do {
            let container = try ModelContainer(
                for: FirstBuild.WakeAlarm.self, FirstBuild.WakeEvent.self, configurations: ModelConfiguration(url: url)
            )
            let context = ModelContext(container)
            let alarm = FirstBuild.WakeAlarm()
            alarm.id = alarmID
            alarm.hour = 6
            alarm.minute = 45
            alarm.label = "Gym"
            alarm.weekdays = [2, 4]
            alarm.difficultyRaw = "hard"
            alarm.soundRaw = "pulse"
            alarm.toughLove = true
            context.insert(alarm)
            let second = FirstBuild.WakeAlarm()
            second.hour = 8
            second.stayAwakeCheck = false
            context.insert(second)
            let event = FirstBuild.WakeEvent()
            event.solveSeconds = 42
            event.problemCount = 3
            context.insert(event)
            try context.save()
        }

        let store = try SwiftDataStore(configuration: ModelConfiguration(url: url))
        let alarms = try store.alarms()
        #expect(alarms.first == AlarmItem(
            id: alarmID, hour: 6, minute: 45, label: "Gym", weekdays: [2, 4], mission: .math,
            difficulty: .hard, sound: .pulse, wakeCheckMinutes: 7, toughLove: true
        ))
        #expect(alarms.last?.wakeCheckMinutes == nil)
        let record = try #require(try store.records().first)
        #expect(record.solveSeconds == 42)
        #expect(record.rangAt == nil)
        #expect(record.outcome == .solved)
    }
}
