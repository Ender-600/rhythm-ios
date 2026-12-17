import Foundation
import Testing
@testable import Rhythm

@MainActor struct PlanningMemoryTests {
    @Test func onlyConfirmedInterviewsProduceRecoveryTime() throws {
        let suite = "memory-test." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let memory = PlanningMemory(defaults: defaults)
        let clock = Calendar.current
        let end = try #require(clock.date(bySettingHour: 15, minute: 40, second: 0, of: .now))
        let request = end.addingTimeInterval(-3600)
        let meeting = RhythmTask(title: "面试", windowStart: request, windowEnd: end)
        let target = end.addingTimeInterval(1800)
        func next() -> AutoPlanAssignment {
            let gaps = ContextBuilder.recoveryGaps(tasks: [meeting], memory: memory, now: request)
            return BuddyAvailability(busy: [], openMinute: 540, closeMinute: 1260, protectLunch: true,
                                     preferredGaps: gaps).proposal(from: end, minutes: 30)
        }
        memory.confirm(minutes: 30, source: .restPreview, now: request)
        #expect(next().windowStart == end)
        meeting.isInterview = true
        #expect(next().windowStart == target)
        #expect(next().preferenceIDs == [memory.preference?.id].compactMap { $0 })
        meeting.complete()
        meeting.completedAt = end.addingTimeInterval(900)
        let late = ContextBuilder.recoveryGaps(tasks: [meeting], memory: memory, now: meeting.completedAt!)
        #expect(late.first?.end == target.addingTimeInterval(900))
        memory.setEnabled(false)
        #expect(next().windowStart == end)
        #expect(next().preferenceIDs.isEmpty)
    }

    @Test func optInExpirationAndReset() throws {
        let suite = "memory-test." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let memory = PlanningMemory(defaults: defaults)
        let now = Date()
        memory.rest = RestRequest(activityID: UUID(), targetID: UUID(), minutes: 30,
                                  expiresAt: now.addingTimeInterval(3600), interactionID: nil)
        #expect(memory.active(at: now) == nil)
        memory.confirm(minutes: 30, source: .restPreview, now: now, expiresAt: now.addingTimeInterval(100))
        let saved = PlanningMemory(defaults: defaults)
        #expect(saved.rest == nil)
        #expect(saved.active(at: now)?.minutes == 30)
        #expect(saved.active(at: now.addingTimeInterval(100)) == nil)
        let revision = saved.revision
        saved.setEnabled(false)
        #expect(saved.revision != revision && saved.active(at: now) == nil)
        saved.clear(at: now)
        let again = PlanningMemory(defaults: defaults)
        #expect(again.preference == nil && again.resetAt == now)
    }
}
