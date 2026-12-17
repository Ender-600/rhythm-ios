import Foundation
import SwiftData
import Testing
@testable import Rhythm

@MainActor struct CapturePlanningTests {
    private func store() throws -> BuddyStore {
        let schema = Schema([RhythmTask.self, Utterance.self, Tag.self, TaskScheduleChange.self, EventLog.self, BuddyNote.self])
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
        let store = BuddyStore(context: container.mainContext,
                               defaults: UserDefaults(suiteName: "capture." + UUID().uuidString)!, isolated: true)
        store.calendarEnabled = false
        return store
    }

    private func tomorrow(_ hour: Int, _ minute: Int = 0) throws -> Date {
        let calendar = Calendar.current
        let day = try #require(calendar.date(byAdding: .day, value: 1, to: .now))
        return try #require(calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day))
    }

    @Test func reviewNeverEscapesTonight() throws {
        let store = try store()
        let clock = try tomorrow(9)
        let meeting = RhythmTask(title: "会议", windowStart: try tomorrow(19), windowEnd: try tomorrow(20))
        let parsed = try #require(BuddyLocalParser.parse("今晚看书半小时", now: clock))
        var draft = try #require(BuddyCaptureDraft.prepare(parsed, tasks: [meeting]).first)
        draft.plan(in: store, tasks: [meeting], now: clock)
        let expected = try tomorrow(20, 5)
        #expect(draft.start == expected)
        meeting.windowEnd = try tomorrow(21)
        draft.plan(in: store, tasks: [meeting], now: clock)
        #expect(draft.start == nil && draft.planningMessage != nil)
        #expect(draft.makeTask(transcript: "", seconds: nil).buddyInbox)
        #expect(try store.context.fetchCount(FetchDescriptor<RhythmTask>()) == 0)
    }

    @Test func interviewPreferenceChangesOnlyEligibleSlots() throws {
        let store = try store()
        let at = try tomorrow(15, 40)
        let meeting = RhythmTask(title: "面试", windowStart: try tomorrow(15), windowEnd: at)
        meeting.isInterview = true
        let parsed = try #require(BuddyLocalParser.parse("明天下午写笔记半小时"))
        var draft = try #require(BuddyCaptureDraft.prepare(parsed, tasks: [meeting]).first)
        draft.plan(in: store, tasks: [meeting], now: at)
        #expect(draft.start == at)
        store.memory.confirm(minutes: 30, source: .restPreview)
        draft.plan(in: store, tasks: [meeting], now: at)
        #expect(draft.start == at.addingTimeInterval(1800))
        #expect(draft.preferenceIDs.count == 1)
        let explicit = try #require(BuddyLocalParser.parse("明天15:40写笔记半小时"))
        var fixed = try #require(BuddyCaptureDraft.prepare(explicit, tasks: [meeting]).first)
        fixed.plan(in: store, tasks: [meeting], now: at)
        #expect(fixed.start == at && fixed.preferenceIDs.isEmpty)
        #expect(fixed.makeTask(transcript: "", seconds: nil).scheduleSource == .manual)
        store.memory.setEnabled(false)
        draft.plan(in: store, tasks: [meeting], now: at)
        #expect(draft.start == at && draft.preferenceIDs.isEmpty)
    }
}
