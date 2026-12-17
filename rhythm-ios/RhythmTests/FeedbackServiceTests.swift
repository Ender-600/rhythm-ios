import Foundation
import Testing
@testable import Rhythm

@MainActor
struct FeedbackServiceTests {
    private let anchor = Date(timeIntervalSince1970: 1_800_000_000)
    private func at(_ delta: Int) -> Date { anchor.addingTimeInterval(Double(delta)) }

    private func isolated(_ assertions: (FeedbackService, UserDefaults) throws -> Void) throws {
        let name = "feedback-tests-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        try assertions(FeedbackService(defaults: defaults), defaults)
    }

    private func report(_ minutes: Int, _ series: UUID?, _ when: Int) -> RhythmTask {
        let task = RhythmTask(title: "Private report title")
        task.seriesID = series
        task.complete(actualMinutes: minutes)
        task.completedAt = at(when)
        return task
    }

    @Test func medianUsesOnlyThreeRecentValidMembers() throws {
        try isolated { service, _ in
            let series = UUID()
            #expect(!service.historyEnabled)
            service.complete(report(10, series, 0))
            #expect(service.outcomes.isEmpty)
            service.historyEnabled = true
            let first = report(55, series, 1)
            service.complete(first)
            service.complete(first)
            service.complete(report(60, series, 3))
            service.complete(report(50, UUID(), 4))
            service.complete(report(50, nil, 4))
            #expect(service.estimate(seriesID: series) == nil)
            #expect(service.estimate(seriesID: nil) == nil)

            // Delayed callback for week 2, then an unmeasured week 4.
            service.complete(report(50, series, 2))
            let missing = report(0, series, 4)
            missing.windowStart = at(-3600)
            service.complete(missing)
            #expect(service.estimate(seriesID: series) == 55)
            missing.actualMinutes = 50
            service.complete(missing)
            #expect(service.estimate(seriesID: series) == 50)
            missing.actualMinutes = 70
            service.complete(missing)
            #expect(service.estimate(seriesID: series) == 60)
            #expect(service.outcomes.filter { $0.seriesID == series }.count == 4)

            // Reopening removes the sample even if the old event gets replayed.
            service.reopen(taskID: missing.id, now: at(5))
            service.complete(missing, now: at(6))
            #expect(service.estimate(seriesID: series) == 55)
        }
    }

    @Test func focusAndCorrectionSurviveRestartButNotReset() throws {
        try isolated { service, defaults in
            service.historyEnabled = true
            let series = UUID()
            let timed = RhythmTask(title: "Private report title")
            timed.seriesID = series
            timed.totalActiveSeconds = 55 * 60
            timed.complete()
            timed.completedAt = at(1)
            service.complete(timed)
            service.complete(report(50, series, 2))
            service.complete(report(60, series, 3))
            #expect(service.outcomes.first?.measurement == .focus)
            #expect(service.outcomes.last?.measurement == .user)
            #expect(service.estimate(seriesID: series) == 55)

            let resumed = FeedbackService(defaults: defaults)
            #expect(resumed.estimate(seriesID: series) == 55)
            resumed.historyEnabled = false
            #expect(resumed.estimate(seriesID: series) == nil)
            resumed.complete(report(10, series, 4))
            resumed.historyEnabled = true
            #expect(resumed.estimate(seriesID: series) == 55)
            resumed.clear(at: at(5))
            let reset = FeedbackService(defaults: defaults)
            #expect(!reset.historyEnabled)
            reset.historyEnabled = true
            reset.complete(timed, now: at(6))
            #expect(reset.outcomes.isEmpty)
            #expect(reset.decisions.isEmpty)
        }
    }

    @Test func resultBelongsToLatestAppliedRevision() throws {
        try isolated { service, defaults in
            let task = report(45, UUID(), 8)
            let first = UUID(), second = UUID(), rejected = UUID()
            let preference = UUID(), interaction = UUID()
            for (index, id) in [first, rejected, second, second].enumerated() {
                service.propose(id: id, taskID: task.id, previousStart: at(0),
                    proposedStart: at(10), minutes: 30, preferenceIDs: [preference],
                    interactionID: interaction, source: .explicit, now: at(index))
                service.respond(id: id, taskID: task.id, accepted: id != rejected,
                    appliedStart: at(id == second ? 20 : 10), now: at(index))
            }
            service.respond(id: second, taskID: task.id, accepted: false, appliedStart: nil)
            let restored = FeedbackService(defaults: defaults)
            try #require(restored.decisions.count == 3)
            #expect(restored.decisions[0].response?.replacedBy == second)
            #expect(restored.decisions[1].response?.choice == .rejected)
            #expect(restored.decisions[1].response?.appliedRevision == nil)
            #expect(restored.decisions[2].response?.choice == .adjusted)
            #expect(restored.decisions[2].interactionID == interaction)
            #expect(restored.decisions[2].preferenceIDs == [preference])
            restored.complete(task)
            restored.complete(task)
            #expect(restored.outcomes.count == 1)
            #expect(restored.outcomes.first?.decisionID == second)
            #expect(restored.outcomes.first?.appliedRevision == restored.decisions[2].response?.appliedRevision)
        }
    }

    @Test func historyIsBoundedAndOmitsOriginalText() throws {
        try isolated { service, defaults in
            let series = UUID()
            service.historyEnabled = true
            for index in 1...130 {
                service.complete(report(index, series, index))
            }
            let restored = FeedbackService(defaults: defaults)
            #expect(restored.outcomes.count == 128)
            #expect(restored.estimate(seriesID: series) == 129)
            let data = try #require(defaults.data(forKey: "buddy.feedback.v1"))
            #expect(data.range(of: Data("Private report title".utf8)) == nil)
            #expect(data.count < 100_000)
        }
    }

    @Test func undoIsIdempotentAndOnlyAffectsOneTaskInABatch() throws {
        try isolated { service, _ in
            let a = UUID(), batch = UUID()
            let one = RhythmTask(title: "a"), two = RhythmTask(title: "b")
            for (task, id) in [(one, a), (one, batch), (two, batch)] {
                service.propose(id: id, taskID: task.id, previousStart: nil,
                    proposedStart: at(1), minutes: 30, preferenceIDs: [])
                service.respond(id: id, taskID: task.id, accepted: true, appliedStart: at(1))
            }
            service.undo(taskID: one.id, decisionID: batch)
            service.undo(taskID: one.id)
            one.complete(actualMinutes: 35)
            two.skip()
            service.complete(one)
            service.skip(two)
            service.complete(two)
            #expect(service.decisions.filter(\.active).count == 2)
            #expect(service.outcomes.first { $0.taskID == one.id }?.decisionID == a)
            #expect(service.outcomes.first { $0.taskID == two.id }?.decisionID == batch)
            #expect(service.outcomes.first { $0.taskID == two.id }?.kind == .skipped)
            #expect(service.outcomes.first { $0.taskID == two.id }?.minutes == nil)
        }
    }
}
