import Foundation
import SwiftData
import Testing
@testable import Rhythm

@MainActor struct EventLifecycleTests {
    private func makeStore() throws -> BuddyStore {
        let schema = Schema([RhythmTask.self, Utterance.self, Tag.self, TaskScheduleChange.self, EventLog.self, BuddyNote.self])
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
        let store = BuddyStore(context: container.mainContext,
                               defaults: UserDefaults(suiteName: UUID().uuidString)!, isolated: true)
        store.eventLogService.configure(with: store.context)
        return store
    }

    @Test func invalidEventPreventsPartialBatchSave() throws {
        let store = try makeStore()
        let task = RhythmTask(title: "准备会议", itemType: .task)
        let invalid = RhythmTask(title: "会议", itemType: .event)
        #expect(!store.save([task, invalid], created: true))
        #expect(try store.context.fetchCount(FetchDescriptor<RhythmTask>()) == 0)
    }

    @Test func attendanceAndCancellationRequireExplicitUserAction() async throws {
        let store = try makeStore()
        let now = Date()
        let event = RhythmTask(title: "面试", windowStart: now.addingTimeInterval(-3600), windowEnd: now,
                               itemType: .event, movePolicy: .proposeOnly)
        #expect(store.save([event], created: true))
        for action in ["start_task", "mark_done", "skip_task", "need_more_time"] {
            await store.openReminder(id: event.id, action: action, category: "window_start")
            #expect(store.path == [.calendar] && store.calendarEventID == event.id)
            #expect(event.eventOutcome == .scheduled && event.status == .notStarted)
        }
        #expect(store.setEventOutcome(.attended, for: event, now: now))
        #expect(event.confirmedActivityEnd == now && event.actualMinutes == nil)
        #expect(store.setEventOutcome(.scheduled, for: event, now: now))
        #expect(store.setEventOutcome(.cancelled, for: event, now: now))
        #expect(!event.isActiveItem && store.feedback.outcomes.isEmpty)
        #expect(try store.context.fetchCount(FetchDescriptor<EventLog>()) == 0)
        #expect(store.setEventOutcome(.scheduled, for: event, now: now))
        #expect(event.windowEnd == now && event.movePolicy == .proposeOnly)
    }
}
