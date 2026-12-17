import Foundation
import Testing
@testable import Rhythm

@MainActor struct EventFeedbackTests {
    let at = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func preparationNeverInheritsInterviewRecoveryFromCapture() throws {
        let input = "明天下午三点准备面试"
        let result = try #require(BuddyLocalParser.parse(input))
        var draft = try #require(BuddyCaptureDraft.prepare(result, tasks: []).first)
        draft.isInterview = true
        let task = draft.makeTask(transcript: input, seconds: nil)
        #expect(task.itemType == .task && !task.isInterview)
    }

    @Test func onlyConfirmedAttendanceAllowsAReflection() throws {
        let event = RhythmTask(title: "面试", windowStart: at.addingTimeInterval(-3600), windowEnd: at, itemType: .event)
        event.isInterview = true
        let confirmed = at.addingTimeInterval(600)
        let now = confirmed.addingTimeInterval(301)
        func review() -> ProactiveTrigger? {
            ProactiveContextBuilder.review(event, now: now, reviewedAt: nil)
        }
        #expect(review() == nil)
        event.recordEventOutcome(.attended, now: confirmed)
        let trigger = try #require(review())
        #expect(trigger.occurrence == confirmed && trigger.topic == .reflection)
        #expect(BuddyDecisions.recent([event], now: now)?.id == event.id)
        #expect(ProactiveContextBuilder.review(event, now: now, reviewedAt: now) == nil)
        event.recordEventOutcome(.scheduled, now: now)
        #expect(review() == nil)
        event.recordEventOutcome(.cancelled, now: now)
        #expect(review() == nil && BuddyDecisions.upcoming([event], now: at.addingTimeInterval(-30)).isEmpty)
    }

    @Test func plannedAndActualRecoveryAreDistinctAndNeverBecomeTaskEffort() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let memory = PlanningMemory(defaults: defaults)
        memory.confirm(minutes: 30, source: .settings, now: at.addingTimeInterval(-3600))
        let event = RhythmTask(title: "面试", windowStart: at.addingTimeInterval(-3600), windowEnd: at, itemType: .event)
        event.isInterview = true
        func gaps() -> [AutoPlanGap] {
            ContextBuilder.recoveryGaps(tasks: [event], memory: memory, now: at)
        }
        #expect(gaps().first?.start == at)
        event.recordEventOutcome(.cancelled, now: at)
        #expect(gaps().isEmpty)
        event.recordEventOutcome(.scheduled, now: at)
        let actual = at.addingTimeInterval(900)
        event.recordEventOutcome(.attended, now: actual)
        #expect(gaps().first?.start == actual)
        let feedback = FeedbackService(defaults: defaults)
        feedback.historyEnabled = true
        // A malformed legacy row still cannot enter the task-only estimator.
        event.status = .done
        event.completedAt = actual
        event.actualMinutes = 55
        event.seriesID = UUID()
        feedback.complete(event)
        #expect(feedback.outcomes.isEmpty)
        memory.setEnabled(false)
        #expect(gaps().isEmpty)
    }
}
