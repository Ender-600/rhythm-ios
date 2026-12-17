import Foundation
import SwiftData
import Testing
@testable import Rhythm

@MainActor
@Suite("Apple 日历导出保护")
struct CalendarExportSafetyTests {
    private let modified = Date(timeIntervalSinceReferenceDate: 810_000_000)
    private let start = Date(timeIntervalSinceReferenceDate: 810_003_600)
    private var end: Date { start.addingTimeInterval(1800) }
    private let identifier = "linked"

    private func revision(title: String = "周报", notes: String? = "由 Rhythm 创建",
                          offset: TimeInterval = 0) throws -> CalendarExportRevision {
        try #require(CalendarExportRevision(
            modifiedAt: modified.addingTimeInterval(offset), calendarID: "personal", title: title,
            start: start, end: end, allDay: false, location: nil, notes: notes, url: nil
        ))
    }

    private func linkedTask() throws -> RhythmTask {
        let task = RhythmTask(title: "周报", windowStart: start, windowEnd: end)
        task.appleCalendarEventIdentifier = identifier
        task.appleCalendarSyncedAt = modified
        task.appleCalendarFingerprint = try revision().fingerprint
        return task
    }

    private func event(_ revision: CalendarExportRevision?) -> AppleCalendarEvent {
        AppleCalendarEvent(id: identifier, title: "周报", startDate: start, endDate: end,
                           calendarTitle: "个人", exportRevision: revision)
    }

    @Test func firstExportAndUpdateHaveDifferentPermissionRequirements() throws {
        let task = RhythmTask(title: "周报", windowStart: start, windowEnd: end)
        #expect(try CalendarService.exportTarget(for: task, access: .writeOnly, readingEnabled: false) == nil)
        #expect(throws: CalendarService.CalendarError.writeAccessRequired) {
            try CalendarService.exportTarget(for: task, access: .denied, readingEnabled: true)
        }
        task.appleCalendarEventIdentifier = identifier
        #expect(throws: CalendarService.CalendarError.readAccessRequired) {
            try CalendarService.exportTarget(for: task, access: .writeOnly, readingEnabled: true)
        }
        #expect(throws: CalendarService.CalendarError.readAccessRequired) {
            try CalendarService.exportTarget(for: task, access: .fullAccess, readingEnabled: false)
        }
        #expect(try CalendarService.exportTarget(for: task, access: .fullAccess, readingEnabled: true) == identifier)
    }

    @Test func deletionAndBrokenLinkNeverBecomeNewExports() throws {
        let task = try linkedTask()
        for id in [nil, "", "replacement"] {
            #expect(throws: CalendarService.CalendarError.exportMissing) {
                try CalendarService.validateExistingExport(for: task, id: id, revision: nil)
            }
        }
        task.appleCalendarEventIdentifier = nil
        #expect(throws: CalendarService.CalendarError.exportMissing) {
            try CalendarService.exportTarget(for: task, access: .fullAccess, readingEnabled: true)
        }
    }

    @Test func localEditsCanUpdateOriginalButAnOutdatedSlotStaysBusy() throws {
        let task = try linkedTask()
        let original = try revision()
        let appointment = event(original)
        #expect(CalendarService.isUnchangedExport(appointment, for: task))
        task.title = "提交周报"
        task.windowStart = start.addingTimeInterval(3600)
        task.windowEnd = end.addingTimeInterval(3600)
        try CalendarService.validateExistingExport(for: task, id: identifier, revision: original)
        #expect(!CalendarService.isUnchangedExport(appointment, for: task))
        task.windowStart = nil
        #expect(!CalendarService.isUnchangedExport(appointment, for: task))
    }

    @Test func changedTimestampOrSameSecondContentEditBlocksWriteAndDeduplication() throws {
        let task = try linkedTask()
        let changes = try [revision(offset: 1), revision(title: "年报"),
                           revision(notes: "由 Rhythm 创建\n\n在日历内修改")]
        for change in changes {
            #expect(throws: CalendarService.CalendarError.exportChanged) {
                try CalendarService.validateExistingExport(for: task, id: identifier, revision: change)
            }
            #expect(!CalendarService.isUnchangedExport(event(change), for: task))
        }
    }

    @Test func unverifiedOrAmbiguousLinksStayBusy() throws {
        let task = try linkedTask()
        let original = try event(revision())
        #expect(CalendarService.unchangedExportIDs(for: [task], in: [original]) == [identifier])
        #expect(CalendarService.unchangedExportIDs(for: [task], in: [event(nil)]).isEmpty)
        #expect(CalendarService.unchangedExportIDs(for: [task], in: [original, original]).isEmpty)
        let duplicate = try linkedTask()
        #expect(CalendarService.unchangedExportIDs(for: [task, duplicate], in: [original]).isEmpty)
        task.appleCalendarFingerprint = Data()
        #expect(!CalendarService.isUnchangedExport(original, for: task))
    }

    @Test func legacyExportNeedsMarkerAndKnownModificationTime() throws {
        let task = try linkedTask()
        task.appleCalendarFingerprint = nil
        task.appleCalendarSyncedAt = modified.addingTimeInterval(0.5)
        let original = try event(revision())
        #expect(CalendarService.isUnchangedExport(original, for: task))
        let changed = try event(revision(offset: 1))
        #expect(!CalendarService.isUnchangedExport(changed, for: task))
        for (stamp, notes) in [(nil, "由 Rhythm 创建"), (modified, "自己的日程")] {
            let unverified = CalendarExportRevision(modifiedAt: stamp, calendarID: "personal", title: "周报",
                                                    start: start, end: end, allDay: false, location: nil,
                                                    notes: notes, url: nil)
            #expect(unverified == nil)
            #expect(!CalendarService.isUnchangedExport(event(unverified), for: task))
        }
        task.appleCalendarSyncedAt = nil
        #expect(!CalendarService.isUnchangedExport(original, for: task))
    }

    @Test func undoRestoresTheOriginalBaseline() throws {
        let schema = Schema([RhythmTask.self, Utterance.self, Tag.self, TaskScheduleChange.self])
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
        let context = ModelContext(container)
        let task = try linkedTask()
        let original = try event(revision())
        context.insert(task)
        try context.save()
        let snapshot = BuddyTaskSnapshot(task)
        context.delete(task)
        try context.save()
        let restored = snapshot.restore(in: context)
        try context.save()
        #expect(restored.appleCalendarFingerprint == original.exportRevision?.fingerprint)
        #expect(CalendarService.isUnchangedExport(original, for: restored))
    }
}
