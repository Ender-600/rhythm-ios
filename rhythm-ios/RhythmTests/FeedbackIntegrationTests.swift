import Foundation
import SwiftData
import Testing
@testable import Rhythm

@MainActor struct FeedbackIntegrationTests {
    private func setup() throws -> (BuddyStore, UUID) {
        let schema = Schema([RhythmTask.self, Utterance.self, Tag.self, TaskScheduleChange.self, EventLog.self, BuddyNote.self])
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
        let store = BuddyStore(context: container.mainContext,
                               defaults: UserDefaults(suiteName: "feedback.integration." + UUID().uuidString)!, isolated: true)
        store.feedback.historyEnabled = true
        let series = UUID()
        for (index, minutes) in [55, 50, 60].enumerated() {
            let task = RhythmTask(title: "周报")
            task.seriesID = series
            task.complete(actualMinutes: minutes)
            task.completedAt = .now.addingTimeInterval(Double(index - 3) * 86400)
            #expect(store.save([task], created: true))
        }
        return (store, series)
    }

    @Test func measurementsReachOnlyLinkedDraftsAndClearWithMemory() throws {
        let (store, series) = try setup()
        let parsed = try #require(BuddyLocalParser.parse("明天上午写周报"))
        var draft = try #require(BuddyCaptureDraft.prepare(parsed, tasks: []).first)
        draft.plan(in: store, tasks: [], now: .now)
        #expect(!draft.estimatedFromHistory)
        let originalMinutes = draft.minutes
        draft.seriesID = series
        draft.plan(in: store, tasks: [], now: .now)
        #expect(draft.minutes == 55 && draft.estimatedFromHistory)
        #expect(draft.makeTask(transcript: "", seconds: nil).seriesID == series)
        var unscheduled = draft
        unscheduled.start = nil
        let inbox = unscheduled.makeTask(transcript: "", seconds: nil)
        #expect(inbox.buddyInbox && inbox.estimatedMinutes == originalMinutes && !inbox.durationIsExplicit)
        var explicit = draft
        explicit.minutes = 30
        explicit.durationIsExplicit = true
        explicit.plan(in: store, tasks: [], now: .now)
        #expect(explicit.minutes == 30 && !explicit.estimatedFromHistory)
        store.clearNotes()
        draft.plan(in: store, tasks: [], now: .now)
        #expect(draft.minutes == originalMinutes && !draft.estimatedFromHistory)
        #expect(!store.feedback.historyEnabled && store.feedback.outcomes.isEmpty)
        #expect(try store.context.fetchCount(FetchDescriptor<RhythmTask>()) == 3)
    }

    @Test func reviewRecordsDurationChangesAndRefusesAnOutdatedTarget() throws {
        let (store, _) = try setup()
        let parsed = try #require(BuddyLocalParser.parse("明天上午写周报"))
        var draft = try #require(BuddyCaptureDraft.prepare(parsed, tasks: []).first)
        draft.plan(in: store, tasks: [], now: .now)
        draft.recordPreview(in: store.feedback)
        draft.minutes += 5
        draft.recordPreview(in: store.feedback)
        let task = draft.makeTask(transcript: "", seconds: nil)
        store.feedback.respond(id: draft.id, taskID: task.id, accepted: true, appliedStart: task.windowStart,
                               appliedMinutes: draft.minutes)
        #expect(store.feedback.decisions.count == 1)
        #expect(store.feedback.decisions.first?.response?.choice == .adjusted)
        let later = try #require(BuddyLocalParser.parse("帮我往后推半小时"))
        var move = try #require(BuddyCaptureDraft.prepare(later, tasks: [task]).first)
        move.target(task)
        #expect(move.stillTargets(task))
        task.deadline = .now
        task.deadlineIsHard = true
        #expect(!move.stillTargets(task))
    }

    @Test func automaticReplanAndUndoAreNotUserEndorsements() async throws {
        let (store, series) = try setup()
        let task = RhythmTask(title: "周报")
        task.seriesID = series
        task.estimatedMinutes = 30
        task.durationIsExplicit = false
        store.context.insert(task)
        try store.context.save()
        let service = store.autoPlanService
        service.configure(with: store.context, replanOnStartup: false)
        let now = Date()
        let plan = try #require(service.preview(now: now))
        let applied = await service.apply(plan, now: now)
        #expect(applied)
        let entry = try #require(store.feedback.decisions.first)
        #expect(entry.id == plan.decisionID && entry.taskID == task.id && entry.active)
        #expect(entry.shownAt == nil && entry.minutes == 55 && entry.source == .history)
        #expect(task.windowDuration == TimeInterval(3300))
        let undone = await service.undo(plan, now: now)
        #expect(undone && task.windowStart == nil)
        #expect(store.feedback.decisions.first?.response?.undoneAt != nil)
        #expect(store.feedback.estimate(seriesID: series) == 55)
    }
}
