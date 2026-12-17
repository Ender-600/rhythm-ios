import Foundation
import SwiftData
import Testing
@testable import Rhythm

@MainActor
@Suite("Buddy data, permissions and reminders")
struct BuddyFlowTests {
    private func makeStore() throws -> BuddyStore {
        let schema = Schema([RhythmTask.self, Utterance.self, Tag.self, TaskScheduleChange.self, EventLog.self, BuddyNote.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let store = BuddyStore(context: container.mainContext,
                               defaults: UserDefaults(suiteName: "BuddyFlow." + UUID().uuidString)!, isolated: true)
        store.calendarEnabled = false
        store.eventLogService.configure(with: store.context)
        return store
    }

    @Test func undoRestoresDataAndKeepsTheSameID() throws {
        let store = try makeStore()
        let task = RhythmTask(title: "自习", windowStart: .now, windowEnd: Date.now.addingTimeInterval(3600))
        task.buddyConfirmed = true
        task.buddyLocation = "图书馆"
        task.snoozeUntil(Date.now.addingTimeInterval(1800))
        let id = task.id
        #expect(store.save([task], created: true))
        let start = try #require(task.windowStart)
        let end = try #require(task.windowEnd)
        #expect(end.timeIntervalSince(start) > 3599)
        let history = task.scheduleChanges?.count
        store.remove(task)
        #expect(store.task(id) == nil)
        store.undoDeletion?()
        let restored = try #require(store.task(id))
        #expect(restored.buddyConfirmed)
        #expect(restored.buddyLocation == "图书馆")
        #expect(restored.scheduleChanges?.count == history)
        #expect(restored.windowStart == start)
    }

    @Test func notesAreIndependentAndPrivacyResetKeepsTasks() throws {
        let store = try makeStore()
        let task = RhythmTask(title: "散步")
        #expect(store.save([task], created: true))
        #expect(store.addNote("  ", task: task) == nil)
        let id = try #require(store.addNote(" 沿河走走 ", task: task))
        let note = try #require(try store.context.fetch(FetchDescriptor<BuddyNote>()).first)
        #expect(note.id == id)
        #expect(note.text == "沿河走走")
        #expect(note.relatedTitle == task.title)
        store.remember = true
        store.bufferMinutes = 30
        store.clearNotes()
        #expect(try store.context.fetchCount(FetchDescriptor<BuddyNote>()) == 0)
        #expect(store.task(task.id) != nil)
        #expect(!store.remember)
        #expect(store.bufferMinutes == 15)
    }

    @Test func plannerPreservesUserChoices() async throws {
        let store = try makeStore()
        let inbox = RhythmTask(title: "待安排")
        inbox.buddyInbox = true
        let start = Date.now.addingTimeInterval(-7200)
        let approved = RhythmTask(title: "确认过的计划", windowStart: start, windowEnd: start.addingTimeInterval(600))
        approved.scheduleSource = .auto
        approved.buddyConfirmed = true
        let automatic = RhythmTask(title: "可自动排程")
        #expect(store.save([inbox, approved, automatic], created: true))
        store.autoPlanService.configure(with: store.context)
        await store.autoPlanService.replanNow()
        #expect(inbox.windowStart == nil)
        #expect(approved.windowStart == start)
        #expect(automatic.windowStart != nil)
    }

    @Test func quietHoursIncludeStartAndExcludeEnd() throws {
        let calendar = Calendar(identifier: .gregorian)
        func muted(_ hour: Int, _ minute: Int) -> Bool {
            let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: hour, minute: minute))!
            return NotificationScheduler.isMuted(date, from: 1320, to: 480, calendar: calendar)
        }
        #expect(muted(22, 0))
        #expect(muted(7, 59))
        #expect(!muted(8, 0))
        #expect(!muted(21, 59))
        #expect(!NotificationScheduler.isMuted(.now, from: 0, to: 0))
    }

    @Test func remindersRespectFixedTimesAndCompletedTasks() async throws {
        let store = try makeStore()
        let start = Date.now
        let meeting = RhythmTask(title: "会面", windowStart: start)
        meeting.scheduleSource = .manual
        #expect(store.save([meeting], created: true))
        let id = meeting.id
        await store.openReminder(id: id, action: "need_more_time", category: "")
        #expect(store.path == [.detail(id), .edit(id)])
        #expect(meeting.windowStart == start)
        await store.openReminder(id: id, action: "mark_done", category: "")
        #expect(meeting.status == .done)
        await store.openReminder(id: id, action: "start_task", category: "")
        #expect(store.path == [.detail(id)])
        #expect(BuddyDecisions.upcoming([meeting], now: .now).isEmpty)
    }
}
