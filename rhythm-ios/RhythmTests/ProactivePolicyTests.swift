import Foundation
import SwiftData
import Testing
@testable import Rhythm

@MainActor
@Suite("Proactive decisions, privacy and delivery")
struct ProactivePolicyTests {
    private var calendar: Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return result
    }

    private func time(_ hour: Int, _ minute: Int, day: Int = 8) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func coordinator() -> ProactiveCoordinator {
        ProactiveCoordinator(defaults: UserDefaults(suiteName: "Rhythm.PolicyTests." + UUID().uuidString)!)
    }

    private func interview(day: Int = 8) -> ProactiveTrigger {
        ProactiveTrigger(topic: .reflection, taskID: UUID(), occurrence: time(15, 40, day: day))
    }

    @Test func exampleTimeline() {
        let trigger = interview()
        let meeting = DateInterval(start: time(16, 10), end: time(16, 25))
        func decision(_ date: Date) -> ProactiveDecision {
            ProactivePolicy.evaluate(trigger, context: ProactiveContext(now: date, calendar: calendar, busy: [meeting]), history: [])
        }
        #expect(decision(time(15, 40)) == .deferUntil(time(15, 45)))
        #expect(decision(time(15, 45)) == .showOnHome)
        #expect(decision(time(15, 59)) == .showOnHome)
        #expect(decision(time(16, 0)) == .deferUntil(time(16, 25)))
        #expect(decision(time(16, 10)) == .deferUntil(time(16, 25)))
        #expect(decision(time(16, 25)) == .showOnHome)
        #expect(decision(time(16, 40)) == .silence)
    }

    @Test func gatesApplyEvenToConflicts() {
        let trigger = ProactiveTrigger(topic: .deadline, taskID: UUID(), occurrence: time(9, 30, day: 9))
        var context = ProactiveContext(now: time(22, 0), calendar: calendar)
        #expect(ProactivePolicy.evaluate(trigger, context: context, history: []) == .deferUntil(time(8, 0, day: 9)))
        context.now = time(8, 0, day: 9)
        #expect(ProactivePolicy.evaluate(trigger, context: context, history: []) == .showOnHome)
        context.focusing = true
        #expect(ProactivePolicy.evaluate(trigger, context: context, history: []) == .silence)
        context.focusing = false
        context.enabled = false
        #expect(ProactivePolicy.evaluate(trigger, context: context, history: []) == .silence)
        context.enabled = true
        context.quietDate = context.now
        #expect(ProactivePolicy.evaluate(trigger, context: context, history: []) == .silence)
    }

    @Test func priorityReservationRestartAndNewDay() throws {
        let coordinator = coordinator()
        let reflection = interview()
        let deadline = ProactiveTrigger(topic: .deadline, taskID: UUID(), occurrence: time(16, 40))
        let friction = ProactiveTrigger(topic: .repeatedDelay, taskID: UUID(), occurrence: time(14, 0))
        let candidates = [reflection, friction, deadline]
        var context = ProactiveContext(now: time(16, 0), calendar: calendar)
        let claim = try #require(coordinator.reserve(candidates, context: context))
        #expect(claim.trigger == deadline)
        #expect(coordinator.reserve(candidates, context: context) == nil)
        #expect(coordinator.shown(claim, at: context.now))
        #expect(!coordinator.shown(claim, at: context.now))
        let restarted = ProactiveCoordinator(defaults: coordinator.defaults)
        #expect(restarted.reserve(candidates, context: context) == nil)
        #expect(restarted.reserve([reflection, friction], context: context) == nil)
        context.now = time(16, 0, day: 9)
        #expect(restarted.reserve([interview(day: 9)], context: context) != nil)
    }

    @Test func laterRechecksBusyTimeOnceAndExpires() throws {
        let coordinator = coordinator()
        let trigger = interview()
        var context = ProactiveContext(now: time(15, 50), calendar: calendar)
        let first = try #require(coordinator.reserve([trigger], context: context))
        #expect(coordinator.shown(first, at: context.now))
        #expect(!coordinator.respond(first.id, .later, at: context.now, retryAt: time(16, 40)))
        #expect(coordinator.respond(first.id, .later, at: context.now, retryAt: time(16, 0)))
        #expect(coordinator.reserve([trigger], context: context) == nil)
        context.now = time(16, 0)
        context.busy = [DateInterval(start: time(16, 10), end: time(16, 25))]
        #expect(coordinator.reserve([trigger], context: context) == nil)
        context.now = time(16, 25)
        let retry = try #require(coordinator.reserve([trigger], context: context))
        #expect(first.id == retry.id)
        #expect(coordinator.shown(retry, at: context.now))
        #expect(!coordinator.respond(retry.id, .later, at: context.now, retryAt: time(16, 35)))
        #expect(coordinator.respond(retry.id, .engaged, at: context.now))
        #expect(coordinator.recentInteractionID(taskID: trigger.taskID, now: context.now) == retry.id)
        #expect(coordinator.reserve([trigger], context: context) == nil)
    }

    @Test func declineCooldownAndReset() throws {
        let coordinator = coordinator()
        for day in 8...9 {
            let context = ProactiveContext(now: time(16, 0, day: day), calendar: calendar)
            let first = try #require(coordinator.reserve([interview(day: day)], context: context))
            #expect(coordinator.shown(first, at: context.now))
            #expect(coordinator.respond(first.id, .declined, at: context.now))
        }
        var context = ProactiveContext(now: time(15, 59, day: 16), calendar: calendar)
        let trigger = interview(day: 16)
        #expect(coordinator.reserve([trigger], context: context) == nil)
        context.now = time(16, 0, day: 16)
        #expect(coordinator.reserve([trigger], context: context) != nil)
        coordinator.reset(at: context.now)
        #expect(coordinator.reserve([trigger], context: context) == nil)
    }

    @Test func noResponseDoesNotCountAsRejectionAndQuietCancelsRetry() throws {
        let coordinator = coordinator()
        for day in 8...10 {
            let context = ProactiveContext(now: time(16, 0, day: day), calendar: calendar)
            let trigger = interview(day: day)
            let first = try #require(coordinator.reserve([trigger], context: context))
            #expect(coordinator.shown(first, at: context.now))
            if day == 10 {
                #expect(coordinator.respond(first.id, .later, at: context.now, retryAt: time(16, 5, day: day)))
                var paused = context
                paused.quietDate = context.now
                #expect(coordinator.reserve([], context: paused) == nil)
                paused.quietDate = nil
                paused.now = time(16, 5, day: day)
                #expect(coordinator.reserve([trigger], context: paused) == nil)
            }
        }
    }

    @Test func snapshotsRequireAnActualHardConflictOrUnansweredCompletion() throws {
        let schema = Schema([RhythmTask.self, Utterance.self, Tag.self, TaskScheduleChange.self, EventLog.self, BuddyNote.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let store = BuddyStore(context: container.mainContext,
                               defaults: UserDefaults(suiteName: "Proactive." + UUID().uuidString)!, isolated: true)
        store.calendarEnabled = false
        let now = time(16, 0)
        let task = RhythmTask(title: "周报")
        task.estimatedMinutes = 60
        task.deadline = now.addingTimeInterval(1200)
        func topics() -> [ProactiveTrigger.Topic] {
            ProactiveContextBuilder.snapshot(store: store, tasks: [task], now: now).1.map(\.topic)
        }
        #expect(topics().isEmpty)
        task.deadlineIsHard = true
        #expect(topics() == [.deadline])
        task.status = .done
        task.isInterview = true
        task.completedAt = time(15, 50)
        #expect(topics() == [.reflection])
        store.context.insert(BuddyNote("聊过了", task: task, date: time(15, 51)))
        try store.context.save()
        #expect(topics().isEmpty)
    }

    @Test func reviewRequiresEvidenceAndImportance() {
        let now = time(16, 0)
        let task = RhythmTask(title: "面试笔记", windowStart: time(15, 0), windowEnd: time(15, 40))
        func eligible() -> Bool { ProactiveContextBuilder.review(task, now: now, reviewedAt: nil) != nil }
        #expect(!eligible())
        task.status = .done
        task.completedAt = time(15, 40)
        #expect(!eligible())
        task.isInterview = true
        #expect(eligible())
        #expect(ProactiveContextBuilder.review(task, now: now, reviewedAt: time(15, 45)) == nil)
        task.skippedAt = time(15, 40)
        #expect(!eligible())
        task.skippedAt = nil
        task.completedAt = nil
        #expect(!eligible())
    }

    @Test func repeatedDelayExcludesAutoMovesAndUndo() {
        let item = RhythmTask(title: "周报")
        func change(_ index: Int, _ from: Int, _ to: Int, auto: Bool = false, restore: Bool = false) -> TaskScheduleChange {
            let entry = TaskScheduleChange(changeType: restore ? .restored : .snoozed, previousWindowStart: time(from, 0),
                                           previousWindowEnd: nil, newWindowStart: time(to, 0), newWindowEnd: nil,
                                           wasUserInitiated: !auto)
            entry.changedAt = time(12, index)
            return entry
        }
        func eligible() -> Bool {
            ProactiveContextBuilder.repeatedDelay(item, now: time(13, 0), since: .distantPast) != nil
        }
        item.scheduleChanges = [change(0, 9, 10), change(1, 10, 11), change(2, 11, 12, auto: true)]
        #expect(!eligible())
        item.scheduleChanges?.append(change(3, 12, 13))
        #expect(eligible())
        item.scheduleChanges?.append(change(4, 13, 12, restore: true))
        #expect(!eligible())
    }
}
